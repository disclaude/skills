import assert from 'node:assert/strict';
import { test } from 'node:test';
import { z } from 'zod';

import { newId } from './new-id.ts';

const NOW = new Date('2027-05-03T12:00:00.123Z');

test('an id has the form, the version and each variant of a UUIDv7', () => {
    // Enough of them to meet every variant and a leading zero in every byte.
    const ids = Array.from({ length: 5_000 }, () => newId(NOW));
    const form = /^[\da-f]{8}-[\da-f]{4}-7[\da-f]{3}-[89ab][\da-f]{3}-[\da-f]{12}$/;
    assert.deepEqual(ids.filter(id => !form.test(id) || !z.uuidv7().safeParse(id).success), []);
    assert.deepEqual([...new Set(ids.map(id => id.charAt(19)))].toSorted(), ['8', '9', 'a', 'b']);
});

test('an id starts with its time, as in the example of RFC 9562', () => {
    assert.match(newId(new Date('2022-02-22T19:22:22Z')), /^017f22e2-79b0-7/);
});

test('ids sort by time as text', () => {
    const times = [new Date(1), NOW, new Date(NOW.getTime() + 1)];
    const ids = times.map(time => newId(time));
    assert.deepEqual(ids.toSorted(), ids);
});

test('ids of the same millisecond differ', () => {
    const ids = Array.from({ length: 5_000 }, () => newId(NOW));
    assert.equal(new Set(ids).size, ids.length);
});
