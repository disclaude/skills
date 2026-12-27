# git-crypt

git-crypt verschluesselt einzelne Dateien beim Commit und entschluesselt sie beim Checkout. Dateinamen, Groesse und
Commit-Messages bleiben lesbar. Geprueft mit Version 0.7.0.

## Regeln

**1. Richte erst den Filter ein, dann `.gitattributes`, dann das Geheimnis.** Fehlt der Filter, nimmt Git die Datei ohne
Warnung im Klartext auf, auch wenn `.gitattributes` sie nennt. Das passiert vor `git-crypt init` und in jedem Klon, der
noch gesperrt ist.
Pruefung: `git config --get filter.git-crypt.clean` gibt etwas aus. Kommt nichts, ist der Klon gesperrt oder
nie eingerichtet.

**2. Pruef jede verschluesselte Datei nach `git add` und vor dem Commit.**
Beispiel: `git-crypt status secrets/payment.txt` meldet `encrypted:` ohne `WARNING`.
Pruefung: `git-crypt status` endet mit 1, sobald eine Datei im Klartext im Index liegt. Das geht auch in der CI ohne
Schluessel.

**3. Tausch ein Geheimnis, das im Klartext committet war.** `git-crypt status` prueft nur den aktuellen Stand und ist
nach der Reparatur gruen, obwohl die Geschichte den Klartext noch enthaelt.

**4. Sperr nie, solange weitere Worktrees offen sind.** `git-crypt lock` entfernt den Filter fuer alle Worktrees des
Repos. Danach nimmt Git auch im Hauptcheckout neue Geheimnisse im Klartext auf.

**5. Lass den User den Schluessel verwalten.** Exportierte Schluessel und private GPG-Schluessel gehoeren nie ins Repo,
in eine Ausgabe oder in den Chat. `init`, `add-gpg-user` und `export-key` fuehrst du nur auf Auftrag aus.

## Einrichten

```bash
git-crypt init
git-crypt add-gpg-user <FINGERPRINT>
```

`<FINGERPRINT>` ist der volle Fingerprint des GPG-Schluessels. `add-gpg-user` legt den Repo-Schluessel dafuer
verschluesselt unter `.git-crypt/` ab und committet das sofort selbst. Mit `-n` bleibt der Commit aus.

Danach `.gitattributes` im Wurzelordner, committet vor der ersten Datei:

```
secrets/** filter=git-crypt diff=git-crypt
*.key filter=git-crypt diff=git-crypt
```

- `secrets/` allein verschluesselt nichts, `secrets/*` laesst Unterordner aus.
- Trifft ein Muster auch `.gitattributes`, nimm sie mit `.gitattributes !filter !diff` danach wieder aus.
- Welcher Filter fuer eine Datei gilt, zeigt `git check-attr filter -- secrets/payment.txt`.

## Neuer Rechner, neue Person

```bash
git clone <REPO-URL> shop
cd shop
git-crypt unlock
```

Der private GPG-Schluessel muss dafuer im Schluesselbund liegen. Ohne GPG geht es mit einem exportierten Schluessel:
`git-crypt unlock <SCHLUESSELDATEI>`.

Eine neue Person nimmt jemand auf, der schon Zugang hat. Lehnt GPG ihren Schluessel als nicht vertrauenswuerdig ab,
vergleicht der User den Fingerprint mit ihr auf einem zweiten Weg. Danach geht
`git-crypt add-gpg-user --trusted <FINGERPRINT>`.

Entziehen laesst sich der Zugang nicht. Geht jemand, werden die Geheimnisse getauscht.

## Worktree

In einem entsperrten Repo bricht `git worktree add` ab, weil git-crypt den Schluessel im neuen Worktree nicht findet.
Leg ihn ohne Dateien an, kopier den Schluessel innerhalb von `.git` und hol dann die Dateien. Im Ordner ueber `shop`:

```bash
git -C shop fetch origin
git -C shop worktree add --no-checkout --no-track -b feature/refund ../shop-refund origin/main
cp -R shop/.git/git-crypt "$(git -C shop-refund rev-parse --absolute-git-dir)/"
git -C shop-refund restore --source=HEAD --staged --worktree .
```

`git worktree remove` loescht die Kopie des Schluessels mit.

## Fehler

| Zeichen | Ursache | Weg |
|---|---|---|
| Datei beginnt mit `GITCRYPT` und Binaerzeichen | Klon ist gesperrt | `git-crypt unlock` |
| `Unable to open key file` | Worktree ohne Schluessel | Abschnitt Worktree |
| `staged/committed version is NOT ENCRYPTED` | vor dem Filter aufgenommen | siehe unten |
| Konflikt in einer verschluesselten Datei | Git kann sie nicht zusammenfuehren | siehe unten |

**Datei im Klartext aufgenommen:** Bring Filter und `.gitattributes` in Ordnung. `git-crypt status -f` nimmt dann alle
betroffenen Dateien verschluesselt in den Index auf, danach committen. War sie schon committet, gilt Regel 3.

**Konflikt:** In der Datei stehen keine Konfliktmarken, sondern nur die eigene Fassung. Die andere zeigt
`git show MERGE_HEAD:secrets/payment.txt | git-crypt smudge`. Fueg beide von Hand zusammen, dann `git add`.
