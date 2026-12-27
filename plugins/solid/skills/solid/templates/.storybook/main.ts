import { defineMain } from 'storybook-solidjs-vite';

export default defineMain({
    framework: {
        name: 'storybook-solidjs-vite',
        options: { builder: { viteConfigPath: '.storybook/vite.config.ts' } },
    },
    stories: ['../src/**/*.stories.tsx'],
    core: { disableTelemetry: true, disableWhatsNewNotifications: true },
});
