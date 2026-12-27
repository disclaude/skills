import solid from '@solidjs/vite-plugin';
import { defineConfig } from 'vite';

export default defineConfig({
    plugins: [solid()],
    // host: without it Vite misses a program on 127.0.0.1 and starts beside it.
    server: { host: true, strictPort: true },
});
