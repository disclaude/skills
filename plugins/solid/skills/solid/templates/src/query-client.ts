import { MutationCache, QueryCache, QueryClient } from '@tanstack/solid-query';

import { isSignedOut, signOut } from './session/queries.ts';

/** Offline a call fails at once and says so. By default it would wait without a word. */
export const createQueryClient = (): QueryClient => {
    // One answer 401 is enough: everything read before goes away.
    const onSuccess = (answer: unknown): void => {
        if (isSignedOut(answer)) {
            signOut(client);
        }
    };
    const client = new QueryClient({
        queryCache: new QueryCache({ onSuccess }),
        mutationCache: new MutationCache({ onSuccess }),
        defaultOptions: {
            queries: { networkMode: 'always', refetchOnReconnect: true, retry: false },
            mutations: { networkMode: 'always' },
        },
    });
    return client;
};
