/** A UUIDv7: the time first, so that new rows stand together in the index, then chance. */
export const newId = (now: Date): string => {
    const time = now.getTime().toString(16).padStart(12, '0');
    const [first = 0, ...rest] = crypto.getRandomValues(new Uint8Array(10));
    // The standard fixes the two highest bits of the fourth group to 10.
    const chance = [(first & 0x3f) | 0x80, ...rest]
        .map(byte => byte.toString(16).padStart(2, '0'))
        .join('');
    return [
        time.slice(0, 8),
        time.slice(8),
        `7${chance.slice(4, 7)}`,
        chance.slice(0, 4),
        chance.slice(7, 19),
    ].join('-');
};
