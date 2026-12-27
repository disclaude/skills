import assert from 'node:assert/strict';
import { test } from 'node:test';
import { z } from 'zod';

import { absent, openEnum, tolerantList } from './read.ts';

const payment = z.discriminatedUnion('kind', [
    z.object({ kind: z.literal('card'), last4: z.string() }),
    z.object({ kind: z.literal('invoice') }),
]);

test('a tolerant list drops a foreign entry and a foreign key and names no value', () => {
    const lines: string[] = [];
    const schema = tolerantList(
        'payment_methods',
        payment,
        line => lines.push(line),
    );
    const read = schema.parse([
        { kind: 'invoice', added: 1 },
        { kind: 'voucher', code: 'GEHEIM' },
    ]);
    assert.deepEqual(read, [{ kind: 'invoice' }]);
    assert.deepEqual(lines, ['unknown entry in payment_methods[1]: kind invalid_union']);
});

test('an unknown enum value reads as unknown, a missing one fails', () => {
    const schema = z.object({ status: openEnum(['open', 'closed']) });
    assert.equal(schema.parse({ status: 'paused' }).status, 'unknown');
    assert.equal(schema.parse({ status: 'open' }).status, 'open');
    assert.equal(schema.safeParse({}).success, false);
});

test('null and a missing key read as undefined', () => {
    const schema = z.object({ note: absent(z.string()) });
    assert.equal(schema.parse({ note: null }).note, undefined);
    assert.equal(schema.parse({}).note, undefined);
    assert.equal(schema.parse({ note: 'Klingel defekt' }).note, 'Klingel defekt');
});
