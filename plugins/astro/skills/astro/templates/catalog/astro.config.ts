import solid from '@astrojs/solid-js';
import { defineConfig } from 'astro/config';

// Its own root: no picture reaches the shop, there are no content collections,
// and a build does not replace the generated types of the shop in .astro/.
export default defineConfig({
    srcDir: './',
    outDir: '../.catalog',
    cacheDir: '../node_modules/.astro-catalog',
    trailingSlash: 'always',
    integrations: [solid()],
    server: { host: true },
    vite: { server: { strictPort: true } },
});
