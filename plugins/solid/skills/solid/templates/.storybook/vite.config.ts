import solid from '@solidjs/vite-plugin';
import { defineConfig } from 'vite';

// Without TanStack Start: the catalog has no server.
export default defineConfig({
    // light-dark() must survive the build: rewritten for older browsers, it follows only the
    // device, and the switch for dark changes nothing. Storybook reads no other build option.
    build: { target: ['chrome123', 'firefox120', 'safari17.5'] },
    plugins: [solid()],
});
