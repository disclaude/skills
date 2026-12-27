import { tanstackRouter } from '@tanstack/router-plugin/vite';
import react from '@vitejs/plugin-react';
import { defineConfig } from 'vite';

// The router plugin comes first: it rewrites the route files before React sees them.
export default defineConfig({
    plugins: [tanstackRouter({ target: 'react' }), react()],
    // host: without it Vite misses a program on 127.0.0.1 and starts beside it.
    server: { host: true, strictPort: true },
});
