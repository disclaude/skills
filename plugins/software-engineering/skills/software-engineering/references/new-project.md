# Neues Projekt

Gilt fuer ein neues Projekt und einen Neuschrieb, vor dem ersten Code. Die Regeln stehen in der Reihenfolge des
Projektstarts.

## Klaeren

**1. Halt zuerst fest, wer das Ergebnis nutzt, welches Problem es loest und was die erste Fassung weglaesst.**
Qualitaetsziele stehen als messbarer Wert. Offene Fragen, von denen der Weg abhaengt, klaerst du vor der Technik.
Beispiel: `acme/shop` verkauft an Privatkunden. Gutscheine kommen spaeter. Die Suche antwortet in unter 300 ms.
Pruefung: Review. Nutzer, Problem, erste Fassung, Weggelassenes und Qualitaetsziele stehen im Repo.

**2. Stimm die Technik mit dem User ab und halt sie als Decision fest.** Lies vorher den Skill der Sprache. Besprich
auch die kleinen Bausteine: Datenbankzugriff, Migrationen, Router, Konfiguration, Validierung, Logging, Testhilfen,
Linter, Formatter und Ausloeser der CI.
Beispiel: Die Decision nennt je Baustein die Wahl und begruendet jede Abweichung vom Skill der Sprache.
Pruefung: Review. Vor dem ersten Code gibt es die Decision und das Ja des Users.

**3. Nenn in dieser Decision ein Vorbildprojekt und uebernimm dessen Bausteine.** Gibt es keines, steht das dort.
Beispiel: `acme/shop` nimmt `acme/billing` zum Vorbild und uebernimmt Migrationen und Pruefbefehl.
Pruefung: Review. Jede Abweichung vom Vorbild hat einen Grund.

## Grundgeruest

**4. Leg nur Teile an, die die erste Fassung braucht.** Repos heissen in kebab-case, mehrere `{projekt}-{teil}`.
Beispiel: `shop-backend` und `shop-frontend`, noch kein `shop-mobile`.
Pruefung: Review. Ein leerer Teil auf Vorrat ist ein Befund.

**5. Stell das Grundgeruest vor dem ersten Feature fertig.** Dazu gehoeren:

- ein Pruefbefehl fuer alles, was vor dem Merge gruen sein muss, siehe Regel 12 in [tests](tests.md)
- eine festgelegte Entwicklungsumgebung, etwa ein Devcontainer, in der er laeuft
- eine CI nach Regel 6, mit der Suche nach Geheimnissen aus Regel 3 in [security](security.md)
- `CLAUDE.md` mit den Regeln des Repos und dem Vorbild
- ein fester Ort fuer Decisions und Specs, dort auch die Tabelle der Begriffe aus Regel 1 in [naming](naming.md)
- die Regeln fuer das Review

Beispiel: In `acme/shop` heisst der Pruefbefehl `./dev check`.
Pruefung: Der Pruefbefehl ist auf einem frischen Klon und in der CI gruen, bevor das erste Feature beginnt.

**6. Lass die CI den Pruefbefehl aufrufen, statt seine Schritte nachzubauen.**
Beispiel: Der Workflow ruft `./dev check`. Kommt ein Linter dazu, aendert sich nur `./dev`.
Ausnahme: Die Suche nach Geheimnissen ist ein eigener Schritt der CI. Sie braucht Docker und die ganze Git-Geschichte.
Pruefung: Review. Ein Linter oder Test, den nur die CI aufruft, ist ein Befund.

**7. Leg die Schichten fest und pruef sie ab der ersten Zeile mit dem Linter.** Die Schichten stehen in
[backend-layers](backend-layers.md) und [ui-components](ui-components.md). Wann ein eigener Architekturtest dazukommt,
sagt Regel 5 in [tests](tests.md).
Beispiel: Ein Eingang importiert zur Probe ein Repository, `./dev check` wird rot.
Pruefung: Einmal gegen jede Grenze verstossen und den Lauf rot sehen.

**8. Richte Tokens und Katalog vor dem ersten Bildschirm ein.** Was hineingehoert, steht in [ui-look](ui-look.md).
Grundbausteine entstehen mit dem ersten Baustein, siehe Regel 9 in [ui-building](ui-building.md).
Beispiel: Die Seite „Bestellungen“ entsteht im Katalog, bevor sie echte Daten laedt.
Pruefung: Review. Der erste Pull Request mit einer Seite enthaelt ihre Bilder im Katalog.

## Erstes Feature

**9. Fuehr das erste Feature durch alle Schichten und bring es auf das echte Ziel.** Beschreib es nach Regel 1 in
[use-cases](use-cases.md) und pruef es nach Regel 1 in [tests](tests.md). Danach laeuft es dort, wo es die Nutzer
spaeter aufrufen, und der Weg zurueck aus Regel 5 in [delivery](delivery.md) ist dort einmal ausprobiert.
Beispiel: „Bestellung aufgeben“ geht von der Seite bis in die Datenbank. Danach steht das Muster fuer alles Weitere.
Auf dem Server folgt auf `0.1.0` die Version `0.2.0`. Dann pinnt er wieder `0.1.0`, und die Testbestellung ist noch da.
Pruefung: Review. Keine Schicht fehlt oder ist nur angedeutet. Die Anleitung zum Betrieb nennt Datum und Ergebnis des
Rueckwegs.

## Vor den ersten echten Daten

**10. Richte Backup, Meldungen und Loeschfristen ein, bevor die ersten echten Daten ankommen.** Dazu gehoeren:

- zwei Zahlen in einer Decision: wie viele Daten hoechstens verloren gehen und wie lange die Wiederherstellung dauert
- ein Backup, dessen Wiederherstellung einmal geprobt ist und beide Zahlen einhaelt. Wie es gebaut wird, steht im Skill
  `docker`.
- die Pruefung von aussen und die Meldung per Mail aus den Regeln 11 und 14 in [operations](operations.md)
- die Loeschfristen aus Regel 5 in [security](security.md)

Beispiel: `acme/shop` verliert hoechstens fuenf Minuten und laeuft nach spaetestens zwei Stunden wieder.
Bringt die Plattform das Backup mit, gelten die Zahlen und die Probe trotzdem. Cloudflare D1 stellt jede Minute der
letzten 30 Tage wieder her, im kostenlosen Plan der letzten sieben, und ueberschreibt dabei die laufende Datenbank. Was
laenger bleiben soll, exportierst du nach R2. R2 schuetzt vor Ausfall, nicht vor versehentlichem Loeschen.
Pruefung: Ein Protokoll der Probe nennt Datum, Dauer und Datenverlust. Die Meldung ist nach Regel 14 in
[operations](operations.md) einmal ausgeloest.
