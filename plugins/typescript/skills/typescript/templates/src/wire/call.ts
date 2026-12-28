import { noteVersion } from './app-version.ts';

const LIMIT_MS = 8_000;

/** The only fetch. Each call ends after a while, so that the page can say so. */
export const call = async (path: string, init?: RequestInit): Promise<Response> => {
    const limit = new AbortController();
    setTimeout(() => limit.abort(), LIMIT_MS);
    const answer = await fetch(path, { ...init, signal: limit.signal });
    noteVersion(answer);
    return answer;
};
