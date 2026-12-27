import { cloudflareTest, readD1Migrations } from '@cloudflare/vitest-plugin';
import { defineConfig } from 'vitest/config';

export default defineConfig(async () => ({
    test: { include: ['src/worker/**/*.test.ts'], sequence: { shuffle: true } },
    plugins: [
        cloudflareTest({
            wrangler: { configPath: './wrangler.jsonc' },
            miniflare: { bindings: { MIGRATIONS: await readD1Migrations('./migrations') } },
        }),
    ],
}));
