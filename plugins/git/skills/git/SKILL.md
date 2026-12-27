---
name: git
version: 1
description: 'Wie mit Git gearbeitet wird: Commit-Message, Umfang eines Commits, Identitaet, Branch, Worktree, Push, Merge, Aufraeumen, Schutz vor Datenverlust, git-crypt. Vor dem ersten Commit, Branch oder Worktree laden und vor jedem Befehl, der Arbeit verwerfen kann. Triggers auf Commit, committen, amend, Branch, Worktree, Push, "push rejected", Squash, Rebase, reset, stash, force push, --no-verify, dirty tree, Secret committet.'
---

# git

Regeln fuer die Arbeit mit Git, unabhaengig von Sprache und Forge.

## Wer darf was

Wer committen, pushen und mergen darf, sagt die `CLAUDE.md` des Repos oder des Users. Fehlt die Angabe:

| Aktion | Ohne Angabe |
|---|---|
| Lesen: `status`, `diff`, `log`, `fetch` | jederzeit |
| Branch, Worktree, Commit, Push | nur auf Auftrag |
| Merge | nie ohne ausdrueckliches Wort |

„Mach fertig“ ist kein Auftrag zum Commit, ein gruener Build keine Freigabe zum Merge. Ohne Auftrag nennst du die
geaenderten Dateien, das Ergebnis der Tests und einen Vorschlag fuer die Message.

Das Projekt kann abweichen: Namen der Branches, Default-Branch, Squash oder nicht, `Co-Authored-By`, direkte Commits
auf den Default-Branch. Seine Regel geht vor.

## Commit

**1. Schreib das Subject auf Englisch, im Imperativ, mit hoechstens 72 Zeichen und ohne Praefix.** Das Verb sagt die
Art der Aenderung.
Beispiel: `Reject orders without a delivery address`, nicht `fix: order validation`.

**2. Schreib einen Body nur fuer das Warum, hoechstens 3 Zeilen.** Trailer zaehlen nicht mit. Beispiele und
Grenzfaelle: [`commit-messages`](references/commit-messages.md).

**3. Mach einen Commit je fertigem Paket, mit gruenem Build und gruenen Tests.** Nicht je Datei und nicht als `wip`.
Beispiel: Migration, Vorgang und Test zum Stornieren sind ein Commit, die Umbenennung nebenbei ein zweiter.

**4. Nimm nur Dateien auf, die zur Aenderung gehoeren, jede mit Namen.** Nie `git add -A`, `git add .` oder
`git commit -a`.
Beispiel: `git add src/orders/cancel.ts src/orders/cancel.test.ts`.
Pruefung: `git diff --cached --stat` vor dem Commit zeigt genau diese Dateien.

**5. Committe mit der Identitaet, die Git im Repo liefert.** Aender `git config` nicht und setz keine Adresse von Hand,
auch nicht mit `--author`, `-c user.email` oder `GIT_AUTHOR_EMAIL`. Fehlt sie oder wirkt sie falsch, frag. Eine
Ausnahme erlaubt nur der User fuer dieses Repo, sie steht dann in dessen `CLAUDE.md`.
Pruefung: `git config user.email` vor dem ersten Commit.

## Branch und Worktree

**6. Sieh nach dem Stand, bevor du etwas aenderst.**
Beispiel: `git status --short --branch`, dazu `git worktree list`.

**7. Arbeite in einem eigenen Worktree mit eigenem Branch, vom frischen Stand des Servers aus.** Der Hauptcheckout
bleibt, wie er ist. Ablauf: [`worktree`](references/worktree.md).
Beispiel: Branch `feature/cancel-order` oder `fix/empty-cart`, Ordner `shop-cancel-order` neben `shop`.

**8. Halt je Aufgabe einen Branch und einen Pull Request offen.** Was noch dazugehoert, wird ein weiterer Commit darin.

