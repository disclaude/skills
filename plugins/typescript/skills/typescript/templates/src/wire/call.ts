const LIMIT_MS = 8_000;

/** The only fetch. Each call ends after a while, so that the page can say so. */
export const call = (path: string, init?: RequestInit): Promise<Response> => {
    const limit = new AbortController();
    setTimeout(() => limit.abort(), LIMIT_MS);
    return fetch(path, { ...init, signal: limit.signal });
};
