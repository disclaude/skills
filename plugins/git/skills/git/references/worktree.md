# Worktree: von der Anlage bis zum Aufraeumen

Ablauf zu den Regeln 7 bis 14 in [SKILL](../SKILL.md). `shop` ist der Hauptcheckout, `main` der Default-Branch. Alle
Befehle laufen im Ordner ueber `shop`. `git -C <ordner>` fuehrt sie dort aus, ohne dass du wechselst.

Wie der Default-Branch heisst, sagt der Server:

```bash
git -C shop ls-remote --symref origin HEAD
```

## Anlegen

```bash
git -C shop fetch origin
git -C shop worktree add --no-track -b feature/cancel-order ../shop-cancel-order origin/main
```

- Der Pfad zaehlt ab `shop`, deshalb `../`.
- Der Start bei `origin/main` braucht kein `git pull`. Uncommittetes im Hauptcheckout bleibt unberuehrt.
- Ohne `-b` scheitert der Befehl, wenn es den Branch noch nicht gibt.
- Ohne `--no-track` folgt der neue Branch `origin/main`, und `git pull` holt spaeter `main` herein.
- Ignorierte Dateien fehlen im neuen Worktree, etwa die lokale Konfiguration und installierte Pakete.
- Nutzt das Repo git-crypt, scheitert die Anlage so. Nimm den Weg in [git-crypt](git-crypt.md).

## Arbeiten

```bash
git -C shop-cancel-order add src/orders/cancel.ts src/orders/cancel.test.ts
git -C shop-cancel-order commit -m "Let customers cancel an order before shipping"
git -C shop-cancel-order push -u origin feature/cancel-order
```

Der Stash gehoert allen Worktrees gemeinsam. Ein `git stash pop` kann deshalb Arbeit aus einem anderen holen. Committe
lieber auf den Branch. Muss es ein Stash sein, gib ihm mit `git stash push -m` einen Namen.

## Mergen

Der Normalfall ist der Pull Request mit Squash auf der Forge. Ohne Forge geht es lokal, wenn `shop` sauber ist und auf
`main` steht:

```bash
git -C shop pull --ff-only
git -C shop merge --squash feature/cancel-order
git -C shop commit -m "Let customers cancel an order before shipping"
git -C shop push origin main
```

`merge --squash` legt die Aenderungen nur in den Index. Erst der Commit schreibt sie fest.

## Aufraeumen

Pruef zuerst, dass alles gemergt ist. Beide Befehle nennen den letzten Commit des Branches, lokal und auf dem Server:

```bash
git -C shop rev-parse feature/cancel-order
git -C shop ls-remote origin refs/heads/feature/cancel-order
```

Beide muessen dem letzten Commit des gemergten Pull Requests gleichen, beim lokalen Merge dem Stand, den du gemergt
hast. Gibt der zweite nichts aus, hat die Forge den Branch schon geloescht.

Sieh dann nach, was mit dem Ordner verschwindet:

```bash
git -C shop-cancel-order status --short --ignored
```

`worktree remove` weigert sich bei geaenderten und neuen Dateien, loescht ignorierte aber ohne Warnung. Steht dort etwas
mit `!!`, das sich nicht neu erzeugen laesst, etwa eine lokale Konfiguration, frag vorher.

Stopp, was im Worktree laeuft, etwa Container oder Entwicklungsserver. Dann in dieser Reihenfolge:

```bash
git -C shop worktree remove ../shop-cancel-order
git -C shop branch -D feature/cancel-order
git -C shop push origin --delete feature/cancel-order
```

- Den Branch kannst du erst loeschen, wenn kein Worktree ihn mehr nutzt.
- `-D` ist hier richtig: Nach einem Squash liegt der letzte Commit des Branches nicht in `main`, und `-d` kann sich
  weigern. Den Nachweis liefert die Pruefung oben.
- Weigert sich `worktree remove`, sieh nach, welche Dateien es sind. `--force` nur nach Rueckfrage.
- Hat die Forge den Branch schon geloescht, entfaellt der letzte Befehl. `git -C shop fetch --prune origin` entfernt den
  veralteten Verweis.
