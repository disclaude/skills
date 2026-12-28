import assert from 'node:assert/strict';
import { test } from 'node:test';

import { isFoundBy } from './found-by.ts';

test('a search ignores case and accents', () => {
    const pairs = [
        ['osterreich', 'Österreich'],
        ['strasse', 'Hafenstraße'],
        ['Straße', 'HAFENSTRASSE'],
        [' cote ', "Côte d'Ivoire"],
        ['', 'anything'],
    ] as const;
    for (const [query, text] of pairs) {
        assert.ok(isFoundBy(query, text), query);
    }
});

test('one of several texts is enough', () => {
    assert.ok(isFoundBy(
        'ch',
        'Schweiz',
        'CH',
    ));
    assert.ok(!isFoundBy(
        'schweiz',
        'Schweden',
        'SE',
    ));
});
