import assert from 'node:assert/strict';
import { test } from 'node:test';

import { isNewer, noteVersion, onVersion } from './app-version.ts';

test('only a newer backend asks for a reload, compared by number', () => {
    assert.equal(isNewer('1.10.0', '1.9.0'), true);
    assert.equal(isNewer('1.9.0', '1.9.0'), false);
    assert.equal(isNewer('1.9.0', '1.10.0'), false);
});

test('a version that is no number asks for nothing', () => {
    assert.equal(isNewer('dev', '1.9.0'), false);
    assert.equal(isNewer('1.9.0', 'dev'), false);
    assert.equal(isNewer('dev', 'dev'), false);
    assert.equal(isNewer('', '1.9.0'), false);
    assert.equal(isNewer('1.9.0', ''), false);
});

test('each answer with a version reaches the listener until it stops', () => {
    const heard: string[] = [];
    const stop = onVersion(version => heard.push(version));
    noteVersion(new Response(null, { status: 503, headers: { 'app-version': '1.8.0' } }));
    noteVersion(new Response(null, { status: 502 }));
    stop();
    noteVersion(new Response(null, { headers: { 'app-version': '1.9.0' } }));
    assert.deepEqual(heard, ['1.8.0']);
});
