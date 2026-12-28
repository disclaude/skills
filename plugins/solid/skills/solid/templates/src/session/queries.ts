import { queryOptions } from '@tanstack/solid-query';
import type { QueryClient } from '@tanstack/solid-query';
import { z } from 'zod';

import { call } from '../wire/call.ts';

export type SignedOut = { readonly kind: 'signed-out' };
export type Person = { readonly id: string };
export type Session = SignedOut | { readonly kind: 'read'; readonly value: Person };

const SIGNED_OUT: SignedOut = { kind: 'signed-out' };
const personSchema = z.object({ id: z.string() });

export const loadSession = async (): Promise<Session> => {
    const answer = await call('/api/session');
    if (answer.status === 401) {
        return SIGNED_OUT;
    }
    if (!answer.ok) {
        throw new Error(`GET session: ${String(answer.status)}`);
    }
    return { kind: 'read', value: personSchema.parse(await answer.json()) };
};

/** Who is signed in. It is read again like any other data, so another tab may change it. */
export const sessionQuery = queryOptions({
    queryKey: ['session'],
    queryFn: loadSession,
    select: (answer): Session => structuredClone(answer),
});

export const isSignedOut = (answer: unknown): answer is SignedOut =>
    typeof answer === 'object' && answer !== null && 'kind' in answer
    && answer.kind === SIGNED_OUT.kind;

/** Every answer in the cache gives way, late ones never arrive. Typed text is not in there. */
export const signOut = (client: QueryClient): void => {
    void client.cancelQueries();
    client.setQueriesData({}, SIGNED_OUT);
};

const personIn = (client: QueryClient): string | undefined => {
    const session = client.getQueryData(sessionQuery.queryKey);
    return session?.kind === 'read' ? session.value.id : undefined;
};

/** Never ends for somebody else. The page loads anew then, and the text is gone. */
const untilBack = (client: QueryClient, person: string | undefined): Promise<void> =>
    new Promise(resolve => {
        const stop = client.getQueryCache().subscribe(() => {
            if (person !== undefined && personIn(client) === person) {
                stop();
                resolve();
            }
        });
    });

/** Sends typed text. Signed out, it waits for the same person and sends once more. */
export const sendAsPerson = async <T extends { readonly kind: string }>(
    client: QueryClient,
    send: () => Promise<T | SignedOut>,
): Promise<T> => {
    const person = personIn(client);
    let answer = await send();
    while (isSignedOut(answer)) {
        signOut(client);
        await untilBack(client, person);
        answer = await send();
    }
    return answer;
};
