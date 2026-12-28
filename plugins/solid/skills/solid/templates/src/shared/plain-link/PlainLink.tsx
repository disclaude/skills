import type { JSX } from '@solidjs/web';

type PlainLinkProps = {
    readonly href: string;
    readonly onFollow: () => void;
    readonly children: JSX.Element;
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
