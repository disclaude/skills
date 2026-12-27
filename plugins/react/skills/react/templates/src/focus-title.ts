import type { AnyRouter } from '@tanstack/react-router';

/** Going back restores the scroll position, the focus must not undo that. */
export const focusHeading = (): void => {
    document.querySelector('h1')?.focus({ preventScroll: true });
};

/** After a change of the page the keyboard goes on at its title. Filter and page number stay. */
export const focusTitle = (router: AnyRouter): void => {
    router.subscribe('onRendered', ({ fromLocation, pathChanged }) => {
        if (fromLocation !== undefined && pathChanged) {
            focusHeading();
        }
    });
};
