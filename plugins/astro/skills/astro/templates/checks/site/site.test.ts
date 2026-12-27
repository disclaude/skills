import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { globSync, readFileSync, statSync } from 'node:fs';
import { test } from 'node:test';

const DIST = 'dist';
const NOT_FOUND = '/404.html';

const all = (text: string, pattern: RegExp): readonly string[] =>
    [...text.matchAll(pattern)].map(match => match[1] ?? '');
const toAddress = (file: string): string => `/${file.replace(/index\.html$/, '')}`;

const pages = new Map(globSync('**/*.html', { cwd: DIST }).map(file =>
    [toAddress(file), readFileSync(`${DIST}/${file}`, 'utf8')]));
const found = [...pages].filter(([address]) => address !== NOT_FOUND);
const site = new URL(all(pages.get('/') ?? '', /rel="canonical" href="([^"]+)"/g)[0] ?? '').origin;

const alternatesOf = (html: string): ReadonlyMap<string, string> =>
    new Map([...html.matchAll(/rel="alternate" hreflang="([^"]+)" href="([^"]+)"/g)]
        .map(([, language = '', href = '']) => [language, href]));

test('there are pages to check', () => {
    assert.ok(found.length > 1);
});

test('every link, image and script inside the site leads somewhere', () => {
    const broken = [...pages].flatMap(([address, html]) =>
        all(html, /\s(?:href|src|component-url|renderer-url)="([^"]+)"/g)
            .map(raw => new URL(raw.replaceAll('&amp;', '&'), `${site}${address}`))
            .filter(url => url.origin === site && !leadsSomewhere(url))
            .map(url => `${address} -> ${url.pathname}${url.hash}`));
    assert.deepEqual(broken, []);
});

const leadsSomewhere = ({ pathname, hash }: URL): boolean => {
    const html = pages.get(pathname);
    if (html === undefined) {
        // A folder is no file: "/en" without its slash costs a redirect.
        return statSync(DIST + pathname, { throwIfNoEntry: false })?.isFile() === true;
    }
    return hash === '' || html.includes(` id="${decodeURIComponent(hash.slice(1))}"`);
};

test('every page names itself, has one heading and its own title', () => {
    const wrong = found.filter(([address, html]) =>
        all(html, /rel="canonical" href="([^"]+)"/g).join() !== `${site}${address}`
        || all(html, /<(h1)[\s>]/g).length !== 1
        || all(html, /<meta name="description" content="([^"]+)"/g).length !== 1);
    assert.deepEqual(wrong.map(([address]) => address), []);
    const titles = found.map(([, html]) =>
        `${all(html, /<html lang="([^"]+)"/g).join()} ${all(html, /<title>([^<]+)</g).join()}`);
    assert.equal(new Set(titles).size, titles.length);
});

test('the languages of a page name each other', () => {
    const wrong = found.flatMap(([address, html]) => {
        const language = all(html, /<html lang="([^"]+)"/g).join();
        const others = [...alternatesOf(html)];
        const self = alternatesOf(html).get(language) === `${site}${address}`;
        const mutual = others.every(([, href]) =>
            alternatesOf(pages.get(href.slice(site.length)) ?? '').get(language)
            === `${site}${address}`);
        return self && mutual ? [] : [address];
    });
    assert.deepEqual(wrong, []);
});

test('the content security policy allows each script and style on the page', () => {
    const blocked = [...pages].flatMap(([address, html]) => {
        const policy = all(html, /http-equiv="content-security-policy" content="([^"]+)"/g).join();
        const inline = [
            ...all(html, /<script(?: type="module")?>([\s\S]*?)<\/script>/g),
            ...all(html, /<style>([\s\S]*?)<\/style>/g),
        ];
        if (policy === '') {
            return [`${address}: no policy`];
        }
        const unknown = inline.filter(text => !policy.includes(hashOf(text)));
        const attributes = all(html, /<\w[^>]*\s(style)="/g);
        return [...unknown, ...attributes].map(text => `${address}: ${text.slice(0, 60)}`);
    });
    assert.deepEqual(blocked, []);
});

const hashOf = (text: string): string =>
    `'sha256-${createHash('sha256').update(text).digest('base64')}'`;

test('the sitemap lists every page and nothing else', () => {
    const listed = globSync(`${DIST}/sitemap-[0-9]*.xml`)
        .flatMap(file => all(readFileSync(file, 'utf8'), /<loc>([^<]+)<\/loc>/g))
        .map(url => url.slice(site.length));
    assert.deepEqual(listed.toSorted(), found.map(([address]) => address).toSorted());
});
