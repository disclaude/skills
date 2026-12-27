import { globSync, readFileSync } from 'node:fs';

export type Sheet = { readonly file: string; readonly css: string };
export type Pair = readonly [front: string, back: string, atLeast: number];
type Declaration = { readonly name: string; readonly value: string };

const FUNCTIONS = 'rgba?|hsla?|hwb|lab|lch|oklab|oklch|color';
const NAMES = [
    'aliceblue antiquewhite aqua aquamarine azure beige bisque black blanchedalmond blue',
    'blueviolet brown burlywood cadetblue chartreuse chocolate coral cornflowerblue cornsilk',
    'crimson cyan darkblue darkcyan darkgoldenrod darkgray darkgreen darkgrey darkkhaki',
    'darkmagenta darkolivegreen darkorange darkorchid darkred darksalmon darkseagreen',
    'darkslateblue darkslategray darkslategrey darkturquoise darkviolet deeppink deepskyblue',
    'dimgray dimgrey dodgerblue firebrick floralwhite forestgreen fuchsia gainsboro ghostwhite',
    'gold goldenrod gray green greenyellow grey honeydew hotpink indianred indigo ivory khaki',
    'lavender lavenderblush lawngreen lemonchiffon lightblue lightcoral lightcyan',
    'lightgoldenrodyellow lightgray lightgreen lightgrey lightpink lightsalmon lightseagreen',
    'lightskyblue lightslategray lightslategrey lightsteelblue lightyellow lime limegreen linen',
    'magenta maroon mediumaquamarine mediumblue mediumorchid mediumpurple mediumseagreen',
    'mediumslateblue mediumspringgreen mediumturquoise mediumvioletred midnightblue mintcream',
    'mistyrose moccasin navajowhite navy oldlace olive olivedrab orange orangered orchid',
    'palegoldenrod palegreen paleturquoise palevioletred papayawhip peachpuff peru pink plum',
    'powderblue purple rebeccapurple red rosybrown royalblue saddlebrown salmon sandybrown',
    'seagreen seashell sienna silver skyblue slateblue slategray slategrey snow springgreen',
    'steelblue tan teal thistle tomato turquoise violet wheat white whitesmoke yellow',
    'yellowgreen',
].join(' ').replaceAll(' ', '|');
const COLOR = new RegExp(
    String.raw`#[\da-f]{3,8}\b|(?<![\w-])(?:(?:${FUNCTIONS})\(|(?:${NAMES})(?![\w(-]))`,
    'i',
);
/** Here a word such as linen names a font or an area. */
const OWN_NAMES = /^(animation|container|font|grid|view-transition)/;

const NESTED = String.raw`\((?:[^()]|\((?:[^()]|\([^()]*\))*\))*\)`;
const HALF = String.raw`((?:[^(),]|${NESTED})+)`;
const LIGHT_DARK = new RegExp(String.raw`light-dark\(${HALF},${HALF}\)`, 'g');
const SILENT = /"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|\/\*[\s\S]*?\*\/|url\([^)]*\)/g;

export const styleOf = (file: string, text: string): string =>
    file.endsWith('.astro')
        ? [...text.matchAll(/<style[^>]*>([\s\S]*?)<\/style>/g)].map(([, css]) => css).join('\n')
        : text;

export const readSheets = (pattern: string): readonly Sheet[] =>
    globSync(pattern).map(file => ({ file, css: styleOf(file, readFileSync(file, 'utf8')) }));

const declarationsOf = (css: string): readonly Declaration[] =>
    [...css.replaceAll(SILENT, '').matchAll(/([\w-]+)\s*:\s*([^;{}]+)(?=[;}])/g)]
        .map(([, name = '', value = '']) => ({ name, value: value.trim() }));

const isFixed = ({ name, value }: Declaration): boolean =>
    !OWN_NAMES.test(name) && COLOR.test(value);

