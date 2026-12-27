import react from '@vitejs/plugin-react';
import { defineConfig } from 'vite';

// Without the router plugin: the catalog has no routes and no server.
export default defineConfig({ plugins: [react()] });
