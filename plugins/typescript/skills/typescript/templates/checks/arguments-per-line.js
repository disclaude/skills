const WITH_PARAMETERS = [
    'ArrowFunctionExpression',
    'FunctionDeclaration',
    'FunctionExpression',
    'TSCallSignatureDeclaration',
    'TSConstructorType',
    'TSConstructSignatureDeclaration',
    'TSDeclareFunction',
    'TSEmptyBodyFunctionExpression',
    'TSFunctionType',
    'TSMethodSignature',
];

const is = value => token => token.type === 'Punctuator' && token.value === value;
const isBroken = ({ before, after }) => before.loc.end.line !== after.loc.start.line;

// @stylistic/jsx-function-call-newline wants line breaks around it, joining would undo them.
const isTallMarkup = ({ type, loc }) =>
    type.startsWith('JSX') && loc.start.line !== loc.end.line;

const split = (fixer, { after, before, isLast }) =>
    isLast ? fixer.insertTextBefore(after, '\n') : fixer.insertTextAfter(before, '\n');
const join = (fixer, { after, before, space }) =>
    fixer.replaceTextRange([before.range[1], after.range[0]], space);

/** From three on, each parameter or argument has its own line. Up to two share one if it fits. */
export const argumentsPerLine = {
    meta: {
        type: 'layout',
        fixable: 'whitespace',
        schema: [{ type: 'integer' }],
        defaultOptions: [100],
        messages: {
            apart: 'Put each parameter or argument on its own line.',
            together: 'Keep up to two parameters or arguments on one line.',
        },
    },
    create(context) {
        const { sourceCode } = context;
        const [width] = context.options;

        const gapsOf = ({ items, open, close }) => [
            { before: open, after: sourceCode.getTokenAfter(open), space: '' },
            ...items.slice(1).map(item => {
                const comma = sourceCode.getTokenBefore(item, is(','));
                return { before: comma, after: sourceCode.getTokenAfter(comma), space: ' ' };
            }),
            { before: sourceCode.getTokenBefore(close), after: close, space: '', isLast: true },
        ];

        const fits = ({ items, open, close }) => {
            const start = sourceCode.lines[open.loc.end.line - 1].slice(0, open.loc.end.column);
            const end = sourceCode.lines[close.loc.start.line - 1].slice(close.loc.start.column);
            const joined = items.map(item => sourceCode.getText(item)).join(', ');
            return `${start}${joined}${end}`.split('\n').every(line => line.length <= width);
        };

        const check = list => {
            const gaps = gapsOf(list);
            const isShort = list.items.length < 3;
            const hasComment = gaps.some(gap =>
                sourceCode.commentsExistBetween(gap.before, gap.after));
            if (isShort && (hasComment || !gaps.some(isBroken))) {
                return;
            }
            const isJoined = isShort && !list.items.some(isTallMarkup) && fits(list);
            const wrong = gaps.filter(gap => isBroken(gap) === isJoined);
            if (wrong.length > 0) {
                context.report({
                    loc: { start: list.open.loc.start, end: list.close.loc.end },
                    messageId: isJoined ? 'together' : 'apart',
                    fix: fixer => wrong.map(gap => (isJoined ? join : split)(fixer, gap)),
                });
            }
        };

        const checkArguments = node => {
            const items = node.arguments;
            if (items.length > 0) {
                const open = sourceCode.getTokenAfter(node.typeArguments ?? node.callee, is('('));
                check({ items, open, close: sourceCode.getLastToken(node) });
            }
        };

        const checkParameters = node => {
            const items = node.params;
            const open = items.length > 0 ? sourceCode.getTokenBefore(items[0]) : null;
            // A single parameter of an arrow function may stand without parentheses. The one before
            // it then belongs to the call around it.
            if (open !== null && is('(')(open) && open.range[0] >= node.range[0]) {
                check({ items, open, close: sourceCode.getTokenAfter(items.at(-1), is(')')) });
            }
        };

        return {
            CallExpression: checkArguments,
            NewExpression: checkArguments,
            ...Object.fromEntries(WITH_PARAMETERS.map(type => [type, checkParameters])),
        };
    },
};
