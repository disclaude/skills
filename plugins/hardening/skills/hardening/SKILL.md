---
name: hardening
version: 1
description: 'Abgeschottete Devcontainer und kleine, sichere Images: Mounts, Benutzer, Zugangsdaten, Caches, mehrstufige Dockerfiles, Laufzeit ohne Shell, Digest, Healthcheck, Vorlagen fuer Go, Java und Node. Vor jeder Arbeit an Dockerfile, .devcontainer/ oder ./dev laden. Triggers auf Dockerfile, Image haerten, hardening, Multi-Stage, distroless, nonroot, .dockerignore, devcontainer.json, Docker-Socket, Testcontainers, "permission denied im Volume".'
---

# hardening

Zwei Images je Repo, nie dasselbe: Der **Devcontainer** hat alle Werkzeuge und schuetzt den Rechner des Entwicklers. Das
**Laufzeit-Image** hat fast nichts und schuetzt den Server.

| Detail | Lesen bei |
|---|---|
| [`references/devcontainer.md`](references/devcontainer.md) | neuem Devcontainer, Docker darin, Diensten, Ports, Quellen im Volume, Debugger, Fehlersuche |
| [`references/images.md`](references/images.md) | neuem oder geaendertem Dockerfile, Wahl des Laufzeit-Images, Healthcheck |
| [`go`](templates/go/devcontainer.json), [`java-maven`](templates/java-maven/devcontainer.json), [`node`](templates/node/devcontainer.json) | neuem Devcontainer: Vorlage kopieren, samt Dateien daneben |
| [`dev`](templates/dev), [`seed-volume.sh`](templates/seed-volume.sh) | dem einen Befehl des Repos, Quellen im Volume |

Auslieferung regelt der Skill `software-engineering`, die CI der Skill `ci`, Compose auf dem Server der Skill `docker`,
falls vorhanden. Bei Widerspruch gilt die Regel des Repos.

## Devcontainer

**1. Fuehr Build, Test und Lint nur im Devcontainer aus, ueber den einen Befehl des Repos.** Pakete fuehren beim
Installieren fremden Code aus. Auf dem Host haette er alle Rechte des Benutzers.
Beispiel: `./dev check` startet auf dem Host den Container und ruft sich darin selbst auf. Der Name ist frei.
Pruefung: Der Befehl ist auf einem Rechner gruen, der nur Docker und die CLI `devcontainer` hat.

**2. Leg gepinnte Werkzeuge ins Image, statt sie beim Start zu installieren.** Features haelt `devcontainer-lock.json`
fest, sie gehoert ins Repo.
Beispiel: Der Linter steht mit Version und Pruefsumme im Dockerfile, nicht als `apt-get install` in
`postCreateCommand`.
Pruefung: Review. Kein Startbefehl installiert ein Werkzeug.

**3. Arbeite im Container als normaler Benutzer ohne `sudo`.** Ausnahme: Ein fertiges Image braucht es einmal fuer die
Rechte eines Volumes.
Beispiel: `USER dev` im Dockerfile und `"remoteUser": "dev"`. Unter Linux bekommt `dev` die UID des Host-Benutzers.
Pruefung: `id -u` ist im Container nicht 0. Eine dort angelegte Datei gehoert auf dem Host dir.

**4. Gib dem Container keine Zugangsdaten.** Verboten sind `~/.ssh`, `~/.gitconfig`, `~/.aws`, `~/.kube`, `~/.netrc`
und `~/.docker` als Mount, Tokens in `containerEnv` und der SSH-Agent. Gepusht wird vom Host.
Beispiel: Eine `.env` im gemounteten Checkout ist im Container lesbar. Darin stehen nur Wegwerfwerte.
Pruefung: `env` und `ls -a ~` zeigen im Container nichts davon, `git push` ueber SSH scheitert an der Anmeldung.

**5. Reich weder den Docker-Socket noch `privileged` hinein.** Wer den Socket hat, ist root auf dem Host.
Beispiel: Die Testdatenbank laeuft ueber Compose neben dem Container, nicht ueber Testcontainers darin. Eine Ausnahme
steht mit Grund neben dem Eintrag.
Pruefung: Suche nach `docker.sock`, `docker-outside-of-docker`, `docker-in-docker`, `privileged` und `capAdd`.

