import { existsSync, globSync, readFileSync } from 'node:fs';
import { dirname } from 'node:path';

import { expect, test } from '@playwright/test';
import type { Page } from '@playwright/test';
import { z } from 'zod';

// Runs in the page, addInitScript puts it there.
declare const axe: typeof import('axe-core');

type Picture = { readonly name: string; readonly address: string };
type Exception = { readonly picture: string; readonly rule: string; readonly reason: string };

/** One rule on one picture each, with the reason why it may stay. */
const EXCEPTIONS: readonly Exception[] = [];

const RULES = {
    // Off by default, but part of WCAG 2.2 AA.
    'target-size': { enabled: true },
    // A picture is a piece of a page, these three ask for a whole one.
    'landmark-one-main': { enabled: false },
    'page-has-heading-one': { enabled: false },
    'region': { enabled: false },
};
const THEMES = ['light', 'dark'];
const WIDTHS = [320, 1280];

const CATALOG = '.catalog';
const INDEX = `${CATALOG}/index.json`;
// No server: every request to this address is answered from the built catalog.
const ORIGIN = 'http://catalog.localhost';

const indexSchema = z.object({ entries: z.record(z.string(), z.object({ type: z.string() })) });
const fromStorybook = (): readonly Picture[] =>
    Object.entries(indexSchema.parse(JSON.parse(readFileSync(INDEX, 'utf8'))).entries)
        .filter(([, { type }]) => type === 'story')
        .map(([name]) =>
            ({ name, address: `iframe.html?id=${name}&viewMode=story&globals=theme:` }));
const fromPages = (): readonly Picture[] =>
    globSync('*/**/index.html', { cwd: CATALOG })
        .map(dirname)
        .map(name => ({ name, address: `${name}/?theme=` }));

const isStorybook = existsSync(INDEX);
const pictures = isStorybook ? fromStorybook() : fromPages();

const prepare = async (page: Page): Promise<void> => {
    await page.route(`${ORIGIN}/**`, route => {
        const path = decodeURIComponent(new URL(route.request().url()).pathname);
        const file = `${CATALOG}${path}${path.endsWith('/') ? 'index.html' : ''}`;
        return route.fulfill(existsSync(file) ? { path: file } : { status: 404 });
    });
    await page.addInitScript({ path: 'node_modules/axe-core/axe.min.js' });
};

const open = async (
    page: Page,
    { address }: Picture,
    theme: string,
): Promise<void> => {
    await page.goto(`${ORIGIN}/${address}${theme}`);
    if (isStorybook) {
        // Storybook sets another class when a picture throws.
        await expect(page.locator('body')).toHaveClass(/sb-show-main/);
    }
    await expect(page.locator('html')).toHaveCSS('color-scheme', theme);
};

const findingsOf = async (page: Page, { name }: Picture): Promise<readonly string[]> => {
    const { violations } = await page.evaluate(rules => axe.run(document, { rules }), RULES);
    const allowed = EXCEPTIONS.filter(({ picture }) => picture === name).map(({ rule }) => rule);
    return violations
        .filter(({ id }) => !allowed.includes(id))
        .flatMap(({ id, nodes }) => nodes.map(({ target }) => `${id}: ${target.join(' ')}`));
};

const overflowOf = (page: Page): Promise<number> => page.evaluate(() => {
    const { scrollWidth, clientWidth } = document.documentElement;
    return scrollWidth - clientWidth;
});

for (const picture of pictures) {
    test(picture.name, async ({ page }) => {
        await prepare(page);
        for (const theme of THEMES) {
            await open(
                page,
                picture,
                theme,
            );
            for (const width of WIDTHS) {
                await page.setViewportSize({ width, height: 800 });
                const where = `${theme}, ${String(width)} pixels`;
                expect.soft(await findingsOf(page, picture), where).toEqual([]);
                expect.soft(await overflowOf(page), `${where}, too wide by`).toBe(0);
            }
        }
    });
}

// Without it, a build that lost light-dark() would check the light colours twice.
test('dark draws another background than light', async ({ page }) => {
    const [picture] = pictures;
    if (picture === undefined) {
        throw new Error(`There is no picture in ${CATALOG}. Build the catalog first.`);
    }
    await prepare(page);
    const backgrounds = new Set<string>();
    for (const theme of THEMES) {
        await open(
            page,
            picture,
            theme,
        );
        backgrounds.add(await page.evaluate(() => getComputedStyle(document.body).backgroundColor));
    }
    expect([...backgrounds]).toHaveLength(THEMES.length);
});
