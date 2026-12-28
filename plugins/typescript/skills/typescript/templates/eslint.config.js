import js from '@eslint/js';
import stylistic from '@stylistic/eslint-plugin';
import { defineConfig } from 'eslint/config';
import a11y from 'eslint-plugin-jsx-a11y-x';
import tseslint from 'typescript-eslint';

import { argumentsPerLine } from './checks/arguments-per-line.js';

// A later block replaces the options of the same rule, so each block lists everything it needs.
const imports = (...patterns) => ({
    'no-restricted-imports': ['error', { paths: BANNED, patterns }],
});
const syntax = (...rules) => ({
    'no-restricted-syntax': ['error', ...[...IMMUTABLE, ...rules].map(toOption)],
});
const toOption = ([message, selector]) => ({ message, selector });
const ban = (message, ...group) => ({ message, group });

const BANNED = [{ name: 'node:test', importNames: ['mock'], message: 'No mocks.' }];
const NO_PACKAGES = { message: 'Pure functions know no library.', regex: '^[^.]' };
const NO_WORKER = ban('The browser reaches the worker only over HTTP.', '**/worker/**');
const VIEW = [
    ban('A view takes its display type from types.ts.', '**/wire/**'),
    ban(
        'Only a container loads and writes.',
        '**/queries.ts',
        '@tanstack/*-query',
    ),
    ban(
        'Only a container navigates.',
        '@tanstack/*-router',
        'react-router',
    ),
];
const CONTAINER = ban(
    'A picture shows a view, a container would load.',
    '**/*Area.tsx',
    '**/routes/**',
);
const ROUTE = ban(
    'A route calls only its access.',
    '**/lookup.ts',
    '**/repository.ts',
    '**/rules.ts',
    '**/usecase.ts',
);
const OTHER_AREA = {
    message: 'Ask the other area through its lookup.ts.',
    regex: String.raw`^\.\./.+/repository\.ts$`,
};

const LOCAL = 'VariableDeclarator > Identifier > TSTypeAnnotation';
const IMMUTABLE = [
    ['Mark the property readonly.', 'TSPropertySignature[readonly=false]'],
    [
        'Use readonly T[]. Only a local variable may hold a mutable list.',
        `TSArrayType:not(TSTypeOperator > *):not(TSRestType > *):not(${LOCAL} > *)`,
    ],
    [
        'Use ReadonlyArray, ReadonlyMap or ReadonlySet.',
        `TSTypeReference[typeName.name=/^(Array|Map|Set)$/]:not(${LOCAL} > *)`,
    ],
    [
        'No global mutable state.',
        ':matches(Program, ExportNamedDeclaration) > VariableDeclaration[kind="let"]',
    ],
];
const CLOCK = [
    ['Take the time as a parameter.', 'NewExpression[callee.name="Date"][arguments.length=0]'],
    ['Take the time as a parameter.', 'MemberExpression[object.name="Date"][property.name="now"]'],
    ['Format in time.ts.', 'MemberExpression[property.name=/^toLocale(Date|Time)?String$/]'],
];
const SQL = ['Only a repository talks to D1.', 'MemberExpression[property.name="prepare"]'];
const FETCH = [
    'Use call from wire/call.ts, it has a time limit.',
    'CallExpression[callee.name="fetch"]',
];
const SLEEP = [
    'Set the time, never wait for it.',
    'CallExpression:matches([callee.name="setTimeout"], [callee.property.name="waitForTimeout"])',
];
const MOCKS = [
    'No mocks.',
    'MemberExpression[object.name="vi"][property.name=/^(mock|doMock|fn|spyOn)$/]',
];
const KEYS = ['Keys stand in queries.ts.', 'Property[key.name="queryKey"] > ArrayExpression'];
const NAMED = ['id', 'aria-label', 'aria-labelledby'].join('|');
const BARE_FIELD = [
    'Put the field into a label or name it.',
    'JSXOpeningElement[name.name=/^(input|select|textarea)$/]'
    + `:not(:has(JSXAttribute[name.name=/^(${NAMED})$/]))`
    + ':not(:has(JSXAttribute[name.name="type"][value.value="hidden"]))'
    + ':not(JSXElement[openingElement.name.name="label"] *)',
];
const DYNAMIC = [
    'A view loads nothing. no-restricted-imports does not see import().',
    'ImportExpression[source.value=/wire|worker|queries/]',
];
const WORDS = 'a|abbr|b|code|em|i|kbd|small|span|strong|time';
const WORD = `JSXElement[openingElement.name.name=/^(${WORDS})$/]`;
const VALUE = String.raw`JSXExpressionContainer:not([expression.value=/^\s+$/])`;
const IN_LINE = `:matches(${WORD}, ${VALUE})`;
const LINE_END = 'Write {" "}: a line break beside a word element or a value leaves no space.';
const LOST_SPACE = [
    [LINE_END, String.raw`JSXText[value=/\S\s*\n\s*$/] + ${IN_LINE}`],
    [LINE_END, String.raw`${IN_LINE} + JSXText[value=/^\s*\n\s*\S/]`],
    [LINE_END, String.raw`${WORD} + JSXText[value=/^\s*\n\s*$/] + ${WORD}`],
];

