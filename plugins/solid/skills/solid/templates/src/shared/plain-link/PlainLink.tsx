import type { JSX } from '@solidjs/web';

type PlainLinkProps = {
    readonly href: string;
    readonly onFollow: () => void;
    readonly children: JSX.Element;
};

/** A real link that knows no router. A new tab stays with the browser. */
export function PlainLink(props: PlainLinkProps) {
    const follow = (event: MouseEvent): void => {
        if (!event.metaKey && !event.ctrlKey && !event.shiftKey && !event.altKey) {
            event.preventDefault();
            props.onFollow();
        }
    };
    return <a href={props.href} onClick={follow}>{props.children}</a>;
}
