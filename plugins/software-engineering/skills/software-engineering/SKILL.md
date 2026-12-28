---
name: software-engineering
version: 1
description: 'Gemeinsame Regeln fuer jede Code-Arbeit, in jeder Sprache: Schichten, Datenbank, Transaktionen, Schnittstelle und Fehler, Tests, Sicherheit, Benennung, Oberflaeche, Jobs, Logging, Auslieferung. Vor jeder Code-Aenderung laden, zusammen mit dem Skill der Sprache. Triggers auf Feature, Endpunkt, Bugfix, Refactoring, Migration, Test, Mock, Retry, neue Abhaengigkeit, Release, Login, Upload, Komponente, Formular, Dropdown, Auswahlfeld, Datumsfeld, Telefonnummer, Land, Flagge, IBAN, Tabelle, Storybook, neues Projekt, "wo gehoert das hin".'
---

# software-engineering

Die gemeinsamen Regeln fuer Entwurf, Code, Betrieb und Auslieferung, gueltig in jeder Sprache. Je Blickwinkel eine
Detaildatei.

## Das eine Prinzip

| | `spec` | `software-engineering` |
|---|---|---|
| Frage | **Was** wird gebaut? | **Wie** wird es gebaut? |
| Inhalt | Anforderungen und Szenarien | Regeln fuer Schnitt, Schichten und Zeilen |
| Gilt fuer | neues oder geaendertes Verhalten | jede Code-Aenderung |

Kleine Aenderungen ohne neues Verhalten brauchen keine Spec. Die Regeln hier gelten trotzdem.

## Blickwinkel

| Blickwinkel | Detail | Lesen bei |
|---|---|---|
| **Neues Projekt** | [`references/new-project.md`](references/new-project.md) | Projektstart, Neuschrieb, Grundgeruest, Wahl der Technik, erstem Betrieb, ersten echten Daten |
| **Use Cases** | [`references/use-cases.md`](references/use-cases.md) | neuem oder geaendertem Verhalten, Backend und Oberflaeche |
| **Technische Grundregeln** | [`references/ground-rules.md`](references/ground-rules.md) | jeder Code-Aenderung |
| **Schichten im Backend** | [`references/backend-layers.md`](references/backend-layers.md) | Endpunkt, Job, Nachricht, Fachregel, Datenzugriff |
| **Datenbank** | [`references/database.md`](references/database.md) | Tabelle, Migration, Index, Abfrage |
| **Transaktionen und Parallelitaet** | [`references/transactions.md`](references/transactions.md) | jedem aendernden Vorgang, Upload, Mail |
| **Schnittstelle und Fehler** | [`references/interface.md`](references/interface.md) | Endpunkt, Vertrag, Client, Fehlermeldung, Fachlogik in der Oberflaeche |
| **Externe Dienste** | [`references/external-services.md`](references/external-services.md) | Auswahl und jedem Aufruf eines fremden Dienstes, Zwischenspeicher, Kosten |
| **Jobs, Logging, Konfiguration, Meldungen** | [`references/operations.md`](references/operations.md) | Job, Nachricht, Logzeile, Einstellung, Start, `/healthz`, Meldung an Menschen |
| **Auslieferung** | [`references/delivery.md`](references/delivery.md) | Release, Version, Image, Installation, Rueckweg, Uebergabe an Kunden |
| **Bibliotheken** | [`references/libraries.md`](references/libraries.md) | neuer Abhaengigkeit, Update, Lock-Datei, Sicherheitsluecke |
| **Tests** | [`references/tests.md`](references/tests.md) | jedem neuen oder geaenderten Test, Bugfix, Umbau, Migration mit Bestand |
| **Tests der Oberflaeche** | [`references/tests-ui.md`](references/tests-ui.md) | Browsertest, Bausteintest, Test durch einen Container, Test einer nativen App |
| **Sicherheit und Datenschutz** | [`references/security.md`](references/security.md) | Route, Eingabe, Anmeldung, Sitzung, Passwort, Geheimnis, Personendaten, Datei oder Adresse vom Nutzer |
| **Benennung und Ordnung** | [`references/naming.md`](references/naming.md) | neuem Fachbegriff, neuem Namen, neuer Datei, Kommentar, Parameterliste |
| **Oberflaeche: Ebenen und Anzeige-Typen** | [`references/ui-components.md`](references/ui-components.md) | Seite, Container, View, Anzeige-Typ |
| **Oberflaeche: einen Baustein bauen** | [`references/ui-building.md`](references/ui-building.md) | neuer oder geaenderter Komponente, Props, CSS, Knopf, Eingabefeld |
| **Oberflaeche: Zustand und Laden** | [`references/ui-data.md`](references/ui-data.md) | Abfrage, Filter, Laden, leer, Fehler, Blaettern, spaete Antwort, Zeitlimit, Neuladen, neue Version |
| **Oberflaeche: Formulare und Aktionen** | [`references/ui-forms.md`](references/ui-forms.md) | Formular, Speichern, Anlegen, Rueckfrage, Versionskonflikt, Verlassen, abgelaufene Sitzung |
| **Oberflaeche: Felder und Darstellung nach Fach** | [`references/ui-fields.md`](references/ui-fields.md) | Auswahlfeld, Suche in einer Auswahl, Datum, Telefon, Land, Geld, IBAN, Person, Adresse, Status, Tabelle, Datei |
| **Oberflaeche: Aussehen und Katalog** | [`references/ui-look.md`](references/ui-look.md) | Farbe, Abstand, Tastatur, Fokus, Link, Kontrast, Vorlesen, axe, schmale Breite, Story, Beispieldaten |

