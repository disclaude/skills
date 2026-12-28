import type { MouseEvent, ReactNode } from 'react';

type PlainLinkProps = {
    readonly href: string;
    readonly onFollow: () => void;
    readonly children: ReactNode;
};

/** A link in a view. Does not navigate itself, the container does. For actions use `Button`. */
export function PlainLink(props: PlainLinkProps) {
    const follow = (event: MouseEvent): void => {
        // A new tab stays with the browser.
        if (!event.metaKey && !event.ctrlKey && !event.shiftKey && !event.altKey) {
            event.preventDefault();
            props.onFollow();
        }
    };
    return <a href={props.href} onClick={follow}>{props.children}</a>;
}
