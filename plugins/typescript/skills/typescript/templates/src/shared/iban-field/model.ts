/** The IBAN without spaces, or undefined if a digit is wrong. */
export const readIban = (text: string): string | undefined => {
    const typed = text.replace(/\s/g, '').toUpperCase();
    if (!/^[A-Z]{2}\d{2}[A-Z0-9]{11,30}$/.test(typed)) {
        return undefined;
    }
    // ISO 13616: the first four characters move to the end, A counts as 10, B as 11.
    const digits = (typed.slice(4) + typed.slice(0, 4))
        .replace(/[A-Z]/g, letter => String(letter.charCodeAt(0) - 55));
    return BigInt(digits) % 97n === 1n ? typed : undefined;
};

export const spacedIban = (iban: string): string => iban.replace(/.{4}(?=.)/g, '$& ');
