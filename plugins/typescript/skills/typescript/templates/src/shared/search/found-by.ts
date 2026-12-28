/** Without case and accents: "strasse" finds "Straße", "osterreich" finds "Österreich". */
const folded = (text: string): string =>
    text.normalize('NFD').replace(/\p{M}/gu, '').toLowerCase().replaceAll('ß', 'ss');

export const isFoundBy = (query: string, ...texts: readonly string[]): boolean => {
    const wanted = folded(query.trim());
    return texts.some(text => folded(text).includes(wanted));
};
