import '../src/styles/tokens.css';

import addonDocs from '@storybook/addon-docs';
import { createEffect } from 'solid-js';
import { createJSXDecorator, definePreview } from 'storybook-solidjs-vite';

const themed = createJSXDecorator((Story, context) => {
    createEffect(() => String(context.globals['theme']), theme => {
        document.documentElement.lang = 'de';
        document.documentElement.style.colorScheme = theme;
    });
    return <Story />;
});

export default definePreview({
    addons: [addonDocs()],
    decorators: [themed],
    globalTypes: {
        theme: {
            toolbar: {
                title: 'Hell oder dunkel',
                items: [
                    { value: 'light dark', title: 'Wie das Gerät' },
                    { value: 'light', title: 'Hell' },
                    { value: 'dark', title: 'Dunkel' },
                ],
                dynamicTitle: true,
            },
        },
    },
    initialGlobals: { theme: 'light dark' },
    parameters: {
        layout: 'fullscreen',
        viewport: {
            options: {
                narrow: { name: 'Schmal', styles: { width: '320px', height: '568px' } },
                phone: { name: 'Telefon', styles: { width: '390px', height: '844px' } },
                window: { name: 'Fenster', styles: { width: '1280px', height: '800px' } },
            },
        },
    },
});
