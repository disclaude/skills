import { z } from 'zod';

import { time } from './read.ts';

/** The header of a row that more than one person may change. An answer carries it flat. */
export const versionedSchema = z.object({
    id: z.uuid(),
    version: z.int(),
    createdAt: time,
    updatedAt: time,
    createdBy: z.string(),
    updatedBy: z.string(),
});
export type Versioned = Readonly<z.infer<typeof versionedSchema>>;

const cached = z.object({ value: z.object({ version: z.int() }) });
const versionOf = (answer: unknown): number | undefined =>
    cached.safeParse(answer).data?.value.version;

/** A late answer never replaces a newer state, whether it comes from reading or saving. */
export const newest = (known: unknown, next: unknown): unknown =>
    (versionOf(known) ?? 0) > (versionOf(next) ?? Infinity) ? known : next;

export type OwnChange = { readonly from: number; readonly to: number };

/** Lifts the version of an edit over the user's own changes. Those are no conflict. */
export const afterOwnChanges = (version: number, changes: readonly OwnChange[]): number =>
    changes.reduce((at, { from, to }) => at === from ? to : at, version);
