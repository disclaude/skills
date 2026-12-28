import { defineConfig } from '@playwright/test';

// Beside the tests, so that the browser tests of a site keep a configuration of their own.
export default defineConfig({
    fullyParallel: true,
    use: { contextOptions: { reducedMotion: 'reduce' } },
});
