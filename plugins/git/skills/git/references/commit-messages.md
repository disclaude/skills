# Commit-Messages

Beispiele zu den Regeln 1 und 2 in [SKILL](../SKILL.md).

## Gut

Das Subject genuegt, wenn das Warum daraus folgt:

```
Show the delivery date in the order list
```

Der Body nennt, was im Diff nicht steht:

```
Round shipping costs per order instead of per item

Rounding per item was off by up to one cent each. The payment provider
rejects a total that differs from its own.
```

So entsteht sie ohne Editor, jedes `-m` ist ein Absatz:

```bash
git commit -m "Round shipping costs per order instead of per item" \
  -m "The payment provider rejects a total that differs from its own."
```

## Schlecht

| Message | Problem | Besser |
|---|---|---|
| `fix: bug` | Praefix, sagt nichts | `Keep the cart when the session expires` |
| `Added cancel button` | Vergangenheit | `Add a cancel button to the order page` |
| `wip` | kein fertiges Paket | erst committen, wenn es fertig ist |
| `Update cancel.ts and order.ts` | nennt Dateien statt Wirkung | `Let customers cancel an order before shipping` |
| `Fix review comments` | nur im Pull Request verstaendlich | `Reject a second cancellation of the same order` |

Dieser Body zaehlt den Diff auf und erzaehlt den Verlauf:

```
Let customers cancel an order before shipping

- add cancelOrder to orders.ts
- add a test for shipped orders
- rename status to state
CI is green now, next step is the refund.
```

Besser ohne Body. Der Diff zeigt die Dateien, den Stand der CI zeigt die CI, und die naechsten Schritte stehen im
Ticket. Die Umbenennung wird ein eigener Commit.

## Grenzfaelle

- **Ein Body lohnt sich** bei einem Workaround, bei einer verworfenen naheliegenden Loesung und als Verweis auf die
  Decision mit der Begruendung.
- **Mehr als 3 Zeilen** nur mit Grund. Beispiel: Ein Breaking Change nennt, was der Nutzer anpassen muss.
- **Trailer** wie `Co-Authored-By:` stehen nach einer Leerzeile am Ende. Ob es sie gibt, sagt das Projekt.
- **Lange offener Pull Request:** Den Ueberblick traegt seine Beschreibung, nicht jeder Commit neu.
- **Commit an einem Plan oder einer Notiz:** Das Subject genuegt, den Stand traegt die Datei.
