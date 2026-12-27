# Sicherheit und Datenschutz

Wo die Berechtigung geprueft wird, steht in [backend-layers](backend-layers.md), was nicht ins Log darf, in
[operations](operations.md).

**1. Verbiete jeden Zugriff, bis er erlaubt wird.**
Beispiel: Eine Route ohne Angabe, wer sie nutzen darf, antwortet mit 403. Oeffentliche Routen sagen es
ausdruecklich.
Pruefung: Ein Test geht alle Routen durch und wird bei einer ohne Angabe rot.

**2. Gib jeder Eingabe eine Obergrenze fuer Groesse, Laenge und Anzahl.**
Beispiel: Anfrage hoechstens 1 MB, Kommentar 2.000 Zeichen, 100 Positionen je Bestellung.
Pruefung: Ein Test je Grenze mit einem Wert darueber.

**3. Schreib Geheimnisse nie im Klartext ins Repo, auch nicht fuer Tests.**
Beispiel: Der Test erzeugt seinen Schluessel beim Start selbst.
Pruefung: Betterleaks sucht in der CI in allen Dateien und der ganzen Git-Geschichte, fuer alle Sprachen gleich. Das
Image ist per Digest festgelegt und laeuft ohne Netz, Vorlage: [`secret-scan.yml`](../templates/secret-scan.yml). In
`.betterleaksignore` stehen nur Werte, die kein Geheimnis sind, je mit Grund.

**4. Hash Passwoerter und Tokens, verschluessel andere Geheimnisse.** Einen Token zeigst du nur beim Anlegen.
Beispiel: Vom API-Token steht der Hash in der Datenbank. Den Zugang zum Paketdienst muss die Anwendung lesen
koennen, er ist verschluesselt.
Pruefung: Ein Test legt einen Token an und findet den Klartext weder in der Datenbank noch in spaeteren
Antworten.

**5. Leg fuer Personendaten Zweck, Loeschfrist und Loeschweg fest, auch fuer Historie, Logs und Backups.**
Beispiel: Lieferadresse, zum Versand, zwei Jahre, ein Job loescht sie samt Historie auf dem Weg aus Regel 7 in
[database](database.md). Backups verfallen nach 30 Tagen.
Pruefung: Review der Decision zur Tabelle. Ein Test stellt die Uhr vor und findet nichts mehr.

**6. Begrenz Fehlversuche bei allem Erratbaren und Abfragen mit Kosten gegen Massenaufrufe.** Erratbar sind
Passwoerter und kurze Codes. Ein langes zufaelliges Token braucht keine Begrenzung der Fehlversuche.
Beispiel: Nach fuenf falschen Passwoertern wartet die Anmeldung, ein unbekanntes API-Token ergibt nur 401. Die
Uebersetzung eines Textes ist je Nutzer und Stunde begrenzt.
Pruefung: Ein Test ruft einmal zu oft auf und wird abgelehnt.

**7. Schuetz jede Funktion, die der Browser auf dem Server aufruft, fuer sich.** Sie hat eine eigene Adresse. Der Schutz
der Seite, die sie nutzt, gilt fuer sie nicht. Sperrt ein vorgeschalteter Dienst nach Pfaden, steht in der Adresse, ob
die Funktion privat ist, und der Server lehnt private Aufrufe ohne Nachweis dieses Dienstes selbst ab.
Beispiel: `/private/orders` ist nur nach der Anmeldung erreichbar. Die Seite holt ihre Daten von
`/functions/list-orders`, und dort fragt niemand nach. Heisst sie `/functions/private_list-orders`, laesst sich
`/functions/private*` mitsperren.
Pruefung: Ein Test ruft jede private Funktion ohne Anmeldung auf und bekommt 403. Der Bau scheitert an einer Funktion,
die nicht sagt, ob sie privat ist.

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
