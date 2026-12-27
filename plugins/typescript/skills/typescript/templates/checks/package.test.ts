import assert from 'node:assert/strict';
import { globSync } from 'node:fs';
import { test } from 'node:test';
import { z } from 'zod';

import manifest from '../package.json' with { type: 'json' };

const sections = z.object({
    dependencies: z.record(z.string(), z.string()),
    devDependencies: z.record(z.string(), z.string()),
});
const { dependencies, devDependencies } = sections.parse(manifest);
const packages = Object.entries({ ...dependencies, ...devDependencies });
const { scripts } = z.object({ scripts: z.record(z.string(), z.string()) }).parse(manifest);

test('every version is exact', () => {
    assert.ok(packages.length > 0);
    const ranges = packages.filter(([, version]) => !/^\d+\.\d+\.\d+(-[\w.]+)?$/.test(version));
    assert.deepEqual(ranges, []);
});

test('no library for mocks or for global state', () => {
    const banned =
        /^(jest|sinon|testdouble|ts-mockito|msw|nock|.*-mock|zustand|jotai|redux|@reduxjs\/.*|mobx)$/;
    const found = packages.filter(([name]) => banned.test(name));
    assert.deepEqual(found, []);
});

test('every kind of test belongs to a check', () => {
    const entries = Object.entries(scripts);
    const checks = entries.filter(([name]) => name.startsWith('check')).map(([, run]) => run);
    const steps = checks.join(' && ').replaceAll('npm test', 'npm run test').split(' && ');
    const tests = entries.map(([name]) => name).filter(name => name.startsWith('test'));
    assert.deepEqual(tests.filter(name => !steps.includes(`npm run ${name}`)), []);
});

// npm test runs the pure functions. These two kinds need Vitest, and without it nobody misses them.
const VITEST = { 'test:component': 'src/**/*.test.tsx', 'test:worker': 'src/worker/**/*.test.ts' };

test('no test file waits for a command that does not exist', () => {
    const idle = Object.entries(VITEST).filter(([name, files]) =>
        !(name in scripts) && globSync(files).length > 0);
    assert.deepEqual(idle, []);
});
