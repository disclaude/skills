# Sicherheit und Datenschutz

Wo die Berechtigung geprueft wird, steht in [backend-layers](backend-layers.md), was nicht ins Log darf, in
[operations](operations.md).

**1. Verbiete jeden Zugriff, bis er erlaubt wird.**
Beispiel: Eine Route ohne Angabe, wer sie nutzen darf, antwortet mit 403. Oeffentliche Routen sagen es
ausdruecklich.
Pruefung: Ein Test geht alle Routen durch und wird bei einer ohne Angabe rot.

**2. Gib jeder Eingabe eine Obergrenze fuer Groesse, Laenge und Anzahl.**
Beispiel: Anfrage hoechstens 1 MB, beim Hochladen eines Fotos 10 MB, Kommentar 2.000 Zeichen, 100 Positionen je
Bestellung.
Pruefung: Ein Test je Grenze mit einem Wert darueber.

**3. Schreib Geheimnisse nie im Klartext ins Repo, auch nicht fuer Tests.**
Beispiel: Der Test erzeugt seinen Schluessel beim Start selbst.
Pruefung: Betterleaks sucht in der CI in allen Dateien und der ganzen Git-Geschichte, fuer alle Sprachen gleich. Das
Image ist per Digest festgelegt und laeuft ohne Netz, Vorlage: [`secret-scan.yml`](../templates/secret-scan.yml). In
`.betterleaksignore` stehen nur Werte, die kein Geheimnis sind, je mit Grund.

**4. Hash Passwoerter und Tokens, verschluessel andere Geheimnisse.** Einen Token zeigst du nur beim Anlegen.
Passwoerter hashst du mit Argon2id, mindestens mit 19 MiB Speicher, zwei Durchlaeufen und einer Spur. Fuer ein langes
Zufallstoken ab 128 Bit genuegt SHA-256, denn es laesst sich nicht erraten.
Beispiel: Vom API-Token steht der Hash in der Datenbank. Den Zugang zum Paketdienst muss die Anwendung lesen
koennen, er ist verschluesselt.
Pruefung: Ein Test legt einen Token an und findet den Klartext weder in der Datenbank noch in spaeteren
Antworten.

**5. Leg fuer Personendaten Zweck, Loeschfrist und Loeschweg fest, auch fuer Historie, Logs und Backups, und mach sie je
Person ausgebbar.**
Beispiel: Lieferadresse, zum Versand, zwei Jahre, ein Job loescht sie samt Historie auf dem Weg aus Regel 7 in
[database](database.md). Backups verfallen nach 30 Tagen.
Fragt jemand nach seinen Daten, bekommt er alle, das verlangt Artikel 15 der DSGVO.
Beispiel: Die Ausgabe fuer Kunde A enthaelt Konto, Lieferadressen, Bestellungen und Reklamationen, samt Historie.
Pruefung: Review der Decision zur Tabelle. Ein Test stellt die Uhr vor und findet nichts mehr. Je Tabelle mit
Personendaten legt ein Test eine Zeile an und findet sie in der Ausgabe.

**6. Begrenz Fehlversuche bei allem Erratbaren und Abfragen mit Kosten gegen Massenaufrufe.** Erratbar sind
Passwoerter und kurze Codes. Ein langes zufaelliges Token braucht keine Begrenzung der Fehlversuche.
Beispiel: Nach fuenf falschen Passwoertern wartet die Anmeldung, ein unbekanntes API-Token ergibt nur 401. Die
Uebersetzung eines Textes ist je Nutzer und Stunde begrenzt.
Pruefung: Ein Test ruft einmal zu oft auf und wird abgelehnt.

