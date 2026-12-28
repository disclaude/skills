import parsePhoneNumber from 'libphonenumber-js';
import type { CountryCode } from 'libphonenumber-js';

export type PhoneNumber = {
    /** E.164, such as +491713920012. */
    readonly stored: string;
    readonly shown: string;
    readonly country: CountryCode | undefined;
    /** False only warns: the numbering plans in the package grow old. */
    readonly isPossible: boolean;
};

/** The chosen country counts only for a number that names none itself. */
export const readPhoneNumber = (text: string, chosen: CountryCode): PhoneNumber | undefined => {
    const number = parsePhoneNumber(text.trim().replace(/^00/, '+'), chosen);
    return number === undefined
        ? undefined
        : {
            stored: number.number,
            shown: number.formatInternational(),
            country: number.country,
            isPossible: number.isPossible(),
        };
};
