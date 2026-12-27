import { z } from 'zod';

/** Reads a point in time, with any offset, as a Date. */
export const time = z.iso.datetime({ offset: true }).transform(text => new Date(text));

export type Report = (line: string) => void;

const toConsole: Report = line => {
    console.warn(line);
};

// Names path and code only: the message of an issue may quote parts of the input.
const reasonOf = (error: z.ZodError): string =>
    error.issues.map(issue => `${issue.path.join('.')} ${issue.code}`).join(', ');

/** Skips an entry it cannot read. Never for a list the client writes back. */
export const tolerantList = <T extends z.ZodType>(
    name: string,
    item: T,
    report: Report = toConsole,
) =>
    z.array(z.unknown()).transform((entries): readonly z.output<T>[] =>
        entries.flatMap((entry, at) => {
            const read = item.safeParse(entry);
            if (read.success) {
                return [read.data];
            }
            report(`unknown entry in ${name}[${String(at)}]: ${reasonOf(read.error)}`);
            return [];
        }));

/** Reads a value it does not know as 'unknown'. A missing value stays an error. */
export const openEnum = <const T extends readonly [string, ...string[]]>(values: T) =>
    z.enum(values).or(z.string().transform(() => 'unknown' as const));

/** Reads null and a missing key as undefined, the only form of absence behind the boundary. */
export const absent = <T extends z.ZodType>(schema: T) =>
    schema.nullish().transform(value => value ?? undefined);
