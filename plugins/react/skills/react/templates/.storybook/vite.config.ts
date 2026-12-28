import react from '@vitejs/plugin-react';
import { defineConfig } from 'vite';

// Without the router plugin: the catalog has no routes and no server.
export default defineConfig({
    // light-dark() must survive the build: rewritten for older browsers, it follows only the
    // device, and the switch for dark changes nothing. Storybook reads no other build option.
    build: { target: ['chrome123', 'firefox120', 'safari17.5'] },
    plugins: [react()],
});