**7. Schuetz jede Funktion, die der Browser auf dem Server aufruft, fuer sich.** Sie hat eine eigene Adresse. Der Schutz
der Seite, die sie nutzt, gilt fuer sie nicht. Sperrt ein vorgeschalteter Dienst nach Pfaden, steht in der Adresse, ob
die Funktion privat ist, und der Server lehnt private Aufrufe selbst ab, wenn der Nachweis dieses Dienstes fehlt oder
nicht echt ist. Er vergleicht den dekodierten Pfad, und privat ist alles, was nicht ausdruecklich oeffentlich ist.
Beispiel: `/private/orders` ist nur nach der Anmeldung erreichbar. Die Seite holt ihre Daten von
`/functions/list-orders`, und dort fragt niemand nach. Heisst sie `/functions/private_list-orders`, laesst sich
`/functions/private*` mitsperren. Den Kopf mit dem Nachweis kann jeder erfinden, erst die gepruefte Signatur macht ihn
echt.
Pruefung: Ein Test ruft jede private Funktion ohne Nachweis, mit gefaelschtem Nachweis und ohne Nachweis unter
`/functions/%70rivate_…` auf und bekommt jedes Mal 403. Der Bau scheitert an einer Funktion, die nicht sagt, ob sie
privat ist.

**8. Gib jeder Web-Seite eine Content Security Policy.**
Beispiel: Sie erlaubt nur eigene Skripte und Stile. Eine Karte von einem fremden Dienst bekommt einen eigenen Eintrag.
Pruefung: Der Bau prueft sie an jeder Seite und scheitert, wenn eine fehlt.

**9. Verrat beim Anlegen mit einer vergebenen Kennung nichts ueber den vorhandenen Datensatz.** Pruef zuerst die
Form der Kennung, sie muss eine UUIDv7 sein. Was als derselbe Versuch gilt, steht in Regel 10 in
[transactions](transactions.md). Sonst ist die Antwort dieselbe, ob der Datensatz einem anderen gehoert oder nur einen
anderen Inhalt hat.
Beispiel: Kunde B schickt eine Bestellung mit der Kennung einer Bestellung von Kunde A. Er bekommt 409 mit „Die
Bestellung liess sich nicht anlegen. Sieh nach, ob sie schon in deiner Liste steht.“
Pruefung: Ein Test legt mit der Kennung eines anderen Kunden an, einer mit der eigenen und anderem Inhalt. Beide
Antworten sind gleich, und der vorhandene Datensatz ist unveraendert. Einer schickt eine kaputte Kennung und bekommt
400.

**10. Pruef alles von aussen an der Grenze und wandle es dort in feste Typen.** Aussen ist jede Anfrage, jede Nachricht,
jede Datei und jede Antwort eines fremden Dienstes. Die Typen beschreibt Regel 6 in [ground-rules](ground-rules.md).
Beispiel: Der Eingang macht aus `"3"` eine Menge groesser null oder antwortet mit 400. Die Fachregel sieht nie den Text.
Wie nachsichtig ein Client die eigene Schnittstelle liest, steht in den Regeln 2 bis 4 in [interface](interface.md).
Pruefung: Der Integrationstest schickt je Eingang einen ungueltigen Wert. Der Ersatz eines fremden Dienstes antwortet
einmal ungueltig.

**11. Halt die Sitzung in einem Cookie mit `HttpOnly`, `Secure` und `SameSite=Lax` und beende sie auf dem Server.** Nie
im `localStorage`, dort liest sie jedes Skript der Seite. Das Cookie traegt nur ein langes Zufallstoken, in der
Datenbank steht sein Hash nach Regel 4.
Beispiel: `Set-Cookie: __Host-session=…; Path=/; HttpOnly; Secure; SameSite=Lax; Max-Age=2592000`. Wegen `__Host-` nimmt
der Browser es nur ohne `Domain` an. So kann keine Subdomain es setzen.

| Wann | Was der Server tut |
|---|---|
| Anmeldung | vergibt eine neue Kennung, auch wenn der Browser schon eine mitbringt |
| Nicht genutzt | beendet sie nach 30 Tagen bei Kunden, nach 12 Stunden bei Mitarbeitern, je Projekt aenderbar |
| Abmelden | loescht die Sitzung, erst danach das Cookie |
| Neues Passwort | beendet alle Sitzungen der Person, nur dieses Geraet bekommt eine neue |

Die letzte Nutzung schreibt er hoechstens alle fuenf Minuten fort, sonst schreibt jedes Lesen eine Zeile. Dabei schickt
er das Cookie mit neuem `Max-Age` mit, sonst loescht der Browser es trotz taeglicher Nutzung.
Eine native App haelt das Token im Schluesselbund des Systems statt im Cookie. Die Tabelle gilt auch dort.
Pruefung: Vier Tests rufen mit der alten Kennung auf und bekommen 401: nach der Anmeldung, nach dem Abmelden, nach einem
neuen Passwort auf einem zweiten Geraet und mit einer Uhr hinter der Frist. Ein fuenfter nutzt die Sitzung eines Kunden
am Tag 29, bekommt ein neues `Max-Age` und ist am Tag 31 noch angemeldet.

