import solid from '@solidjs/vite-plugin';
import { defineConfig } from 'vite';

// Without TanStack Start: the catalog has no server.
export default defineConfig({ plugins: [solid()] });
