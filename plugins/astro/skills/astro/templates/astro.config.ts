import sitemap from '@astrojs/sitemap';
import solid from '@astrojs/solid-js';
import { defineConfig } from 'astro/config';

export default defineConfig({
    site: 'https://shop.example',
    trailingSlash: 'always',
    // Two pages with one address are a mistake. By default Astro only warns.
    prerenderConflictBehavior: 'error',
    // Astro adds the hash of every script and style. A build shows it, `astro dev` does not.
    security: {
        csp: {
            directives: [
                "default-src 'self'",
                "base-uri 'none'",
                "form-action 'self'",
                "object-src 'none'",
            ],
        },
    },
    integrations: [solid(), sitemap()],
    // Shiki colours code with style attributes, which the policy forbids.
    markdown: { syntaxHighlight: false },
    server: { host: true },
    vite: { server: { strictPort: true } },
});
