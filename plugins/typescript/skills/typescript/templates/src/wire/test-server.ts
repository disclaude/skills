import { EventEmitter, once } from 'node:events';
import { createServer } from 'node:http';
import type { IncomingMessage, ServerResponse } from 'node:http';
import { text } from 'node:stream/consumers';

export type Asked = { readonly route: string; readonly body: unknown };
export type Reply = {
    readonly status: number;
    readonly body?: unknown;
    /** The version of the backend, sent as app-version. */
    readonly version?: string;
};
/** Written by hand in the test. It keeps a state and answers by it, as the real one does. */
export type Backend = (asked: Asked) => Reply;

/** What a real backend does not do on demand. Only 'late' and 'lost' reach the backend. */
export type Fault = 'late' | 'lost' | 'offline' | 'unavailable';

const UNAVAILABLE: Reply = {
    status: 503,
    body: { errors: [{ field: null, message: 'Das hat zu lange gedauert.' }] },
};

export const startServer = async (backend: Backend) => {
    const faults = new Map<string, Fault>();
    const ended = new EventEmitter();

    const respond = async (request: IncomingMessage, response: ServerResponse): Promise<void> => {
        const route = `${request.method ?? ''} ${request.url ?? ''}`;
        const fault = faults.get(route);
        const sent = await text(request);
        if (fault === 'offline') {
            response.destroy();
            return;
        }
        const body: unknown = sent === '' ? undefined : JSON.parse(sent);
        const reply = fault === 'unavailable' ? UNAVAILABLE : backend({ route, body });
        if (fault === 'lost') {
            response.destroy();
            return;
        }
        // Written before the wait: a late answer carries the state of its request.
        const answer = JSON.stringify(reply.body);
        if (fault === 'late') {
            await once(ended, route);
        }
        if (reply.version !== undefined) {
            response.setHeader('app-version', reply.version);
        }
        response.writeHead(reply.status, { 'content-type': 'application/json' }).end(answer);
    };

    const server = createServer((request, response) => void respond(request, response));
    await once(server.listen(0), 'listening');
    const address = server.address();
    const port = typeof address === 'object' ? address?.port : undefined;

    return {
        url: `http://localhost:${String(port)}/`,
        /** Disturbs a route such as 'PUT /api/orders' until the test calls what it gets back. */
        disturb: (route: string, fault: Fault) => {
            faults.set(route, fault);
            return (): void => {
                faults.delete(route);
                ended.emit(route);
            };
        },
        /** New requests pass again, a late answer goes on waiting. So an old one comes last. */
        calm: (route: string): void => {
            faults.delete(route);
        },
        /** How many late answers of a route wait. From 1 on, the backend has seen the request. */
        waiting: (route: string): number => ended.listenerCount(route),
        stop: (): void => {
            server.close();
            server.closeAllConnections();
        },
    };
};
