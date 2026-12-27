import assert from 'node:assert/strict';
import { test } from 'node:test';

import { afterOwnChanges, newest } from './version.ts';

const read = (version: number) => ({ kind: 'read', value: { version } });
const denied = { kind: 'denied' };

test('an older version never replaces a newer one, the same or a newer one does', () => {
    assert.deepEqual(newest(read(9), read(8)), read(9));
    const again = read(9);
    assert.equal(newest(read(9), again), again);
    assert.deepEqual(newest(read(9), read(10)), read(10));
});

test('an answer without a version always counts', () => {
    assert.deepEqual(newest(read(9), denied), denied);
    assert.deepEqual(newest(denied, read(1)), read(1));
    assert.deepEqual(newest(undefined, read(1)), read(1));
});

test('only an unbroken row of own changes lifts the version of an edit', () => {
    const own = [{ from: 7, to: 8 }, { from: 8, to: 9 }];
    assert.equal(afterOwnChanges(7, own), 9);
    // Somebody else made version 8, the user went on from there.
    assert.equal(afterOwnChanges(7, [{ from: 8, to: 9 }]), 7);
});
