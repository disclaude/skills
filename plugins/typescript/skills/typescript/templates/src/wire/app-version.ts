type Listener = (version: string) => void;

const listeners = new Set<Listener>();

/** Tells the listener the version of the backend with each answer, until the result is called. */
export const onVersion = (listener: Listener): (() => void) => {
    listeners.add(listener);
    return () => {
        listeners.delete(listener);
    };
};

/** An answer from a proxy names no version and changes nothing. */
export const noteVersion = (answer: Response): void => {
    const version = answer.headers.get('app-version');
    if (version !== null) {
        for (const listener of listeners) {
            listener(version);
        }
    }
};

/** After a way back the backend is older. Nobody has to reload then. */
export const isNewer = (backend: string, page: string): boolean =>
    backend.localeCompare(
        page,
        'en',
        { numeric: true },
    ) > 0;
