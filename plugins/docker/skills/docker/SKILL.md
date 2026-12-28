---
name: docker
version: 1
description: 'Docker Compose fuer lokale Dienste und Server: Versionen, Healthcheck, Volumes, Netze, Geheimnisse, PostgreSQL mit Backup und Wiederherstellung, Traefik hinter Cloudflare Tunnel, Deployment, Rueckweg. Vor jeder Arbeit an Compose-Datei, Backup oder Server laden. Triggers auf docker compose, compose.yaml, Volume, "down -v", prune, lokale Datenbank, MinIO, MailHog, Restore, WAL-G, pg_dump, Reverse Proxy, Rollback.'
---

# docker

Dienste mit Docker Compose betreiben, auf dem Rechner und auf dem Server. Ergaenzt `software-engineering`, falls
vorhanden: Dort steht, wie Images entstehen, Versionen heissen und Migrationen laufen.

## Regeln fuer jede Compose-Datei

**1. Schreib jede Version aus, nie `latest` und nie nur die Hauptversion.** In einem Dockerfile kommt der Digest dazu.
Beispiel: `postgres:18.7-trixie`, nicht `postgres:18`.
Pruefung: `docker compose config --images` zeigt nur volle Versionen.

**2. Gib jedem Dienst einen Healthcheck und lass Abhaengige darauf warten.**
Beispiel: `api` startet mit `condition: service_healthy` erst nach der Datenbank.
Der Healthcheck der eigenen Anwendung fragt nur, ob sie antwortet, nicht nach der Datenbank. Sonst gilt sie bei deren
Ausfall auch als kaputt.
Pruefung: `docker compose up -d --wait` endet ohne Fehler.

**3. Leg Daten in benannte Volumes, auf dem Server als `external`.** So ueberleben sie auch `down -v`.
Beispiel: `shop-database-1`, einmal angelegt mit `docker volume create`.
Pruefung: Container loeschen und neu anlegen, die Daten sind noch da.

**4. Loesch kein Volume ohne Ja des Users.** Das gilt fuer `down -v`, `volume rm` und jedes `prune` mit Volumes. Nenn
vorher das Volume und was darin liegt.
Beispiel: „`shop_database-data` enthaelt deine lokalen Bestellungen. Loeschen?“
Pruefung: Kein Skript enthaelt einen dieser Befehle. Ausgenommen sind Volumes, die dasselbe Skript angelegt hat.

**5. Trenn die Netze nach Zweck.** Jeder Dienst haengt nur in den Netzen, die er braucht.
Beispiel: Traefik und `api` teilen `web`, `api` und Datenbank teilen `data` mit `internal: true`.
Pruefung: Aus dem Container von Traefik laesst sich `database` nicht aufloesen.

**6. Veroeffentliche den Port der Datenbank nie nach aussen.** Lokal bindest du ihn an `127.0.0.1`, auf dem Server gar
nicht. Docker umgeht mit `ports` die Firewall `ufw`.
Beispiel: `"127.0.0.1:5433:5432"`, nicht `"5433:5432"`.
Pruefung: `docker compose config` zeigt zu jedem Port `host_ip: 127.0.0.1`.

**7. Lass Dienste auf dem Server mit `restart: unless-stopped` laufen, lokal ohne `restart`.** Einmalige Aufgaben
bekommen nie einen Neustart.
Beispiel: Nach dem Neustart des Servers laeuft der Shop wieder, auf dem Laptop nicht.
Pruefung: Den Server einmal neu starten.

**8. Gib jedem Dienst eine Speichergrenze.** Sonst nimmt einer allen anderen den Speicher.
Beispiel: `mem_limit: 4g` fuer die Datenbank, `shared_buffers` etwa ein Viertel davon.
Pruefung: `docker stats` zeigt zu jedem Container eine Grenze unter der des Rechners.

**9. Begrenz die Logs.** Ohne Angabe wachsen sie, bis die Platte voll ist.
Beispiel: `json-file` mit `max-size: 10m` und `max-file: "5"`.
Pruefung: `docker inspect` zeigt die Grenze.

**10. Schreib kein Geheimnis in die Compose-Datei.** Nimm `secrets` mit Datei, sonst `${NAME:?}`. Das `:?` bricht ab,
wenn der Wert fehlt.
Beispiel: `POSTGRES_PASSWORD_FILE: /run/secrets/database_password`.
Pruefung: `docker compose config --no-interpolate` zeigt keinen Wert.

**11. Halt eine Compose-Datei ohne Sonderwissen startbar.** Fehlt etwas, sagt die Fehlermeldung, was.
Beispiel: `${S3_SECRET_KEY:?fehlt, siehe README}`.
Pruefung: Ein frischer Klon startet nur mit den Schritten aus der README.

## Details

| Detail | Lesen bei |
|---|---|
| [`references/local-services.md`](references/local-services.md) | lokaler Datenbank, S3, Mail; Ersatz fuer MinIO oder MailHog; Datenordner ab PostgreSQL 18 |
| [`references/postgres-backup.md`](references/postgres-backup.md) | Backup, Aufbewahrung, Wiederherstellung, Probe, Image mit WAL-G |
| [`references/server.md`](references/server.md) | Reverse Proxy, Tunnel, Geheimnissen auf dem Server, Deployment, Rueckweg |

## Abgrenzung

| Thema | Skill, falls vorhanden |
|---|---|
| Devcontainer, Dockerfile, kleine und sichere Images | `hardening` |
| Bauen und Veroeffentlichen in der CI | `ci` |
| Release, Version, Migration | `software-engineering` |

- Regeln des Repos gehen vor. Startet das Repo seine Dienste ueber einen eigenen Befehl, nimm den.
- Zieh Bestand nur dort nach, wo du ihn ohnehin aenderst. Eine offene Datenbank meldest du sofort.
- Versionen in den Beispielen sind der Stand von Dezember 2026. Nimm bei einem neuen Dienst die aktuelle.

Alle Beispiele stammen aus dem erfundenen Projekt `acme/shop`.
