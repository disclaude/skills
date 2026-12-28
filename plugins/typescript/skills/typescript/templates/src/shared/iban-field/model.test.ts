import assert from 'node:assert/strict';
import { test } from 'node:test';

import { readIban, spacedIban } from './model.ts';

// The examples of the IBAN registry, not real accounts.
const GERMAN = 'DE89370400440532013000';

test('spaces and case do not count', () => {
    assert.equal(readIban('de89 3704 0044 0532 0130 00'), GERMAN);
    assert.equal(readIban('GB82 WEST 1234 5698 7654 32'), 'GB82WEST12345698765432');
});

test('a wrong or a swapped digit is refused', () => {
    for (const text of ['DE89370400440532013001', 'DE98370400440532013000', 'DE89', '']) {
        assert.equal(
            readIban(text),
            undefined,
            text,
        );
    }
});

test('groups of four are shown', () => {
    assert.equal(spacedIban(GERMAN), 'DE89 3704 0044 0532 0130 00');
});
