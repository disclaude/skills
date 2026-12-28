import type { AstroComponentFactory } from 'astro/runtime/server/index.js';

type Content = Readonly<Record<string, unknown>>;
type States = { readonly states: Readonly<Record<string, Content>> };
type View = Readonly<Record<string, AstroComponentFactory>>;

export type Picture = {
    readonly path: string;
    readonly View: AstroComponentFactory;
    readonly content: Content;
    readonly purpose: string | undefined;
};

const allStates = import.meta.glob<States>('../src/*/*/states.ts', { eager: true });
// Every view: src/product/product-card/ProductCard.astro. JsonLd draws nothing.
const allViews = import.meta.glob<View>(
    ['../src/*/*/*.{astro,tsx}', '!**/*.test.tsx', '!**/json-ld/**', '!../src/pages/**'],
    { eager: true },
);

const sharedSources = import.meta.glob<string>(
    ['../src/shared/*/*.{astro,tsx}', '!**/*.test.tsx'],
    { eager: true, query: '?raw', import: 'default' },
);
// It opens the frontmatter in .astro and stands right above the exported function in .tsx.
const ABOVE_ASTRO = /^---\n\/\*\*(.+?)\*\//s;
const ABOVE_ISLAND = /\/\*\*((?:(?!\*\/).)+)\*\/\nexport function /s;

/** The comment above a component in shared/, for the list of pictures. */
const purposeOf = (file: string): string | undefined => {
    const source = sharedSources[file];
    if (source === undefined) {
        return undefined;
    }
    const comment = (file.endsWith('.astro') ? ABOVE_ASTRO : ABOVE_ISLAND).exec(source)?.[1];
    if (comment === undefined) {
        throw new Error(`${file} needs a comment above the component that says what it is for.`);
    }
    return comment.replace(/\n \* ?/g, ' ').trim();
};

/** One picture per view and state. A view without a states.ts stops the build. */
export const pictures: readonly Picture[] = Object.entries(allViews).flatMap(([file, view]) => {
    const [folder = '', name = ''] = /^(.*)\/(\w+)\.\w+$/.exec(file)?.slice(1) ?? [];
    const states = allStates[`${folder}/states.ts`]?.states;
    const View = view['default'] ?? view[name];
    if (states === undefined || View === undefined) {
        throw new Error(`${file} needs a states.ts beside it and an export named ${name}.`);
    }
    const purpose = purposeOf(file);
    return Object.entries(states).map(([state, content]) => ({
        path: `${folder.slice('../src/'.length)}/${state}`,
        View,
        content,
        purpose,
    }));
});
