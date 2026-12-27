# Fallen

## Bleibt stehen

- `useState(props.x)` liest `props.x` nur beim ersten Lauf.
- `setOpen(true); send(open);` schickt noch den alten Wert. Er gilt bis zum naechsten Lauf.

## Verschwindet

- Eine Ausnahme beim Zeichnen ohne Fehlergrenze leert die ganze Seite, auch den Kopf daneben.
- Eine Komponente, die in einer anderen entsteht, ist bei jedem Lauf eine neue. Eingaben und Fokus darin gehen verloren.
- Ein Dialog aus Radix ohne eigenen `Trigger` gibt den Fokus an die Seite zurueck, nicht an den Knopf. Base UI gibt
  ihn richtig zurueck. Betrifft Bestand mit Radix.

## Doppelt

- `StrictMode` startet jeden Effekt im Entwicklungsmodus zweimal. Raeum auf, statt es abzuschalten.

## React Compiler

- Er merkt sich `new Date()` mit. Nach drei Stunden und einem neuen Lesen mit gleichen Daten stand dort noch die alte
  Zeit.
  `react-hooks/purity` meldet `Date.now()`, aber nicht `new Date()`. Den sperrt `CLOCK` aus `typescript`.
- TanStack Virtual und Table vertragen ihn nicht (`react-hooks/incompatible-library`).

## Server

- Datum, Zeitzone oder Zufall beim Zeichnen ergeben auf dem Server etwas anderes als im Browser. React meldet dann einen
  Hydration-Fehler. Nimm die feste Zone aus `time.ts`.

## Bestand

- `useEffect(() => setItems(data.items), [data.items])` ist eine Kopie der Serverdaten. Zeig `data.items` direkt.
- `forwardRef` entfaellt in React 19, `ref` ist eine gewoehnliche Prop.