/** Only the file with the tokens may write a colour, and only for light and dark at once. */
export const violationsIn = (sheets: readonly Sheet[], tokens: string): readonly string[] =>
    sheets.flatMap(({ file, css }) => {
        const all = declarationsOf(css);
        const isToken = ({ name }: Declaration) => file === tokens && name.startsWith('--');
        const fixed = all.filter(one => !isToken(one) && isFixed(one));
        const single = all.filter(one =>
            isToken(one) && COLOR.test(one.value.replaceAll(LIGHT_DARK, '')));
        const isDark = all.some(({ name, value }) =>
            name === 'color-scheme' && /^(light dark|dark light)$/.test(value));
        const wide = css.replaceAll(SILENT, '').match(/@media[^{;]*\bwidth\b[^{;]*/g) ?? [];
        return [
            ...fixed.map(({ name, value }) => `${name}: ${value} is no token`),
            ...single.map(({ name }) => `${name} is not written as light-dark(…, …)`),
            ...(file === tokens && !isDark ? ['color-scheme: light dark is missing'] : []),
            ...wide.map(rule => `${rule.trim()} asks for the window, use @container`),
        ].map(text => `${file}: ${text}`);
    });

const toLinear = (part: number): number =>
    part <= 0.04045 ? part / 12.92 : ((part + 0.055) / 1.055) ** 2.4;

const weigh = (parts: readonly number[]): number => {
    const [red = 0, green = 0, blue = 0] = parts.map(part => Math.min(1, Math.max(0, part)));
    return 0.2126 * red + 0.7152 * green + 0.0722 * blue;
};

const luminanceOf = (color: string): number => {
    if (/^#[\da-f]{6}$/i.test(color)) {
        const bytes = color.slice(1).match(/../g) ?? [];
        return weigh(bytes.map(byte => toLinear(Number.parseInt(byte, 16) / 255)));
    }
    const oklch = /^oklch\(([\d.]+) ([\d.]+) ([\d.]+)\)$/.exec(color);
    if (oklch === null) {
        throw new Error(`Cannot weigh ${color}, write #rrggbb or oklch(0.6 0.1 30)`);
    }
    const [base = 0, chroma = 0, hue = 0] = oklch.slice(1).map(Number);
    const a = chroma * Math.cos(hue * Math.PI / 180);
    const b = chroma * Math.sin(hue * Math.PI / 180);
    const long = (base + 0.3963377774 * a + 0.2158037573 * b) ** 3;
    const middle = (base - 0.1055613458 * a - 0.0638541728 * b) ** 3;
    const short = (base - 0.0894841775 * a - 1.291485548 * b) ** 3;
    return weigh([
        4.0767416621 * long - 3.3077115913 * middle + 0.2309699292 * short,
        -1.2684380046 * long + 2.6097574011 * middle - 0.3413193965 * short,
        -0.0041960863 * long - 0.7034186147 * middle + 1.707614701 * short,
    ]);
};

/** Names each pair that is too weak in light or dark, by the formula of WCAG 2.2. */
export const weakPairsIn = (css: string, pairs: readonly Pair[]): readonly string[] => {
    const values = new Map(declarationsOf(css).map(({ name, value }) => [name, value]));
    const resolve = (name: string, half: '$1' | '$2'): string => {
        const value = (values.get(name) ?? 'nothing').replaceAll(LIGHT_DARK, half).trim();
        const other = /^var\((--[\w-]+)\)$/.exec(value)?.[1];
        return other === undefined ? value : resolve(other, half);
    };
    return pairs.flatMap(([front, back, atLeast]) =>
        ([['light', '$1'], ['dark', '$2']] as const).flatMap(([theme, half]) => {
            const [low = 0, high = 0] = [front, back]
                .map(name => luminanceOf(resolve(name, half)))
                .toSorted((one, other) => one - other);
            const contrast = (high + 0.05) / (low + 0.05);
            return contrast >= atLeast
                ? []
                : [`${front} on ${back}, ${theme}: ${contrast.toFixed(2)}, not ${String(atLeast)}`];
        }));
};
