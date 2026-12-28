import '../src/styles/tokens.css';

import addonDocs from '@storybook/addon-docs';
import { definePreview } from '@storybook/react-vite';
import { useEffect } from 'react';
import type { ReactNode } from 'react';

function Themed(props: { readonly theme: string; readonly children: ReactNode }) {
    useEffect(() => {
        document.documentElement.lang = 'de';
        document.documentElement.style.colorScheme = props.theme;
    }, [props.theme]);
    return props.children;
}

export default definePreview({
    addons: [addonDocs()],
    decorators: [
        (Story, context) => (
            <Themed theme={String(context.globals['theme'])}>
                <Story />
            </Themed>
        ),
    ],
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
