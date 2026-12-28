const GROUPED = /^\d{1,3}([. ]\d{3})+$/;
// One point with one or two digits behind it was typed on a number pad and means a comma.
const POINTED = /^(\d+)\.(\d{1,2})$/;

/** German input in the smallest unit, or undefined if the text could mean two amounts. */
export const readAmount = (text: string, decimals: number): number | undefined => {
    const typed = text.trim().replace(POINTED, '$1,$2');
    const [whole = '', fraction = '', ...rest] = typed.split(',');
    const units = GROUPED.test(whole) ? whole.replace(/[. ]/g, '') : whole;
    if (
        !/^\d+$/.test(units)
        || !/^\d*$/.test(fraction)
        || fraction.length > decimals
        || rest.length > 0
    ) {
        return undefined;
    }
    const amount = Number(units + fraction.padEnd(decimals, '0'));
    return Number.isSafeInteger(amount) ? amount : undefined;
};