**12. Lehn jede aendernde Anfrage ab, die ein Browser von einer anderen Seite schickt.** Sonst reist das Cookie
mit. `SameSite=Lax` allein genuegt nicht, denn eine Subdomain zaehlt dort als dieselbe Seite. Eine Stelle prueft vor
allen Routen:

| Die Anfrage nennt | Erlaubt, wenn |
|---|---|
| `Sec-Fetch-Site` | der Wert `same-origin` oder `none` ist |
| nur `Origin` | der Host der eigene ist |
| keins von beiden | immer, denn das ist kein aktueller Browser |

Die letzte Zeile laesst Aufrufe mit API-Token und die Meldungen aus Regel 12 in
[external-services](external-services.md) durch. Sie bringen kein Cookie mit und weisen sich selbst aus.
Beispiel: Eine fremde Seite schickt `POST /orders/4711/cancel` ab, waehrend Kunde A angemeldet ist. Er bekommt 403, und
die Bestellung bleibt.
Eine zweite eigene Seite steht einzeln mit ihrer Adresse in der Konfiguration. `GET` aendert nie etwas. Ein WebSocket
beginnt mit `GET` und braucht dieselbe Pruefung. Ein Proxy davor reicht `Host` unveraendert weiter.
Pruefung: Ein Test storniert mit fremdem `Origin`, einer mit `Sec-Fetch-Site: same-site`. Beide bekommen 403, und die
Bestellung ist unveraendert. Einer ohne beide Angaben kommt durch.

**13. Pruef den Typ einer hochgeladenen Datei am Inhalt, gib ihr einen eigenen Namen und liefer sie als Download oder
von einer eigenen Domain aus.** Gilt nur, wo Nutzer Dateien hochladen. Endung und `Content-Type` nennt der Absender, sie
beweisen nichts. Erlaubt ist nur, was auf einer Liste steht.
Beispiel: Zur Reklamation gehoert ein Foto, erlaubt sind PNG und JPEG. `foto.png` enthaelt HTML und ergibt 400. Ein
echtes PNG liegt unter seiner Kennung, der Name des Kunden steht nur als Text in der Datenbank.
Die Antwort traegt `Content-Disposition: attachment` und `X-Content-Type-Options: nosniff`. Sonst laeuft ein Skript aus
der Datei als Teil der eigenen Seite. Wer eine Datei laden darf, entscheidet der Zugang wie bei jedem Datensatz. Die
Obergrenze steht in Regel 2.
Pruefung: Ein Test laedt HTML als `foto.png` hoch und bekommt 400. Einer laedt `../../x.png` hoch und findet die Datei
unter ihrer Kennung, einer liest beide Koepfe der Antwort.

**14. Sperr interne Ziele, wenn der Server eine Adresse aufruft, die ein Nutzer eingegeben hat.** Gilt nur dort. Erlaubt
sind `http` und `https`. Geprueft wird die IP-Adresse, mit der er sich verbindet, vor jeder Verbindung. So zaehlen auch
die Namensaufloesung und jede Weiterleitung.
Beispiel: Ein Haendler traegt als Adresse seines Produktbilds `https://bild.example/1.png` ein. Sie leitet auf
`http://169.254.169.254/` weiter, wo ein Cloud-Server seine Zugangsdaten bereithaelt. Der Server bricht ab.
Intern sind der eigene Rechner, private und link-lokale Netze, auch als IPv6 und als IPv4 in IPv6. Den Namen vorher
aufzuloesen genuegt nicht, denn beim Verbinden kann er auf etwas anderes zeigen. Der Nutzer bekommt immer denselben
Text, die Ursache steht im Log. Sonst verraet die Antwort, was es im internen Netz gibt.
Pruefung: Tests mit `127.0.0.1`, einem Namen, der dorthin zeigt, und einer Weiterleitung dorthin. Keiner erreicht das
Ziel.
