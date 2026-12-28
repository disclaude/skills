import assert from 'node:assert/strict';
import { test } from 'node:test';

import { readPhoneNumber } from './phone-number.ts';

// Nobody owns these: 0171 39200xx, 06 39 98 xx xx and 555 01xx are reserved for films and books.
const GERMAN = '+491713920012';
const FRENCH = '+33639980012';
const AMERICAN = '+12125550123';

test('every usual spelling gives the same number', () => {
    const spellings = [
        '+49 171 3920012',
        '0049 171 3920012',
        '0171 3920012',
        '(0171) 392-00-12',
        '+49 (0) 171 / 392 00-12',
        '(0049) 171 3920012',
    ];
    for (const text of spellings) {
        const number = readPhoneNumber(text, 'DE');
        assert.deepEqual(
            number,
            { stored: GERMAN, shown: '+49 171 3920012', country: 'DE', isPossible: true },
            text,
        );
    }
});

test('a number that names its country wins over the chosen one', () => {
    assert.equal(readPhoneNumber('0033 6 39 98 00 12', 'DE')?.country, 'FR');
    assert.equal(readPhoneNumber('0049 171 3920012', 'US')?.stored, GERMAN);
});

test('some numbers with +1 do not tell their country', () => {
    const number = readPhoneNumber('+1 555 555 0123', 'DE');
    assert.equal(number?.stored, '+15555550123');
    assert.equal(number.country, undefined);
});

test('a number of the wrong length only warns', () => {
    assert.equal(readPhoneNumber('12', 'DE')?.isPossible, false);
    assert.equal(readPhoneNumber('+1 212 555', 'DE')?.isPossible, false);
});

test('empty and text are no number', () => {
    for (const text of ['', '  ', 'Text', '+49']) {
        assert.equal(
            readPhoneNumber(text, 'DE'),
            undefined,
            text,
        );
    }
});

test('what is stored reads back as the same number', () => {
    // Italy keeps the leading zero. This number is too short to belong to anybody.
    for (const text of [GERMAN, FRENCH, AMERICAN, '+390612']) {
        const number = readPhoneNumber(text, 'DE');
        assert.equal(number?.stored, text);
        assert.equal(readPhoneNumber(number.shown, 'DE')?.stored, text);
    }
});