const WIDTH = 100;
const BASE = stylistic.configs.customize({ indent: 4, semi: true });
const INDENT = BASE.rules['@stylistic/indent'][2];
const TEXT_ONLY = String.raw`^\s*([\w-]+(: |=))?(['"\x60]).*\3,?$`;
const COMMAS = Object.fromEntries(
    ['arrays', 'enums', 'exports', 'functions', 'imports', 'objects', 'tuples']
        .map(kind => [kind, 'always-multiline']),
);
const LAYOUT = {
    '@stylistic/arrow-parens': ['error', 'as-needed'],
    '@stylistic/brace-style': ['error', '1tbs'],
    // In .tsx the comma of <T,> tells a type parameter from a tag.
    '@stylistic/comma-dangle': ['error', { ...COMMAS, generics: 'ignore' }],
    '@stylistic/indent': ['error', 4, { ...INDENT, offsetTernaryExpressions: false }],
    // Its fix loses a space between a text and an expression.
    '@stylistic/jsx-one-expression-per-line': 'off',
    // Parentheses belong to local/arguments-per-line, two rules would undo each other.
    '@stylistic/list-style': ['error', { overrides: { '()': 'off' } }],
    '@stylistic/max-len': [
        'error',
        { code: WIDTH, ignorePattern: TEXT_ONLY, ignoreRegExpLiterals: true, ignoreUrls: true },
    ],
    '@stylistic/multiline-ternary': ['error', 'always-multiline', { ignoreJSX: true }],
    '@stylistic/operator-linebreak': ['error', 'before', { overrides: { '=': 'after' } }],
    '@stylistic/quotes': ['error', 'single', { avoidEscape: true }],
    'local/arguments-per-line': ['error', WIDTH],
};

const ACCESSIBLE = {
    ...a11y.configs.strict.rules,
    // It reports a field inside its label, BARE_FIELD checks those.
    'jsx-a11y-x/control-has-associated-label': [
        'error',
        { ignoreElements: ['input', 'select', 'textarea'] },
    ],
};

const CONTAINERS = ['src/**/*Area.tsx', 'src/routes/**', 'src/main.tsx'];
const TESTS = ['**/*.test.{ts,tsx}'];

export default defineConfig(
    { ignores: ['**/*.d.ts', '**/*.gen.ts', '.wrangler/', 'dist/'] },
    js.configs.recommended,
    {
        files: ['**/*.{js,ts,tsx}'],
        extends: [BASE],
        plugins: { local: { rules: { 'arguments-per-line': argumentsPerLine } } },
        rules: LAYOUT,
    },
    {
        files: ['**/*.{ts,tsx}'],
        extends: [tseslint.configs.strictTypeChecked],
        languageOptions: {
            parserOptions: { project: ['./tsconfig.json', './tsconfig.worker.json'] },
        },
        rules: {
            'no-param-reassign': ['error', { props: true }],
            'prefer-const': 'error',
            '@typescript-eslint/consistent-type-definitions': ['error', 'type'],
            // A callback may read () => props.onAction({ type: 'open' }).
            '@typescript-eslint/no-confusing-void-expression': [
                'error',
                { ignoreArrowShorthand: true },
            ],
            '@typescript-eslint/no-floating-promises': [
                'error',
                {
                    allowForKnownSafeCalls: [
                        { from: 'package', name: 'test', package: 'node:test' },
                    ],
                },
            ],
            '@typescript-eslint/no-unsafe-type-assertion': 'error',
            '@typescript-eslint/no-unused-vars': ['error', { argsIgnorePattern: '^_' }],
            '@typescript-eslint/switch-exhaustiveness-check': 'error',
            ...imports(NO_WORKER),
            ...syntax(
                ...CLOCK,
                SQL,
                FETCH,
                KEYS,
                ...LOST_SPACE,
            ),
        },
    },
    {
        files: ['**/*.tsx'],
        plugins: { 'jsx-a11y-x': a11y },
        // Solid writes for, React htmlFor.
        settings: { 'jsx-a11y-x': { attributes: { for: ['for', 'htmlFor'] } } },
        rules: ACCESSIBLE,
    },
    {
        files: ['src/**/*.tsx'],
        ignores: [...CONTAINERS, ...TESTS],
        rules: {
            ...imports(...VIEW, NO_WORKER),
            ...syntax(
                ...CLOCK,
                SQL,
                FETCH,
                DYNAMIC,
                KEYS,
                BARE_FIELD,
                ...LOST_SPACE,
            ),
        },
    },
    {
        files: ['**/*.stories.tsx'],
        rules: imports(
            ...VIEW,
            CONTAINER,
            NO_WORKER,
        ),
    },
    { files: ['src/**/types.ts'], rules: imports(...VIEW, NO_WORKER) },
    {
        files: ['src/**/queries.ts'],
        rules: syntax(
            ...CLOCK,
            SQL,
            FETCH,
        ),
    },
    {
        files: ['src/wire/call.ts'],
        rules: syntax(
            ...CLOCK,
            SQL,
            KEYS,
        ),
    },
    { files: ['src/**/model.ts'], rules: imports(NO_PACKAGES, NO_WORKER) },
    { files: ['src/worker/**'], rules: imports(OTHER_AREA) },
    { files: ['src/worker/**/rules.ts'], rules: imports(NO_PACKAGES, OTHER_AREA) },
    { files: ['src/worker/**/route.ts'], rules: imports(ROUTE) },
    { files: ['src/worker/**/repository.ts'], rules: syntax(...CLOCK) },
    { files: ['src/time.ts'], rules: syntax(SQL) },
    {
        // The router reads its routes from an interface that the project extends.
        files: ['src/router.ts'],
        rules: { '@typescript-eslint/consistent-type-definitions': 'off' },
    },
    { files: TESTS, rules: syntax(SLEEP, MOCKS) },
);
