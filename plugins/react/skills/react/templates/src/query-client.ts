import { QueryClient } from '@tanstack/react-query';

/** Offline a call fails at once and says so. By default it would wait without a word. */
export const createQueryClient = (): QueryClient =>
    new QueryClient({
        defaultOptions: {
            queries: { networkMode: 'always', refetchOnReconnect: true, retry: false },
            mutations: { networkMode: 'always' },
        },
    });
