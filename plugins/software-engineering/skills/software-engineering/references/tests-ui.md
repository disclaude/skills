# Tests der Oberflaeche

Gilt fuer Browser, Bausteine, Container und native Apps, zusammen mit [tests](tests.md). Welche Ebene was prueft, steht
in Regel 8 in [tests](tests.md).

**1. Pruef im Browser je Hauptweg einmal, dazu nur, was allein ein Browser sieht.** Eine feste Zahl an Browsertests gibt
es nicht.
Beispiel: Das Sortieren nach sechs Spalten prueft die Schnittstelle. Der Browser klickt eine Spalte an.
In einer nativen App steht die laufende App an der Stelle des Browsers.
Beispiel: Ein Test startet die App, meldet sich an und storniert eine Bestellung.
Diese Tests sind teuer. Wann sie aus dem Lauf auf dem Branch duerfen, sagt Regel 6 in [tests](tests.md).
Pruefung: Review. Zu jedem Browsertest steht fest, welcher Hauptweg er ist oder was nur der Browser sieht.

**2. Schreib einen Bausteintest nur, wo ein Baustein selbst etwas entscheidet oder sich merkt.** Er prueft einen
einzelnen Baustein, im Web in einem nachgebauten Browser ohne Layout. Der Baustein bekommt seine Daten direkt und meldet
ueber `onAction`, ohne Backend und ohne Mock. Das Werkzeug nennt der Skill des Frameworks. Dazu kommen das Vorlesen
(Regel 21 in [ui-look](ui-look.md)) und der gesperrte Knopf (Regel 9 in [ui-building](ui-building.md)).
Beispiel: Der Nutzer bearbeitet eine Bestellung, da kommt ein neuer Stand vom Server. Der Test gibt dem Formular den
neuen Stand und sieht die Eingabe noch stehen. Gemeldete Aktionen sammelt er in einer Liste.
In einer nativen App ohne nachgebaute Oberflaeche liegt die Entscheidung in einem reinen Wert, und der Test prueft den.
Beispiel: Der Entwurf der Lieferadresse ist ein Wert. Der Test tippt, gibt ihm einen neuen Stand und liest den Text ab.

| Nicht als Bausteintest | Sondern |
|---|---|
| Text aus Daten, etwa „vor 5 Minuten“ | reine Funktion in `model.ts` |
| Aussehen und feste Woerter, etwa „Storniert“ | Bild im Katalog |
| ganzer Weg, etwa anmelden und stornieren | Browsertest |

Ob die Seite richtig mit dem Backend verbunden ist, sieht ein Bausteintest nicht. Das zeigt nur ein Browsertest auf
diesem Weg.
Pruefung: Review. Zu jedem Bausteintest steht fest, was der Baustein entscheidet oder sich merkt.

## Ersatz fuer das eigene Backend

**3. Ersetz das eigene Backend ohne Rueckfrage nur in den drei Tests der Regeln 4 bis 6 und nur so:**

- Der Ersatz ist von Hand geschrieben und steht nur an der Netzgrenze. Alles davor ist echt.
- Er antwortet nur mit den Beispielen aus dem Vertrag, gegen die auch das Backend prueft, siehe Regel 1 in
  [interface](interface.md). Gibt es keine Vertragsdatei, weil beide Seiten TypeScript sind, laeuft jede Antwort durch
  das Schema, durch das auch das Backend seine Antworten schickt.
- Der Test prueft danach den Stand, nicht die Aufrufe. Wann ihre Zahl zaehlt, steht in Regel 15 in [tests](tests.md).

Beispiel: Der Ersatz antwortet auf das Stornieren mit dem Beispiel zu 409 aus `openapi.json`, nicht mit einem Text, den
der Test sich ausdenkt.
Pruefung: Review. Eine Antwort, die weder im Vertrag steht noch durch dieses Schema laeuft, und eine Zusicherung auf
Reihenfolge oder Argumente der Aufrufe sind Befunde.

**4. Pruef im Web einen Container gegen einen HTTP-Server von Hand nur in acht Faellen.** Fuenf davon liefert ein
echtes Backend nicht auf Zuruf. Anderer Datensatz, Verlassen und abgelaufene Sitzung pruefen allein das Verhalten der
Oberflaeche. Abfragen, Abruf und Schemas sind echt.

| Fall | Beispiel |
|---|---|
| spaete Antwort | Der Server haelt Version 8 zurueck, bis die Seite Version 9 zeigt. Version 9 bleibt stehen. |
| 503 | Auf den Konflikt folgt ein 503, beide Meldungen stehen da. |
| verlorene Antwort | Das Speichern kommt an, die Antwort nicht. Der zweite Versuch meldet keinen Konflikt. |
| kein Netz | Die Seite sagt sofort, dass sie nicht laden kann. |
| anderer Datensatz | Du tippst bei 4711 und oeffnest 4712. Dort steht dein Text nicht. |
| Verlassen | Du gehst mit getipptem Text zurueck. Die Seite fragt nach. |
| Sitzung abgelaufen | Du tippst und speicherst, der Server antwortet mit 401. Nach der Anmeldung ist dein Text gespeichert. |
| neue Version | Eine Antwort nennt 1.10.0, die naechste 1.9.0. Der Hinweis kommt und geht. |

Jeder andere Test durch den Container laeuft gegen das echte Backend.
Pruefung: Review. Zu jedem Test mit diesem Server steht fest, welcher der acht Faelle er ist.

**5. Pruef in einer nativen App das Modell, das dort den Query-Cache ersetzt, mit einem Ersatz an der Netzgrenze.**
Zugriff auf die Schnittstelle und Modell sind echt. Den Hauptweg prueft trotzdem ein Test durch die App, siehe Regel 1.
Beispiel: Der Ersatz haelt die Antwort fuer Seite 1 zurueck, bis Seite 2 da ist, und gibt sie dann frei. Das Modell
zeigt weiter Seite 2.
Pruefung: Review. Zu jedem Hauptweg gibt es daneben einen Test durch die App.

**6. Den Test durch die native App darfst du gegen einen Stub-Server laufen lassen.** Die App ist die echte, samt
Netzzugriff.
Beispiel: Der Test startet die App auf dem Mac, meldet sich am Stub-Server an und storniert Bestellung 4711.
Pruefung: Review. Der Stub-Server haelt Regel 3 ein.
