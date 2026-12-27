import stylistic from '@stylistic/eslint-plugin';
import { Linter } from 'eslint';
import assert from 'node:assert/strict';
import { test } from 'node:test';
import tseslint from 'typescript-eslint';

import { argumentsPerLine } from './arguments-per-line.js';

const config = {
    files: ['**/*.tsx'],
    languageOptions: { parser: tseslint.parser },
    plugins: {
        '@stylistic': stylistic,
        'local': { rules: { 'arguments-per-line': argumentsPerLine } },
    },
    rules: {
        '@stylistic/comma-dangle': ['error', 'always-multiline'],
        '@stylistic/indent': ['error', 4],
        '@stylistic/jsx-function-call-newline': 'error',
        'local/arguments-per-line': ['error', 60],
    },
};
const lint = code => new Linter().verify(
    code,
    config,
    'case.tsx',
);
const fix = code => new Linter().verifyAndFix(
    code,
    config,
    'case.tsx',
);

const FIXED = {
    'a call with three arguments': [
        'change(id, version, address);',
        'change(\n    id,\n    version,\n    address,\n);',
    ],
    'new with three arguments': [
        'new Order(id, version, address);',
        'new Order(\n    id,\n    version,\n    address,\n);',
    ],
    'three parameters before a body': [
        'function change(id: Id, version: number, address: Address) {\n    save(id);\n}',
        'function change(\n    id: Id,\n    version: number,\n    address: Address,\n) {\n    save(id);\n}',
    ],
    'a function type': [
        'type Change = (id: Id, version: number, address: Address) => void;',
        'type Change = (\n    id: Id,\n    version: number,\n    address: Address,\n) => void;',
    ],
    'an arrow function as the last of three': [
        'schedule(id, 5, () => {\n    run(id);\n});',
        'schedule(\n    id,\n    5,\n    () => {\n        run(id);\n    },\n);',
    ],
    'a call within a call': [
        'ship(id, pick(a, b, c), now);',
        'ship(\n    id,\n    pick(\n        a,\n        b,\n        c,\n    ),\n    now,\n);',
    ],
    'type arguments': [
        'pick<A, B, C>(a, b, c);',
        'pick<A, B, C>(\n    a,\n    b,\n    c,\n);',
    ],
    'comments between the arguments': [
        'change(id, /* seen */ version, address);',
        'change(\n    id,\n    /* seen */ version,\n    address,\n);',
    ],
    'a call in an attribute': [
        '<Row content={toRow(order, now, zone)} />;',
        '<Row content={toRow(\n    order,\n    now,\n    zone,\n)} />;',
    ],
    'markup on several lines as the first of two': [
        'draw(\n    <Row>\n        {text}\n    </Row>, target);',
        'draw(\n    <Row>\n        {text}\n    </Row>,\n    target,\n);',
    ],
    'two arguments on several lines': [
        'cancel(\n    db,\n    order,\n);',
        'cancel(db, order);',
    ],
    'two arguments too long for one line': [
        'changeDeliveryAddress(databaseOfTheShop,\n    addressOfTheCustomer);',
        'changeDeliveryAddress(\n    databaseOfTheShop,\n    addressOfTheCustomer,\n);',
    ],
    // Without its own parentheses the parameter stands behind the one of the call around it.
    'a call in an arrow function without parentheses': [
        'orders.map(order => toRow(order, now, zone));',
        'orders.map(order => toRow(\n    order,\n    now,\n    zone,\n));',
    ],
    'a call in an async arrow function': [
        'orders.map(async order => save(order, now, zone));',
        'orders.map(async order => save(\n    order,\n    now,\n    zone,\n));',
    ],
    'a call in an arrow function as the last of two': [
        'read(url, answer => toRow(answer, now, zone));',
        'read(url, answer => toRow(\n    answer,\n    now,\n    zone,\n));',
    ],
    'a call in an arrow function as the last of three': [
        'read(url, 5, answer => toRow(answer, now, zone));',
        'read(\n    url,\n    5,\n    answer => toRow(\n        answer,\n        now,\n        zone,\n    ),\n);',
    ],
    'a call in an arrow function with a body': [
        'orders.map(order => {\n    return toRow(order, now, zone);\n});',
        'orders.map(order => {\n    return toRow(\n        order,\n        now,\n        zone,\n    );\n});',
    ],
    'a call in nested arrow functions': [
        'shops.map(shop => shop.orders.map(order => toRow(shop, order, now)));',
        'shops.map(shop => shop.orders.map(order => toRow(\n    shop,\n    order,\n    now,\n)));',
    ],
    'a call in an arrow function in markup': [
        '<ul>{rows.map(row => toItem(row, now, zone))}</ul>;',
        '<ul>{rows.map(row => toItem(\n    row,\n    now,\n    zone,\n))}</ul>;',
    ],
    'a call in an arrow function in an attribute': [
        '<Row onOpen={id => open(id, now, zone)} />;',
        '<Row onOpen={id => open(\n    id,\n    now,\n    zone,\n)} />;',
    ],
};

for (const [name, [before, after]] of Object.entries(FIXED)) {
    test(`${name}: is reported, fixed and then left alone`, () => {
        assert.ok(lint(before).some(({ ruleId }) => ruleId === 'local/arguments-per-line'));
        assert.deepEqual(fix(before), { fixed: true, messages: [], output: after });
        assert.deepEqual(lint(after), []);
    });
}

const LEFT_ALONE = {
    'two arguments': 'cancel(db, order);',
    'an arrow function as the last of two': 'test(name, () => {\n    run();\n});',
    'one parameter without parentheses': 'orders.map(order => order.id);',
    'one parameter without parentheses before a tall body':
        'orders.map(order => ({\n    id: order.id,\n}));',
    'markup on several lines as the only argument':
        'draw(\n    <Row>\n        {text}\n    </Row>,\n);',
    'two arguments with a comment': 'cancel(\n    // the old one\n    db,\n    order,\n);',
};

for (const [name, code] of Object.entries(LEFT_ALONE)) {
    test(`${name}: is left alone`, () => {
        assert.deepEqual(lint(code), []);
    });
}
