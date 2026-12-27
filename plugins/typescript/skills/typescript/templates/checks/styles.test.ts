import assert from 'node:assert/strict';
import { test } from 'node:test';

import {
    readSheets,
    styleOf,
    violationsIn,
    weakPairsIn,
} from './styles.ts';
import type { Pair } from './styles.ts';

const TOKENS = 'src/styles/tokens.css';

/** Text needs 4.5, large text and the edge of a control 3. Name every pair a view shows. */
const PAIRS: readonly Pair[] = [
    ['--text', '--surface', 4.5],
    ['--text', '--page', 4.5],
    ['--muted', '--surface', 4.5],
    ['--muted', '--page', 4.5],
    ['--action', '--surface', 4.5],
    ['--action', '--page', 4.5],
    ['--on-action', '--action', 4.5],
    ['--danger', '--surface', 4.5],
    ['--field', '--surface', 3],
];

const sheets = readSheets('src/**/*.{css,astro}');

test('there are tokens and other sheets to check', () => {
    assert.ok(sheets.some(({ file }) => file === TOKENS));
    assert.ok(sheets.some(({ file, css }) => file !== TOKENS && css.includes('var(--')));
});

test('colours come from the tokens, for light and dark, and nothing asks for the window', () => {
    assert.deepEqual(violationsIn(sheets, TOKENS), []);
});

test('each pair has enough contrast in light and dark', () => {
    assert.ok(PAIRS.length > 0);
    const tokens = sheets.find(({ file }) => file === TOKENS)?.css ?? '';
    assert.deepEqual(weakPairsIn(tokens, PAIRS), []);
});

// From here on the check checks itself.

const inView = (css: string) => violationsIn([{ file: 'order-row.css', css }], TOKENS);
const inTokens = (css: string) =>
    violationsIn([{ file: TOKENS, css: `:root { color-scheme: light dark; ${css} }` }], TOKENS);

for (const value of [
    '#c00',
    '#CC0000',
    '1px solid #cc000080',
    'rgb(204 0 0)',
    'hsl(0deg 100% 40%)',
    'oklch(0.6 0.1 30)',
    'Tomato',
    '0 0 2px black',
    'color-mix(in oklch, var(--danger), white)',
    'light-dark(#fff, #000)',
    'var(--danger, #c00)',
]) {
    test(`a view may not write ${value}`, () => {
        assert.equal(inView(`a:hover { border: ${value} }`).length, 1);
        assert.equal(inView(`a { --own: ${value}; }`).length, 1);
    });
}

for (const css of [
    'a { color: var(--red); background: none }',
    'a { color: currentColor; fill: transparent; outline-color: CanvasText }',
    'a { background: color-mix(in oklch, var(--action) 20%, transparent) }',
    'a { /* was #c00; color: red; */ color: inherit }',
    'a[title="color: red;"]::before { content: "#c00; it\'s"; }',
    '#fade:hover, #add { mask: url(#c00) }',
    'a { font-family: Linen, serif; grid-area: tan; animation: snow 1s }',
    'a { rotate: tan(1); white-space: nowrap }',
    '@media (prefers-reduced-motion: reduce) { a { width: 320px } }',
    '@container (min-width: 40rem) { a { width: 100% } }',
]) {
    test(`a view may write ${css}`, () => {
        assert.deepEqual(inView(css), []);
    });
}

for (const rule of ['(min-width: 600px)', 'screen and (width >= 40rem)', '(max-width:9px)']) {
    test(`nothing asks for the window with ${rule}`, () => {
        assert.equal(inView(`@media ${rule} { a { color: inherit } }`).length, 1);
        assert.equal(inTokens(`@media ${rule} { --radius: 0; }`).length, 1);
    });
}

for (const [value, found] of [
    ['light-dark(#ffffff, #000000)', 0],
    ['light-dark(oklch(0.9 0 0), color-mix(in oklch, var(--a), oklch(0.2 0 0)))', 0],
    ['0 1px 2px light-dark(#0003, #000a)', 0],
    ['color-mix(in oklch, var(--action), transparent)', 0],
    ['var(--action)', 0],
    ['1rem', 0],
    ['#ffffff', 1],
    ['oklch(0.9 0 0)', 1],
    ['light-dark(#ffffff)', 1],
    ['light-dark(var(--a), var(--b)), white', 1],
] as const) {
    test(`a token with ${value} has ${String(found)} violations`, () => {
        assert.equal(inTokens(`--token: ${value};`).length, found);
    });
}

test('of an .astro file only what stands in <style> counts', () => {
    const head = "---\nconst a = { color: '#c00' };\n---\n<p>a: red;</p>\n";
    const page = `${head}<style>a { top: 0 }</style>`;
    assert.deepEqual(inView(styleOf('Page.astro', page)), []);
    const second = `${page}<style is:global>b { color: #c00 }</style>`;
    assert.equal(inView(styleOf('Page.astro', second)).length, 1);
});

test('the tokens switch on both schemes', () => {
    for (const css of [':root { --a: 1rem; }', ':root { color-scheme: light; }']) {
        assert.equal(violationsIn([{ file: TOKENS, css }], TOKENS).length, 1);
    }
});

const toTokens = (front: string, back: string) => `:root { --front: ${front}; --back: ${back}; }`;
const weak = (front: string, back: string) =>
    weakPairsIn(toTokens(front, back), [['--front', '--back', 4.5]]);

test('a pair is weighed in light and in dark', () => {
    // #767676 on white is the usual example for 4.54, #777777 for 4.48.
    assert.deepEqual(weak('light-dark(#767676, #ffffff)', 'light-dark(#ffffff, #767676)'), []);
    assert.deepEqual(weak('light-dark(#777777, #ffffff)', 'light-dark(#ffffff, #000000)'), [
        '--front on --back, light: 4.48, not 4.5',
    ]);
    assert.deepEqual(weak('light-dark(#000000, #777777)', 'light-dark(#ffffff, #ffffff)'), [
        '--front on --back, dark: 4.48, not 4.5',
    ]);
});

test('a pair is weighed in oklch and through another token', () => {
    // The first colour is #ff0000 in oklch, 4.00 on white.
    assert.deepEqual(weak('oklch(0.62796 0.25768 29.234)', '#ffffff'), [
        '--front on --back, light: 4.00, not 4.5',
        '--front on --back, dark: 4.00, not 4.5',
    ]);
    assert.deepEqual(weak('var(--back)', '#ffffff').length, 2);
});

test('a pair nobody can weigh is an error, not a pass', () => {
    assert.throws(() => weak('color-mix(in oklch, #ffffff, #000000)', '#ffffff'), /Cannot weigh/);
    assert.throws(() => weak('#00000080', '#ffffff'), /Cannot weigh/);
    assert.throws(() => weakPairsIn('', [['--front', '--back', 3]]), /Cannot weigh nothing/);
});
