# Fallen

## Bleibt stehen

- `new Date()` am Anfang des Containers ist die Zeit des ersten Aufrufs, im `createMemo` die der letzten Aenderung. Nimm
  `dataUpdatedAt`.
- Der Rumpf eines Callbacks liest auch nur einmal: In `{state => { const n = state().n; return …; }}` bleibt `n` stehen.
  Lies `state().n` im JSX.
- `setOpen(true); open();` liefert noch den alten Wert, bis der laufende Handler fertig ist oder `flush()` laeuft.

## Wird zurueckgehalten

- Laeuft ein Lesen, haengt alles, was zusammen mit `query.data` berechnet wird. Siehe Regel 3 in [queries](queries.md).
- Was du im selben Handler setzt, in dem ein Neuladen beginnt, zeigt Solid erst mit der Antwort. Nach
  `void queryClient.invalidateQueries(…); setOpen(false);` bleibt das Menue so lange offen.
  `onFlush(() => setOpen(false))` loest es heraus.

## Steht ganz still

- Eine Ausnahme beim Zeichnen ohne `<Errored>` darueber haelt jede weitere Aktualisierung der Seite an
  (`REACTIVITY_HALTED`). Mit `<Errored fallback={…}>` um den Bereich laeuft der Rest weiter.

## Verschwindet

- Ein `<input value={name()}>` ohne `onInput` verliert den getippten Text, sobald sich daneben ein anderes Attribut
  aendert, etwa `aria-invalid`.
  In einem Formular, das nur sendet, nimm `defaultValue`: Das Feld behaelt den Text, und `FormData` liest ihn beim
  Absenden. Einem neuen Serverstand folgt es nicht. Wer einen vorhandenen Datensatz bearbeitet, bleibt bei `value` mit
  `onInput`.
- Ein Kind als Funktion in `<Match>` oder `<Show>`, `{shown => <AddressForm …/>}`, kann neu entstehen, obwohl `when`
  gesetzt bleibt. Getippter Text darin ist dann weg, siehe Regel 10 in [queries](queries.md).
- `keyed={false}` bindet den Zustand einer Zeile an den Platz. Nach dem Umsortieren ist die falsche Zeile aufgeklappt.

## Doppelt

- Eine Prop mit JSX, die du in `when` und im Inhalt liest, entsteht zweimal. Nimm den Callback:
  `<Show when={props.icon}>{icon => <b>{icon()}</b>}</Show>`.

## Adresse

- TanStack Router macht aus `?page=2` selbst die Zahl 2. Ein Schema fuer Text liest in `validateSearch` immer Seite 1.
  Nimm `z.int().min(2).optional().catch(undefined)`, mit `.min(1).catch(1)` steht Seite 1 in der Adresse.

## Server

- Eine Seite, die TanStack Router fuer einen Bot zeichnet, beendet Solid zweimal und schneidet damit die Seite einer
  anderen Anfrage ab. Mit `@solidjs/web` 2.0.5 braucht es dagegen einen Patch. Pruef das vor jedem Einsatz mit Server.

## Bestand mit Solid 1

- `<Index>`, `<Suspense>`, `<ErrorBoundary>`, `onMount`, `mergeProps`, `splitProps` und `classList` gibt es in Solid 2
  nicht mehr. Der Linter nennt den neuen Namen.
- In Solid 1 schreibt `setStore(…, reconcile(…))` in das Objekt hinein, das vorher im Store lag, auch in eine Konstante
  des Moduls. `Object.freeze` auf dem inneren Objekt schuetzt davor. Solid 2 laesst das Objekt unberuehrt.
