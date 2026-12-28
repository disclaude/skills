import assert from 'node:assert/strict';
import { test } from 'node:test';

import { readAmount } from './model.ts';

test('an amount has one meaning', () => {
    const cases = [
        { text: '1234,5', decimals: 2, amount: 123_450 },
        { text: '1.234,50', decimals: 2, amount: 123_450 },
        { text: '1 234,50', decimals: 2, amount: 123_450 },
        { text: '12.50', decimals: 2, amount: 1_250 },
        { text: '1.234', decimals: 2, amount: 123_400 },
        { text: '1.234.567', decimals: 2, amount: 123_456_700 },
        { text: '0,05', decimals: 2, amount: 5 },
        { text: '500', decimals: 0, amount: 500 },
        { text: '1,234', decimals: 3, amount: 1_234 },
    ];
    for (const { text, decimals, amount } of cases) {
        assert.equal(
            readAmount(text, decimals),
            amount,
            text,
        );
    }
});

test('an unclear amount is refused, not guessed', () => {
    for (const text of ['1,234', '1,234.50', '1.23.456', '1,2,3', '12.3456', '-5', ',5', '', 'x']) {
        assert.equal(
            readAmount(text, 2),
            undefined,
            text,
        );
    }
    assert.equal(readAmount('12.50', 0), undefined);
    assert.equal(readAmount('99999999999999999', 2), undefined);
});
