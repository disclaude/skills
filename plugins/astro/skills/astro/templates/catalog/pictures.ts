import type { AstroComponentFactory } from 'astro/runtime/server/index.js';

type Content = Readonly<Record<string, unknown>>;
type States = { readonly states: Readonly<Record<string, Content>> };
type View = Readonly<Record<string, AstroComponentFactory>>;

export type Picture = {
    readonly path: string;
    readonly View: AstroComponentFactory;
    readonly content: Content;
};

const allStates = import.meta.glob<States>('../src/*/*/states.ts', { eager: true });
// Every view: src/product/product-card/ProductCard.astro. JsonLd draws nothing.
const allViews = import.meta.glob<View>(
    ['../src/*/*/*.{astro,tsx}', '!**/*.test.tsx', '!**/json-ld/**', '!../src/pages/**'],
    { eager: true },
);

/** One picture per view and state. A view without a states.ts stops the build. */
export const pictures: readonly Picture[] = Object.entries(allViews).flatMap(([file, view]) => {
    const [folder = '', name = ''] = /^(.*)\/(\w+)\.\w+$/.exec(file)?.slice(1) ?? [];
    const states = allStates[`${folder}/states.ts`]?.states;
    const View = view['default'] ?? view[name];
    if (states === undefined || View === undefined) {
        throw new Error(`${file} needs a states.ts beside it and an export named ${name}.`);
    }
    return Object.entries(states).map(([state, content]) => ({
        path: `${folder.slice('../src/'.length)}/${state}`,
        View,
        content,
    }));
});
