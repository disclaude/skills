import { defineConfig } from '@playwright/test';

const url = 'http://localhost:4600';

export default defineConfig({
    testDir: 'checks/browser',
    fullyParallel: true,
    use: { baseURL: url },
    // The built site and the real worker with a local D1, as after a deploy.
    webServer: {
        command: 'wrangler d1 migrations apply DB --local && wrangler dev --port 4600',
        url,
    },
});
