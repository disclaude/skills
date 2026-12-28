# Auslieferung

Wie fertige Software zu dem kommt, der sie benutzt. Je Programm gibt es genau einen Weg:

| Was | Weg |
|---|---|
| Dienst im Container | Docker Hub, privat; oeffentlich nur mit Decision |
| Direkt installiertes Programm | Release-Bucket (R2) mit eigener Domain, offen oder hinter einer Anmeldung (Cloudflare Access) |
| Programm aus oeffentlichem Repo | GitHub-Release |
| Workers, Lambda, App Stores, Bibliotheken | Weg der Plattform; Regel 1 und 6 gelten auch dort |

**1. Veroeffentliche nur aus der CI, und zwar das getestete Ergebnis, keinen Neubau.**
Beispiel: Ein Job testet und baut das Image `acme/shop`. Erst wenn er gruen ist, laedt ein zweiter genau dieses Image
hoch.
Wie lange das dauern darf, steht in Regel 14 im Skill `ci`.
Ausnahme bei knappen Minuten oder wenn der warme Lauf ueber fuenf Minuten dauert: Der Lauf auf dem Default-Branch darf
die Tests ueberspringen, wenn genau dieser Stand (Git-Tree) schon in einem gruenen Lauf war. Jeder Zweifel heisst
testen: Die Abfrage scheitert, bleibt leer oder dauert zu lange. Gebaut wird einmal, dort.
Beispiel: Der Branch ist auf dem Stand von `main` und wird als ein Commit gemergt. Der Tree ist derselbe, `main` baut
und veroeffentlicht nur.
Preis: Geprueft ist dann der Quellcode, nicht genau dieses Image.
Pruefung: Der Job zum Veroeffentlichen haengt von Build und Test ab und vergleicht die Kennung des Images mit der aus
dem Build.

**2. Gib jeder Veroeffentlichung eine feste Version, `latest` ist nur ein Zeiger darauf.** Eine vorhandene Version wird
nie ueberschrieben, der Zeiger nie auf einen aelteren Commit gesetzt.
Beispiel: `acme/shop:1.8.0` bleibt fuer immer gleich, `latest` zeigt darauf, bis `1.9.0` erscheint.
Die CI schreibt Version und Commit in das Ergebnis hinein. Die Anwendung nennt beide beim Start, siehe Regel 5 in
[operations](operations.md).
Beispiel: Die letzten Zeilen im Dockerfile sind `ARG VERSION`, `ARG COMMIT` und
`ENV APP_VERSION=$VERSION APP_COMMIT=$COMMIT`. Weiter oben machten sie den Cache jedes Mal ungueltig.
Ausnahme: der Neubau einer fremden Version, etwa ein eigenes Image mit PostgreSQL 18.1 und neuen Systempaketen.
Pruefung: Die CI bricht ab, wenn es die Version schon gibt oder der Zeiger auf einen neueren Commit zeigt.

**3. Lass das Ziel selbst holen.**
Beispiel: Der Server zieht das neue Image. Die CI hat keinen Zugang zum Server.
Pruefung: Review. Zugangsdaten eines Zielrechners in der CI sind ein Befund.

**4. Pruef vor dem Installieren die Pruefsumme, auch bei nachgeladenen Fremdprogrammen.**
Beispiel: `shop-cli` laedt beim ersten Start einen PDF-Konverter nach. Stimmt dessen SHA-256 nicht, bricht es ab.
Pruefung: Ein Test veraendert ein Byte der Datei, die Installation scheitert.

**5. Leg den Weg zurueck je Art fest.**

| Art | Weg zurueck |
|---|---|
| Dienst | Am Ziel die vorige Version pinnen, ohne Restore der Datenbank |
| Programm, das sich selbst aktualisiert | Den alten Stand unter einer hoeheren Version veroeffentlichen |

Der Dienst laeuft mit der neueren Datenbank weiter, weil jede Migration das zulaesst, siehe Regel 8 in
[database](database.md). Das gilt fuer eine Version zurueck. Weiter zurueck oder nach einer Migration, die davon
abweicht, gehoert der Restore dazu, und eine Decision haelt das vorher fest.
Beispiel: `acme/shop:1.9.0` ist fehlerhaft. Der Server pinnt `1.8.0`, die Bestellungen seit dem Update bleiben.
Beispiel: `shop-desktop` 2.4.0 ist fehlerhaft. Der Stand von 2.3.0 erscheint als 2.4.1, weil das Programm nur neuere
Versionen annimmt.
Pruefung: Review. Die Anleitung zum Betrieb nennt den Weg. Ein Test startet den Dienst an einer Datenbank, die schon
eine Migration weiter ist.

**6. Halt Geheimnisse aus jedem Image und jedem Programm, auch aus Zwischenschichten, Build-Cache und eingebauter
Konfiguration.** War eines veroeffentlicht, wird es getauscht; loeschen genuegt nicht. Images mit echten Daten sind
privat. Fuer das Repo gilt Regel 3 in [security](security.md).
Beispiel: Der Token fuer das Paketarchiv kommt als Build-Secret, nicht als `ARG` oder `COPY` mit spaeterem `rm`.
Pruefung: Das Werkzeug aus Regel 3 in [security](security.md) sucht in der CI vor dem Hochladen in allen eigenen
Schichten des Images. Der Schritt dafuer ist der zweite in [`secret-scan.yml`](../templates/secret-scan.yml).

**7. Lass Desktop-Programme sich selbst ueber ein signiertes Manifest aktualisieren.** Die Signatur des
Betriebssystems kommt dazu, sobald Fremde das Programm laden.
Beispiel: `shop-desktop` kennt den oeffentlichen Schluessel und lehnt ein Manifest ohne gueltige Signatur ab. Die
Pruefsumme allein genuegt nicht, sie liegt im selben Bucket wie die Datei.
Pruefung: Ein Test legt ein falsch signiertes Manifest vor, das Programm bleibt bei seiner Version.

**8. Behalt die letzten zehn Versionen, dazu immer die aktuelle und jede gepinnte.** Das gilt fuer den Bucket und fuer
Docker Hub.
Beispiel: Bei Kunde A ist `1.2.0` gepinnt. Sie bleibt, obwohl es schon 15 neuere gibt.
Pruefung: Ein Test gibt dem Aufraeumen 15 Versionen und eine gepinnte alte und prueft, was uebrig bleibt.

## Kunden

| Kunde | Weg |
|---|---|
| hat Zugang zur Registry | Eigenes privates Repo und eigener Token je Kunde |
| hat keinen Zugang | Export des Images aus der CI, mit Version und Pruefsumme |

Beispiel: Kunde A zieht `acme/shop-kunde-a:1.8.0` mit seinem Token. Kunde B bekommt `shop-1.8.0.tar` samt SHA-256.
