# PostgreSQL sichern und wiederherstellen

## Inhalt

- [Welches Verfahren](#welches-verfahren)
- [Regeln](#regeln)
- [pg_dump](#pg_dump)
- [Image mit WAL-G](#image-mit-wal-g)
- [Datenbank mit Archiv](#datenbank-mit-archiv)
- [Sichern und aufraeumen](#sichern-und-aufraeumen)
- [Wiederherstellen](#wiederherstellen)
- [Fallen](#fallen)

## Welches Verfahren

| | `pg_dump` | WAL-G |
|---|---|---|
| Sichert | eine Datenbank, Stand beim Start des Befehls | den ganzen Server, dazu laufend jede Aenderung (WAL) |
| Zurueck auf | genau diesen Stand | jeden Zeitpunkt im Fenster |
| Verlust im Ernstfall | alles seit dem letzten Lauf | hoechstens `archive_timeout`, hier fuenf Minuten |
| Ziel darf sein | andere Hauptversion, einzelne Tabelle | nur dieselbe Hauptversion und Architektur |
| Nimm es fuer | Umzug, Versionssprung, kleine Daten mit erlaubtem Verlust eines Tages | jede Datenbank im Betrieb |

Beispiel: Der Shop nimmt laufend Bestellungen an, also WAL-G. Das interne Wiki bekommt einen Dump je Nacht.

## Regeln

**1. Leg das Backup ausserhalb des Servers ab, verschluesselt, bevor es ihn verlaesst.** Der Schluessel liegt ein
zweites Mal an einem anderen Ort. Ohne ihn ist jedes Backup wertlos.
Beispiel: Der Schluessel von `shop` steht auch im Passwortmanager des Teams.
Pruefung: Die Probe nach Regel 3 laeuft mit dem Schluessel aus dem zweiten Ort.

**2. Behalt so lange, wie die Loeschfrist fuer Personendaten es erlaubt, und loesch danach wirklich.** Mach das mit
WAL-G. Eine Ablaufregel des Buckets kennt die Kette aus Backup und WAL nicht und kann sie zerreissen.
Beispiel: 30 Tage, mindestens die letzten sieben Backups.
Pruefung: `wal-g backup-list` zeigt nichts Aelteres.

**3. Spiel das Backup regelmaessig in ein leeres Volume zurueck und vergleich die Daten.** Ohne diese Probe gibt es
kein Backup, nur eine Hoffnung. Pflicht ist sie vor dem ersten Betrieb, dann jeden Monat und nach jeder neuen Version
von PostgreSQL oder WAL-G.
Beispiel: Die Probe am Monatsersten stellt den Stand von gestern 12 Uhr her und zaehlt die Bestellungen.
Pruefung: Ein Protokoll nennt Datum, Dauer und Ergebnis der letzten Probe.

**4. Ueberwach das Archiv, nicht nur den Job.** Scheitert `archive_command`, behaelt PostgreSQL alle WAL-Dateien, bis
die Platte voll ist.
Beispiel: Eine Meldung kommt, wenn `last_failed_time` juenger ist als `last_archived_time`.
Pruefung: Einmal die Zugangsdaten verfaelschen und die Meldung sehen.

**5. Stell nie in das laufende Volume wieder her.** Nimm ein neues und schalt danach um. Das alte bleibt, bis der User
dem Loeschen zustimmt.
Beispiel: `shop-database-1` bleibt liegen, der Dienst zeigt auf `shop-database-2`.
Pruefung: `restore` bricht bei einem Volume mit Daten ab.

## pg_dump

Der Dump laeuft im Container der Datenbank, so passt die Version immer:

```sh
set -eu
file="shop-$(date -u +%Y%m%dT%H%M%SZ).dump"
docker compose exec -T database pg_dump -U shop -d shop -Fc --no-owner --no-privileges > "$file.partial"
docker compose exec -T database pg_restore --list < "$file.partial" > /dev/null
mv "$file.partial" "$file"
```

Wiederherstellen in eine neue, leere Datenbank:

```sh
set -eu
docker compose exec -T database createdb -U shop -T template0 shop_restored
docker compose exec -T database pg_restore -U shop -d shop_restored \
  --exit-on-error --single-transaction --no-owner < "$file"
```

- `-T` ist noetig. Ohne es kann ein Terminal den Dump veraendern.
- `.partial` verhindert, dass ein abgebrochener Dump wie ein Backup aussieht.
- `--single-transaction` laesst bei einem Fehler nichts Halbes zurueck.
- Rollen stehen nicht im Dump. Brauchst du sie, sicher sie mit `pg_dumpall --globals-only`.

## Image mit WAL-G

Das offizielle Image, dazu das Programm in fester Version mit Pruefsumme. `Dockerfile`:

```dockerfile
FROM postgres:18.7-trixie@sha256:<digest>
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates \
    && rm -rf /var/lib/apt/lists/*
ADD --chmod=0755 \
    --checksum=sha256:481204eec9ca4418be345eea39da8dc6ff9cbcb16c7c259294b50477dc62f377 \
    https://github.com/wal-g/wal-g/releases/download/v3.0.10/wal-g-pg-24.04-amd64 /usr/local/bin/wal-g
COPY --chmod=0755 restore.sh /usr/local/bin/restore
```

`restore.sh` daneben:

```sh
#!/bin/sh
set -eu
if [ -e "$PGDATA/PG_VERSION" ]; then
  echo "$PGDATA enthaelt schon Daten" >&2
  exit 1
fi
wal-g backup-fetch "$PGDATA" "${RESTORE_BACKUP:-LATEST}"
chmod 700 "$PGDATA"
touch "$PGDATA/recovery.signal"
```

- `<digest>` ist ein Platzhalter. Den Wert nennt `docker buildx imagetools inspect postgres:18.7-trixie`.
- Der Tag nennt beide Versionen: `acme/postgres-wal-g:18.7-3.0.10`.
- Das Programm ist fuer amd64 gebaut. Fuer ARM gibt es `wal-g-pg-24.04-aarch64` mit eigener Pruefsumme.
- Ohne `ca-certificates` scheitert jede Verbindung zum Bucket ueber HTTPS.

## Datenbank mit Archiv

`database.yaml`, eingebunden aus der Compose-Datei in [server](server.md):

```yaml
services:
  database:
    image: acme/postgres-wal-g:18.7-3.0.10
    restart: unless-stopped
    stop_grace_period: 2m
    shm_size: 256m
    mem_limit: 4g
    environment:
      POSTGRES_USER: shop
      POSTGRES_DB: shop
      POSTGRES_PASSWORD_FILE: /run/secrets/database_password
      PGHOST: /var/run/postgresql
      PGUSER: shop
      PGDATABASE: shop
      WALG_S3_PREFIX: s3://shop-backup/database/18
      WALG_LIBSODIUM_KEY_PATH: /run/secrets/backup_key
      WALG_LIBSODIUM_KEY_TRANSFORM: base64
      AWS_SHARED_CREDENTIALS_FILE: /run/secrets/backup_credentials
      AWS_ENDPOINT: https://s3.example.com
      AWS_REGION: eu-central-1
      AWS_S3_FORCE_PATH_STYLE: "true"
    command:
      - postgres
      - -cshared_buffers=1GB
      - -carchive_mode=on
      - -carchive_command=wal-g wal-push %p
      - -carchive_timeout=5min
    secrets:
      - database_password
      - backup_key
      - backup_credentials
    volumes:
      - database-data:/var/lib/postgresql
    networks:
      - data
      - backup
    healthcheck:
      test: ["CMD", "pg_isready", "-h", "127.0.0.1", "-U", "shop", "-d", "shop"]
      start_period: 1m
      interval: 10s
      timeout: 5s
      retries: 5
    logging:
      driver: json-file
      options:
        max-size: 10m
        max-file: "5"

networks:
  data:
    internal: true
  backup:

volumes:
  database-data:
    name: shop-database-1
    external: true

secrets:
  database_password:
    file: ./secrets/database_password
  backup_key:
    file: ./secrets/backup_key
  backup_credentials:
    file: ./secrets/backup_credentials
```

- Das Volume legst du einmal an: `docker volume create shop-database-1`. Als `external` ueberlebt es auch
  `docker compose down -v`.
- `data` hat keinen Weg nach aussen. Ueber `backup` erreicht die Datenbank den Bucket.
- `stop_grace_period` laesst dem Server Zeit, das letzte WAL hochzuladen. Docker wartet sonst nur 10 Sekunden.
- `backup_key` erzeugst du mit `openssl rand -base64 32`. Wechsel ihn nicht, solange du alte Backups brauchst.
- `backup_credentials` hat die Form der AWS-Datei: `[default]`, `aws_access_key_id`, `aws_secret_access_key`. Der
  Schluessel darf nur diesen einen Bucket erreichen.

## Sichern und aufraeumen

`backup.sh`, jede Nacht per Timer, das erste Mal gleich nach dem ersten Start:

```sh
#!/bin/sh
set -eu
walg() { docker compose --project-directory /srv/shop exec -T -u postgres database "$@"; }
walg sh -c 'wal-g backup-push "$PGDATA"'
walg wal-g delete retain 7 --after "$(date -u -d '30 days ago' +%Y-%m-%dT%H:%M:%SZ)" --confirm
report=$(walg wal-g wal-verify integrity timeline)
echo "$report"
[ "$(echo "$report" | grep -c 'check status: OK')" -eq 2 ]
```

`retain 7 --after` behaelt alles aus den 30 Tagen und mindestens sieben Backups. Fallen Laeufe aus, bleibt so immer
etwas uebrig. Ohne `--confirm` zeigt WAL-G nur, was es loeschen wuerde. `wal-verify` sucht Luecken im Archiv. Es endet
auch bei einer Luecke ohne Fehler, darum prueft das Skript den Text.

Den Zustand des Archivs zeigt:

```sql
SELECT last_archived_time, last_failed_time, failed_count FROM pg_stat_archiver;
```

## Wiederherstellen

Probe und Ernstfall nutzen dieselbe Datei `compose.restore.yaml`. So ist der Ernstfall geuebt. Sie ist ein eigenes
Projekt und kennt das Volume der laufenden Datenbank nicht.

```yaml
name: shop-restore

x-backup: &backup
  image: acme/postgres-wal-g:18.7-3.0.10
  environment:
    PGHOST: /var/run/postgresql
    PGUSER: shop
    PGDATABASE: shop
    RESTORE_BACKUP: ${RESTORE_BACKUP:-LATEST}
    WALG_S3_PREFIX: s3://shop-backup/database/18
    WALG_LIBSODIUM_KEY_PATH: /run/secrets/backup_key
    WALG_LIBSODIUM_KEY_TRANSFORM: base64
    AWS_SHARED_CREDENTIALS_FILE: /run/secrets/backup_credentials
    AWS_ENDPOINT: https://s3.example.com
    AWS_REGION: eu-central-1
    AWS_S3_FORCE_PATH_STYLE: "true"
  secrets:
    - backup_key
    - backup_credentials
  volumes:
    - restored:/var/lib/postgresql

services:
  fetch:
    <<: *backup
    user: postgres
    entrypoint: ["restore"]

  database:
    <<: *backup
    depends_on:
      fetch:
        condition: service_completed_successfully
    stop_grace_period: 2m
    command:
      - postgres
      - -chot_standby=off
      - -crestore_command=wal-g wal-fetch %f %p
      - -c${RESTORE_TARGET:-recovery_target_time=}
      - -crecovery_target_action=promote
      - -carchive_mode=${RESTORE_ARCHIVE:-off}
      - -carchive_command=wal-g wal-push %p
    healthcheck:
      test: ["CMD", "pg_isready", "-h", "127.0.0.1"]
      start_period: 2h
      interval: 5s
      timeout: 5s

volumes:
  restored:
    name: ${RESTORE_VOLUME:?Name des neuen Volumes}
    external: true

secrets:
  backup_key:
    file: ./secrets/backup_key
  backup_credentials:
    file: ./secrets/backup_credentials
```

| Angabe | Wirkung |
|---|---|
| keine | alles bis zum letzten archivierten WAL |
| `RESTORE_TARGET="recovery_target_time=2026-12-24 11:55:00+00"` | Stand zu diesem Zeitpunkt, immer mit Abstand zu UTC |
| `RESTORE_TARGET=recovery_target_name=before-20261224T120000Z` | Stand an diesem Punkt, etwa vor einem Deployment |
| `RESTORE_BACKUP=base_…` | anderes Backup als das letzte. Es muss **vor** dem Ziel fertig geworden sein. |

Mit `hot_standby=off` nimmt der Server erst Verbindungen an, wenn alles eingespielt ist. `up --wait` wartet also genau
bis zum Ende.

### Probe

`RESTORE_ARCHIVE` bleibt aus. Die Probe liest den Bucket und schreibt nie hinein.

```sh
set -eu
export RESTORE_VOLUME=shop-database-trial
docker volume create "$RESTORE_VOLUME"
docker compose -f compose.restore.yaml up -d --wait database
```

Vergleich dann die Zeilen je Tabelle und die juengste Bestellung mit der laufenden Datenbank. Nur was nach dem Ziel
geschrieben wurde, darf fehlen. `counts.sql`:

```sql
SELECT format('SELECT %L, count(*) FROM %I.%I;', schemaname || '.' || tablename, schemaname, tablename)
FROM pg_tables
WHERE schemaname NOT IN ('pg_catalog', 'information_schema')
ORDER BY schemaname, tablename
\gexec
```

```sh
docker compose exec -T database psql -XAt < counts.sql > live.txt
docker compose -f compose.restore.yaml exec -T database psql -XAt < counts.sql > trial.txt
diff live.txt trial.txt
docker compose -f compose.restore.yaml down
docker volume rm shop-database-trial
```

### Ernstfall

1. Halt die Sperre des Deployments in einer eigenen Shell (siehe [server](server.md)), sonst startet der Timer die alte
   Datenbank neu.
2. Stopp Anwendung und Datenbank: `docker compose stop api database`. Dabei geht das letzte WAL ins Archiv.
3. `docker volume create shop-database-2`, dann wie bei der Probe starten, mit `RESTORE_VOLUME=shop-database-2`,
   `RESTORE_ARCHIVE=on` und dem Ziel.
4. Pruef die Daten. Ist das Ziel falsch, fang mit `shop-database-3` neu an.
5. `docker compose -f compose.restore.yaml down`, ohne `-v`.
6. Trag in `database.yaml` `name: shop-database-2` ein, bei einem Rueckweg mit Restore dazu die alte Version der
   Anwendung. Committe, gib die Sperre frei und starte das Deployment.
7. Mach sofort ein neues Backup.
8. Frag den User, bevor du `shop-database-1` loeschst.

## Fallen

- **Ziel nicht erreicht:** Liegt der Zeitpunkt hinter dem letzten WAL, bricht PostgreSQL mit `FATAL` ab. Lass die
  Angabe weg, wenn du den letzten Stand willst.
- **Nur ein Ziel:** Zeitpunkt und Punkt zusammen lehnt PostgreSQL ab, auch wenn eines davon leer ist.
- **Rechte der Geheimnisse:** WAL-G laeuft als `postgres` mit der Nummer 999. `backup_key` und `backup_credentials`
  brauchen `chown 999` und `chmod 400`, siehe [server](server.md).
- **Naechste Hauptversion:** Ein Backup von WAL-G passt nur zu Version 18. Fuer den Sprung nimm `pg_dump` oder
  `pg_upgrade` und mach danach sofort ein neues Backup. Der Pfad endet dann auf `/19`. Im alten Pfad loescht das
  Aufraeumen sonst die neuen Backups.
