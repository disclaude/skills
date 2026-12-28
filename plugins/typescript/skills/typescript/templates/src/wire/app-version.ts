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

const isNumbered = (version: string): boolean => /^\d+(\.\d+)*$/.test(version);

/** False after a way back, and for a version like "dev": nobody has to reload then. */
export const isNewer = (backend: string, page: string): boolean =>
    isNumbered(backend) && isNumbered(page) && backend.localeCompare(
        page,
        'en',
        { numeric: true },
    ) > 0;
