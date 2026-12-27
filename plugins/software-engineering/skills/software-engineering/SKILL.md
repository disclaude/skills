---
name: software-engineering
version: 1
description: Wie Software gebaut, geprueft, betrieben und ausgeliefert wird, in jeder Sprache — Gegenstueck zu `spec` (was gebaut wird). Regeln zu Use Cases, Grundregeln (Unveraenderlichkeit, fehlende Werte), Schichten im Backend, Datenbank, Transaktionen, Schnittstelle und Fehler, externe Dienste, Jobs, Logging, Konfiguration, Auslieferung, Bibliotheken, Tests, Sicherheit, Benennung, Oberflaeche. Vor jeder Code-Arbeit laden, zusammen mit dem Skill der Sprache. Triggers auf Code schreiben, Code aendern, Umbau, Refactoring, neues Feature, Endpunkt, Vorgang, Architektur, Berechtigung, Repository, Interface, Migration, Fremdschluessel, Transaktion, Versionskonflikt, Fehlermeldung, Statuscode, API-Client, Retry, Job, Log, neue Abhaengigkeit, Test schreiben, Mock, Geheimnis, Personendaten, Docker Hub, Release-Bucket, Release, latest, Rollback, Komponente, View, Formular, Ladezustand, Design-Token, Barrierefreiheit, Storybook, final, readonly, null, Optional, "wo gehoert das hin", "wer darf wen kennen".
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
| **Use Cases** | [`references/use-cases.md`](references/use-cases.md) | neuem oder geaendertem Verhalten, Backend und Oberflaeche |
| **Technische Grundregeln** | [`references/ground-rules.md`](references/ground-rules.md) | jeder Code-Aenderung |
| **Schichten im Backend** | [`references/backend-layers.md`](references/backend-layers.md) | Endpunkt, Job, Nachricht, Fachregel, Datenzugriff |
| **Datenbank** | [`references/database.md`](references/database.md) | Tabelle, Migration, Index, Abfrage |
| **Transaktionen und Parallelitaet** | [`references/transactions.md`](references/transactions.md) | jedem aendernden Vorgang, Upload, Mail |
| **Schnittstelle und Fehler** | [`references/interface.md`](references/interface.md) | Endpunkt, Vertrag, Client, Fehlermeldung, Fachlogik in der Oberflaeche |
| **Externe Dienste** | [`references/external-services.md`](references/external-services.md) | Auswahl und jedem Aufruf eines fremden Dienstes, Zwischenspeicher, Kosten |
| **Jobs, Logging, Konfiguration** | [`references/operations.md`](references/operations.md) | Job, Nachricht, Logzeile, Einstellung, Start |
| **Auslieferung** | [`references/delivery.md`](references/delivery.md) | Release, Version, Image, Installation, Rueckweg, Uebergabe an Kunden |
| **Bibliotheken** | [`references/libraries.md`](references/libraries.md) | neuer Abhaengigkeit, Update |
| **Tests** | [`references/tests.md`](references/tests.md) | jedem neuen oder geaenderten Test |
| **Tests der Oberflaeche** | [`references/tests-ui.md`](references/tests-ui.md) | Browsertest, Bausteintest, Test durch einen Container, Test einer nativen App |
| **Sicherheit und Datenschutz** | [`references/security.md`](references/security.md) | Route, Eingabe, Geheimnis, Personendaten |
| **Benennung und Ordnung** | [`references/naming.md`](references/naming.md) | neuem Namen, neuer Datei, Kommentar, Parameterliste |
| **Oberflaeche: Ebenen und Anzeige-Typen** | [`references/ui-components.md`](references/ui-components.md) | Seite, Container, View, Anzeige-Typ |
| **Oberflaeche: einen Baustein bauen** | [`references/ui-building.md`](references/ui-building.md) | neuer oder geaenderter Komponente, Props, CSS |
| **Oberflaeche: Zustand und Laden** | [`references/ui-data.md`](references/ui-data.md) | Abfrage, Filter, Laden, leer, Fehler, Blaettern, spaete Antwort, Zeitlimit |
| **Oberflaeche: Formulare und Aktionen** | [`references/ui-forms.md`](references/ui-forms.md) | Formular, Speichern, Anlegen, Rueckfrage, Versionskonflikt, Verlassen |
| **Oberflaeche: Aussehen und Katalog** | [`references/ui-look.md`](references/ui-look.md) | Farbe, Abstand, Tastatur, Fokus, Link, Kontrast, Story, Beispieldaten |

Der Trigger fuer wer, wann und Version liegt als SQL in [`templates/header.sql`](templates/header.sql), die Suche
nach Geheimnissen in der CI in [`templates/secret-scan.yml`](templates/secret-scan.yml).

Lies nur die Dateien, die zur Aufgabe passen. Ein Sub-Agent, der Code schreibt, liest sie selbst.

## Zusammenspiel mit spec

Eine Anforderung mit ihren Szenarien beschreibt den Use Case. Jedes Szenario ist ein Ausgang. Daraus leitest
du ab:

| Aus der Spec | Im Code | Beispiel |
|---|---|---|
| Anforderung | ein Vorgang | „Kunden koennen Bestellungen stornieren“ → `cancelOrder` |
| Bedingung in der Anforderung | eine Fachregel oder die Berechtigung im Zugang | „vor dem Versand“ → `isCancellable` |
| Szenario | ein Ausgang mit einem Test und, bei Oberflaeche, einer Story | „schon versandt“ → `AlreadyShipped` |

## Abgrenzung

| Thema | Skill |
|---|---|
| Phasen eines Changes, Ablage der Spec | `spec` |
| Kennungen, Verweise vom Test auf die Anforderung | `traceability` |
| Pruefen vor dem Merge | `review-code`, `review-ui` |
| Start eines neuen Projekts | `project-setup` |
| Was in einer Sprache oder einem Framework anders geht | `golang`, `java`, `typescript`, `react`, `solid`, `swift`, `astro` |

Fehlt einer dieser Skills im Repo, gilt `software-engineering` trotzdem.

## Anwenden

- Bei Widerspruch gilt: Regel des Repos (`CLAUDE.md`, Decision) vor Sprach-Skill vor `software-engineering`.
- Ein Sprach-Skill geht nur vor, wo er die Abweichung ausdruecklich nennt. Sonst gilt die Regel hier.
- Zieh Bestand nur dort nach, wo der Pull Request ihn ohnehin anfasst.
- Fehlt im Repo die genannte Pruefung im Build, prueft das Review die Regel.

Alle Beispiele stammen aus dem erfundenen Projekt `acme/shop` und zeigen nur die Form.