Als SQL liegen der Trigger fuer wer, wann und Version in [`templates/header.sql`](templates/header.sql) und der fuer das
Protokoll der Loeschungen in [`templates/deletion.sql`](templates/deletion.sql). Die Suche nach Geheimnissen in der CI
steht in [`templates/secret-scan.yml`](templates/secret-scan.yml).

Lies nur die Dateien, die zur Aufgabe passen. Ein Sub-Agent, der Code schreibt, liest sie selbst.

## Zusammenspiel mit spec

Eine Anforderung mit ihren Szenarien beschreibt den Use Case. Jedes Szenario ist ein Ausgang. Daraus leitest
du ab:

| Aus der Spec | Im Code | Beispiel |
|---|---|---|
| Anforderung | ein Vorgang | „Kunden koennen Bestellungen stornieren“ → `cancelOrder` |
| Bedingung in der Anforderung | eine Fachregel oder die Berechtigung im Zugang | „vor dem Versand“ → `CancellationRules.refusal` |
| Szenario | ein Ausgang mit einem Test, bei Oberflaeche je Zustand eine Story | „schon versandt“ → `AlreadyShipped` |

## Abgrenzung

| Thema | Skill |
|---|---|
| Phasen eines Changes, Ablage der Spec | `spec` |
| Kennungen, Verweise vom Test auf die Anforderung | `traceability` |
| Pruefen vor dem Merge | `review-code`, `review-ui` |
| Commit, Branch, Worktree, Merge, verschluesselte Dateien | `git` |
| Ausloeser, Pfadfilter, Cache und Tempo der CI | `ci` |
| Devcontainer, Dockerfile, Laufzeit-Image | `hardening` |
| Compose, lokale Dienste, Server, Backup | `docker` |
| Was in einer Sprache oder einem Framework anders geht | `golang`, `java`, `typescript`, `react`, `solid`, `swift`, `astro` |

Fehlt einer dieser Skills im Repo, gilt `software-engineering` trotzdem.

## Anwenden

- Bei Widerspruch gilt: Regel des Repos (`CLAUDE.md`, Decision) vor Sprach-Skill vor `software-engineering`.
- Ein Sprach-Skill geht nur vor, wo er die Abweichung ausdruecklich nennt. Sonst gilt die Regel hier.
- Zieh Bestand nur dort nach, wo der Pull Request ihn ohnehin anfasst.
- Fehlt im Repo die genannte Pruefung im Build, prueft das Review die Regel.

Alle Beispiele stammen aus dem erfundenen Projekt `acme/shop` und zeigen nur die Form.
