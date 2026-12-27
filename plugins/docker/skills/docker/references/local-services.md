# Lokale Dienste

PostgreSQL, Objektspeicher und Mailserver laufen beim Entwickeln und im Test wirklich. Einen Ersatz im Code gibt es
dafuer nicht.

## Welches Werkzeug

| Aufgabe | Nimm | Nicht mehr |
|---|---|---|
| Datenbank | `postgres`, dieselbe Version wie auf dem Server | andere Hauptversion, SQLite als Ersatz |
| Objektspeicher (S3) | `versity/versitygw`, Apache 2.0 | MinIO: Repo seit April 2026 archiviert, keine neuen Images |
| Mail abfangen | `axllent/mailpit`, MIT | MailHog: letzter Commit 2022 |

- VersityGW legt Objekte als Dateien ab, ein Ordner ist ein Bucket. Alte Versionen eines Objekts gibt es nur mit
  `--versioning-dir`.
- Mailpit nutzt dieselben Ports wie MailHog, 1025 fuer SMTP und 8025 fuer die Oberflaeche.
- Bleib beim Bestand mit MinIO nicht auf dem letzten Image stehen. Es bekommt keine Sicherheitsupdates.

Stand der Tabelle: Dezember 2026. Pruef vor einem neuen Projekt, ob das Repo des Werkzeugs archiviert ist.

## Compose-Datei

`compose.yaml` im Repo `acme/shop`:

```yaml
name: shop

services:
  database:
    image: postgres:18.7-trixie
    environment:
      POSTGRES_USER: shop
      POSTGRES_DB: shop
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD:?fehlt, siehe README}
    volumes:
      - database-data:/var/lib/postgresql
    ports:
      - "127.0.0.1:${DATABASE_PORT:-5433}:5432"
    healthcheck:
      test: ["CMD", "pg_isready", "-h", "127.0.0.1", "-U", "shop", "-d", "shop"]
      interval: 2s
      timeout: 3s
      retries: 30
    mem_limit: 1g

  s3:
    image: versity/versitygw:v1.12.0
    entrypoint: ["sh", "-c"]
    command:
      - mkdir -p /data/shop-uploads && exec versitygw --health /health posix /data
    environment:
      ROOT_ACCESS_KEY: shop
      ROOT_SECRET_KEY: ${S3_SECRET_KEY:?fehlt, siehe README}
      VGW_REGION: eu-central-1
    volumes:
      - s3-data:/data
    ports:
      - "127.0.0.1:${S3_PORT:-7070}:7070"
    healthcheck:
      test: ["CMD", "wget", "-q", "-O", "/dev/null", "http://127.0.0.1:7070/health"]
      interval: 2s
      timeout: 3s
      retries: 30
    mem_limit: 256m

  mail:
    image: axllent/mailpit:v1.35.1
    ports:
      - "127.0.0.1:${SMTP_PORT:-1025}:1025"
      - "127.0.0.1:${MAIL_UI_PORT:-8025}:8025"
    mem_limit: 128m

volumes:
  database-data:
  s3-data:
```

Mailpit bringt seinen Healthcheck im Image mit. Start alles mit `docker compose up -d --wait`.

## Passwoerter erzeugen

Auch lokale Passwoerter stehen nicht im Repo. Der Startbefehl des Repos erzeugt sie einmal in `.env`, und `.env` steht
in `.gitignore`:

```sh
[ -f .env ] || {
  umask 077
  printf 'POSTGRES_PASSWORD=%s\nS3_SECRET_KEY=%s\n' "$(openssl rand -hex 16)" "$(openssl rand -hex 16)" > .env
}
```

## Zugriff

| Von | Datenbank | S3 | SMTP |
|---|---|---|---|
| Rechner | `127.0.0.1:5433` | `http://127.0.0.1:7070` | `127.0.0.1:1025` |
| Container im selben Projekt | `database:5432` | `http://s3:7070` | `mail:1025` |

Stell den S3-Client auf Pfade um (`forcePathStyle`), sonst sucht er den Host `shop-uploads.s3`.

## Fallen

- **Datenordner ab PostgreSQL 18:** Haeng das Volume an `/var/lib/postgresql`. Die Daten liegen darin unter
  `18/docker`. Bis Version 17 war es `/var/lib/postgresql/data`. Mit einem Volume am alten Pfad bricht das Image
  beim Start ab.
- **Healthcheck beim ersten Start:** Waehrend das Image die Datenbank anlegt, laeuft schon ein Server, aber nur am
  Socket. Ohne `-h 127.0.0.1` meldet `pg_isready` zu frueh Erfolg.
- **Neues Passwort:** `POSTGRES_PASSWORD` wirkt nur auf ein leeres Volume. Danach hilft nur `ALTER ROLE`.
- **Mehrere Arbeitskopien:** Gib jeder einen eigenen Projektnamen (`COMPOSE_PROJECT_NAME`) und eigene Ports. Sonst
  teilen sie sich Container und Daten.
- **Backups von Produktionsdaten** gehoeren nicht auf den Rechner. Leg Beispieldaten an.
