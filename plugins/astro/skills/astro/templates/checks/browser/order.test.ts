import { execFileSync } from 'node:child_process';
import { expect, test } from '@playwright/test';
import type { Page, Route } from '@playwright/test';
import { z } from 'zod';

const PAGE = '/produkte/teekanne-hafen/';
const SCRIPTS = '**/_astro/*.js';
const NAME = 'Kim Beispiel';

const emailOfThisTest = (): string => `${crypto.randomUUID()}@shop.example`;
const fill = async (page: Page, email: string): Promise<void> => {
    await page.getByLabel('Name').fill(NAME);
    await page.getByLabel('E-Mail').fill(email);
};

/** Astro removes "ssr" once the island runs. Before that, a click sends the bare form. */
const waiting = (page: Page) => page.locator('astro-island[ssr]');
const send = async (page: Page): Promise<void> => {
    await expect(waiting(page)).toHaveCount(0);
    await page.getByRole('button', { name: 'Bestellen' }).click();
};
const isPlaced = async (page: Page): Promise<void> => {
    await expect(page.getByRole('status')).toContainText('deine Bestellung ist da');
    // The button is gone, the focus is not.
    await expect(page.getByRole('heading', { name: 'Bestellen' })).toBeFocused();
};

const answersSchema = z.tuple([z.object({ results: z.array(z.unknown()) })]);
const ordersOf = (email: string): number => {
    const query = `SELECT id FROM customer_order WHERE name = '${NAME}' AND email = '${email}'`;
    const command = ['wrangler', 'd1', 'execute', 'DB', '--local', '--json', '--command', query];
    const answers = JSON.parse(execFileSync(
        'npx',
        command,
        { encoding: 'utf8' },
    )) as unknown;
    return answersSchema.parse(answers)[0].results.length;
};

test('a guest orders, and the next order is a new one', async ({ page }) => {
    const email = emailOfThisTest();
    for (const orders of [1, 2]) {
        await page.goto(PAGE);
        await fill(page, email);
        await send(page);
        await isPlaced(page);
        expect(ordersOf(email)).toBe(orders);
    }
});

test('text typed before the script starts stays and is sent', async ({ page }) => {
    const email = emailOfThisTest();
    let release = (): void => undefined;
    const released = new Promise<void>(resolve => {
        release = resolve;
    });
    await page.route(SCRIPTS, async route => {
        await released;
        await route.continue();
    });
    const asked = page.waitForRequest(SCRIPTS);
    await page.goto(PAGE);
    await fill(page, email);
    await asked;
    await expect(waiting(page)).toHaveCount(1);
    release();
    await send(page);
    await isPlaced(page);
    expect(ordersOf(email)).toBe(1);
});

test('text the browser restores after "Back" is sent', async ({ page }) => {
    const email = emailOfThisTest();
    await page.goto(PAGE);
    await fill(page, email);
    await page.goto('/');
    await page.goBack();
    // Scrolled into view, the island starts.
    await page.getByLabel('E-Mail').focus();
    await send(page);
    await isPlaced(page);
    expect(ordersOf(email)).toBe(1);
});

test('an order whose answer got lost is not stored twice', async ({ page }) => {
    const email = emailOfThisTest();
    const lose = async (route: Route): Promise<void> => {
        await route.fetch();
        await route.abort();
    };
    await page.route(
        '**/api/orders/',
        lose,
        { times: 1 },
    );
    await page.goto(PAGE);
    await fill(page, email);
    await send(page);
    await expect(page.getByRole('alert')).toContainText('versuch es noch einmal');
    expect(ordersOf(email)).toBe(1);
    await send(page);
    await isPlaced(page);
    expect(ordersOf(email)).toBe(1);
});