**9. Push, wenn die Aufgabe fertig ist oder die Arbeit auf einem anderen Rechner weitergeht.** Sieh danach nach der CI
und behebe Rot sofort.
Beispiel: `git push -u origin feature/cancel-order`.

**10. Hol vor dem Vergleichen, Mergen oder Cherry-Pick den Stand des Servers.**
Beispiel: Nach `git fetch origin` meldet `git rev-list --count main..origin/main` eine 3. Dann ist `main` hier um 3
Commits veraltet, und du nimmst `origin/main`.

**11. Schreib nur die Geschichte des eigenen Branches um.** Rebase und Amend sind tabu auf dem Default-Branch und auf
jedem Branch, auf dem andere arbeiten.

## Merge und Aufraeumen

**12. Merge erst, wenn das Feature fertig, der Build des Branches gruen und der Merge erlaubt ist.** Ohne andere Angabe
per Squash, also ein Commit je Feature.

**13. Raeum nach dem Merge ab: Worktree, lokaler Branch, Branch auf dem Server.** Das gilt auch, wenn ein anderer
gemergt hat. Darfst du pushen, brauchst du keine Rueckfrage, sonst nenn die Befehle.

**14. Loesch nur, was nachweislich gemergt ist.** Der Pull Request ist als gemergt gefuehrt, und sein letzter Commit ist
der letzte des Branches. Liegt danach noch ein Commit, bleibt der Branch stehen, und du meldest es. Nie loeschst du
Default- und langlebige Branches oder Branches fremder Repos und Forks.
`git branch -d` ist kein Nachweis: Ist der Branch gepusht, loescht es ihn auch ungemergt und warnt nur.

## Schutz vor Datenverlust

**15. Frag, bevor du Arbeit verwirfst, und nenn dabei, was verloren geht.** Das gilt fuer:

| Befehl | Verloren geht |
|---|---|
| `git reset --hard` | alles Uncommittete an versionierten Dateien |
| `git restore <datei>`, `git checkout -- <datei>` | Aenderungen, die nicht im Index stehen |
| `git clean -fd` | neue Dateien, mit `-x` auch ignorierte |
| `git stash drop`, `git stash clear` | der abgelegte Stand |
| `git worktree remove --force` | alles Uncommittete im Worktree |
| `git push --force` | Commits anderer auf dem Server |

Beispiel: „`git clean -fd` loescht `notes.md` und `scripts/import.ts`, beide nie committet. Soll ich?“ Die Liste
liefert `git clean -nd`.

**16. Findest du fremde oder uncommittete Aenderungen, frag.** Leg sie nicht in den Stash, verwirf sie nicht und nimm
sie nicht in deinen Commit auf. Dasselbe gilt fuer einen zweiten Checkout des Repos.
Beispiel: „In `shop` ist `cart.ts` geaendert, nicht von mir. Gehoert das dazu?“

**17. Schlaegt ein Hook fehl oder lehnt der Server den Push ab, halt an und melde es.** Nie `--no-verify`, nie still
`--force`. Ein Umweg am Hook vorbei ist dasselbe.

**18. Ist ein Force-Push auf den eigenen Branch erlaubt, nimm die abgesicherte Form.** Sie scheitert, wenn dort Commits
liegen, die du nicht eingearbeitet hast.
Beispiel: `git push --force-with-lease --force-if-includes origin feature/cancel-order`.

## Geheimnisse

**19. Verschluesselte Dateien laufen ueber git-crypt, wenn das Repo es nutzt.** Lies vorher
[`git-crypt`](references/git-crypt.md): Ohne eingerichteten Filter committet Git den Klartext ohne Warnung.

**20. Tausch jedes Geheimnis, das einmal im Klartext committet war.** Ein neuer Commit entfernt es nicht aus der
Geschichte. Dass keins ins Repo gehoert, steht in Regel 3 von `security` im Skill `software-engineering`, falls
vorhanden.

Alle Beispiele stammen aus dem erfundenen Projekt `acme/shop`.