**6. Veroeffentliche nur Ports, die der Host braucht, und nur auf `127.0.0.1`.** Ohne Adresse lauscht Docker auf allen
Schnittstellen.
Beispiel: Tests erreichen die Datenbank als `db:5432` im Netz von Compose. Der Browser braucht
`-p 127.0.0.1:8080:8080`.
Pruefung: `docker ps` zeigt fuer diese Container weder `0.0.0.0` noch `[::]`.

**7. Leg Caches in benannte Volumes, und nur, was sich jederzeit loeschen laesst.**
Beispiel: `devcontainer-<checkout>-m2` fuer Maven. `node_modules` bekommt je Checkout ein eigenes Volume.
Pruefung: Alle Volumes des Repos loeschen, der Pruefbefehl wird wieder gruen.

**8. Waehl den Lebenszyklus-Befehl nach seinem Ort und lass ihn laut scheitern.** `initializeCommand` laeuft auf dem
Host, auch mehrmals. `postCreateCommand` laeuft einmal im neuen Container.
Beispiel: `npm ci` in `postCreateCommand`, ohne `|| true`.
Pruefung: Review. Kein Befehl verschluckt seinen Fehler.

**9. Gib dem Befehl des Repos ein `down`, das nur die Container dieses Checkouts entfernt.** Die CLI hat keines.
Volumes bleiben.
Beispiel: `./dev down` sucht ueber das Label `devcontainer.local_folder`, nicht ueber den Namen.
Pruefung: Zwei Checkouts starten, in einem `down` aufrufen. Der andere laeuft weiter.

## Laufzeit-Image

**10. Kopier nur das fertige Ergebnis in die letzte Stufe.** Es entsteht in einer Stufe davor oder vor `docker build`,
im selben Image wie im Devcontainer.
Beispiel: `COPY --from=build /out/shop /usr/local/bin/shop`. Compiler, Quellen und Paketmanager bleiben zurueck.
Pruefung: `docker history` zeigt ueber dem Basis-Image nur das Ergebnis.

**11. Nimm das kleinste Laufzeit-Image ohne Shell und Paketmanager, im Normalfall distroless.** Braucht der Dienst ein
fremdes Programm, nennt ein Kommentar es.
Beispiel: `static-debian13` fuer Go. Ein Dienst, der `git` aufruft, nimmt `debian:trixie-slim`.
Pruefung: `docker run --rm --entrypoint sh <image>` scheitert.

**12. Setz am Ende eine feste UID ueber 0, als Zahl.** Bei `runAsNonRoot` lehnt Kubernetes einen Namen ab.
Beispiel: `USER 65532:65532`. Der Dienst lauscht auf 8080 statt 80.
Pruefung: `docker image inspect -f '{{.Config.User}}' <image>` zeigt die Zahl.

**13. Pinne in Dockerfile und Devcontainer jedes fremde Image auf Tag und Digest und lass einen Bot beide erhoehen.**
Den Digest nennt `docker buildx imagetools inspect <image>:<tag>`, nie das Gedaechtnis.
Beispiel: `static-debian13:nonroot@sha256:…`. Dieses Tag traegt keine Version, nur der Digest legt es fest.
Pruefung: Eine Suche nach `FROM` und `image` ohne `@sha256:` findet nur eigene Stufen.

**14. Halt Geheimnisse aus Schichten und Build-Kontext.** Es gilt Regel 6 in `delivery.md` von `software-engineering`.
Beispiel: `.dockerignore` nennt `.git`, `**/.env*` und `**/node_modules`, sonst nimmt `COPY . .` sie mit.
Pruefung: Die Suche nach Geheimnissen im Image, siehe dort.

**15. Schreib `ENTRYPOINT`, `CMD` und `HEALTHCHECK` als Liste.** Die Textform braucht eine Shell.
Beispiel: `HEALTHCHECK CMD ["/usr/local/bin/shop", "healthcheck"]`, denn `curl` fehlt.
Pruefung: Der Container startet und meldet `healthy`.
