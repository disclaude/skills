# Server mit Reverse Proxy und Tunnel

Ein Server, ein Repo mit Compose-Dateien, kein offener Port. `cloudflared` baut die Verbindung von innen nach aussen
auf, Traefik verteilt die Anfragen.

```
Browser ──HTTPS──> Cloudflare <──Tunnel── cloudflared
cloudflared ──tunnel──> traefik ──web──> api ──data──> database
```

Auf den Pfeilen der zweiten Zeile stehen die Netze. Jeder Dienst erreicht nur seine Nachbarn.

## Compose-Datei

`/srv/shop/compose.yaml`. Die Datenbank steht in `database.yaml`, siehe [postgres-backup](postgres-backup.md).

```yaml
name: shop

include:
  - database.yaml

x-service: &service
  restart: unless-stopped
  logging:
    driver: json-file
    options:
      max-size: 10m
      max-file: "5"

services:
  cloudflared:
    <<: *service
    image: cloudflare/cloudflared:2026.12.2
    command: tunnel run
    environment:
      TUNNEL_TOKEN_FILE: /run/secrets/tunnel_token
      TUNNEL_METRICS: 127.0.0.1:20241
    secrets:
      - tunnel_token
    networks:
      - tunnel
    healthcheck:
      test: ["CMD", "cloudflared", "tunnel", "--metrics", "127.0.0.1:20241", "ready"]
      start_period: 30s
      interval: 30s
      timeout: 5s
    mem_limit: 256m

  traefik:
    <<: *service
    image: traefik:v3.8.3
    command:
      - --entrypoints.web.address=:80
      - --entrypoints.web.forwardedheaders.trustedips=10.230.0.0/24
      - --providers.file.directory=/etc/traefik/routes
      - --ping=true
      - --accesslog=true
    volumes:
      - ./routes:/etc/traefik/routes:ro
    networks:
      - tunnel
      - web
    healthcheck:
      test: ["CMD", "traefik", "healthcheck", "--ping"]
      interval: 10s
      timeout: 5s
    mem_limit: 256m

  api:
    <<: *service
    image: acme/shop-api:1.8.0
    depends_on:
      database:
        condition: service_healthy
    environment:
      DATABASE_HOST: database
      DATABASE_PASSWORD_FILE: /run/secrets/database_password
    secrets:
      - database_password
    networks:
      - web
      - data
    healthcheck:
      test: ["CMD", "/shop-api", "healthcheck"]
      start_period: 30s
      interval: 10s
      timeout: 5s
    mem_limit: 512m

networks:
  tunnel:
    ipam:
      config:
        - subnet: 10.230.0.0/24
  web:

secrets:
  tunnel_token:
    file: ./secrets/tunnel_token
```

`/srv/shop/routes/shop.yaml`:

```yaml
http:
  routers:
    api:
      rule: Host(`shop.example.com`)
      entryPoints:
        - web
      service: api
  services:
    api:
      loadBalancer:
        servers:
          - url: http://api:8080
```

## Regeln

**1. Veroeffentliche auf dem Server keinen Port.** Der Tunnel braucht nur Verbindungen nach aussen, die Firewall darf
alles Eingehende sperren. Ein Eintrag unter `ports` geht an `ufw` vorbei.
Beispiel: Weder Traefik noch die Datenbank haben `ports`.
Pruefung: `docker compose config | grep published` findet nichts.

**2. Trag die Route in eine Datei ein, statt Traefik den Docker-Socket zu geben.** Wer den Socket hat, hat den Server.
`:ro` aendert daran nichts, es schuetzt nur die Datei, nicht die Schnittstelle dahinter.
Beispiel: Ein neuer Dienst bekommt `routes/admin.yaml`. Traefik liest den Ordner ohne Neustart neu ein.
Ausnahme: Kommen und gehen Dienste staendig, etwa je Pull Request, dann Labels mit
`exposedByDefault=false` und einem Filter vor dem Socket.
Pruefung: `docker.sock` steht in keiner Compose-Datei.

**3. Vertrau `X-Forwarded-*` nur aus dem Netz des Tunnels.** Ohne die Angabe verwirft Traefik die Kopfzeilen, und die
Anwendung haelt jede Anfrage fuer HTTP. Mit `insecure` glaubt es jedem.
Beispiel: `trustedips` nennt genau das Subnetz von `tunnel`. Es liegt ausserhalb von `172.16.0.0/12` und
`192.168.0.0/16`, denn daraus vergibt Docker selbst Netze, und ein belegtes laesst sich nicht anlegen.
Pruefung: Eine Anfrage ueber die echte Adresse kommt in der Anwendung mit `X-Forwarded-Proto: https` an.

**4. Schuetz interne Oberflaechen schon vor dem Tunnel mit einer Anmeldung,** etwa mit Cloudflare Access.
Beispiel: `admin.shop.example.com` verlangt die Anmeldung, bevor eine Anfrage den Server erreicht.
Pruefung: Ein Aufruf ohne Anmeldung landet auf der Anmeldeseite.

**5. Gib dem Zugang zum Server selbst einen eigenen Tunnel.** Ein Tunnel fuer SSH braucht `network_mode: host` und
sieht damit alles auf dem Rechner.
Beispiel: Faellt der Tunnel des Shops beim Deployment aus, kommst du noch auf den Server.
Pruefung: Beide Tunnel haben eigene Tokens.

Den Namen verbindest du bei Cloudflare mit dem Tunnel: `shop.example.com` auf `http://traefik:80`. Die Strecke im
Netz `tunnel` bleibt auf dem Server, sie braucht kein eigenes Zertifikat.

## Geheimnisse

- Im Repo liegen sie nur verschluesselt, etwa mit `git-crypt` oder SOPS. Auf dem Server liegen sie in
  `/srv/shop/secrets/`, Ordner `700`.
- Compose uebernimmt Besitzer und Rechte der Datei. Gib jede dem Nutzer, der sie im Container liest, mit `400`:
  `tunnel_token` der Nummer 65532, `backup_key` und `backup_credentials` der 999.
- `database_password` gehoert dem Nutzer von `api`. Das Image von PostgreSQL liest die Datei noch als `root`.
- Kann ein Image keine Datei lesen, nimm `${NAME:?}`. Dann steht der Wert aber in `docker inspect`.
- Der Zugang zur Registry darf nur lesen. `docker login` speichert ihn lesbar auf der Platte.

## Deployment

Der Server holt selbst, die CI hat keinen Zugang. Die Version steht in der Compose-Datei, ein Deployment ist also ein
gemergter Pull Request im Repo des Servers.

`deploy.sh`, per Timer alle paar Minuten:

```sh
#!/bin/sh
set -eu
exec 9> /run/lock/shop-deploy.lock
flock -n 9 || { echo "Es laeuft schon ein Deployment" >&2; exit 1; }

compose() { docker compose --project-directory /srv/shop "$@"; }

before=$(git -C /srv/shop rev-parse HEAD)
git -C /srv/shop pull --quiet --ff-only
after=$(git -C /srv/shop rev-parse HEAD)
[ "$before" != "$after" ] || [ "${1:-}" = "--force" ] || exit 0

compose config --quiet
compose pull
if [ -n "$(compose ps --quiet --status running database)" ]; then
  point="before-$(date -u +%Y%m%dT%H%M%SZ)"
  compose exec -T -u postgres database psql -XAtq \
    -c "SELECT pg_create_restore_point('$point')" -c "SELECT pg_switch_wal()"
  echo "Punkt fuer den Rueckweg: $point"
fi
compose up -d --wait --wait-timeout 300
```

- `--wait` endet mit einem Fehler, wenn ein Dienst nicht gesund wird. Der Timer muss diesen Fehler melden.
- Scheitert ein Lauf, ist der Commit schon geholt. Der naechste Lauf tut dann nichts. Starte ihn nach der Ursache mit
  `--force`.
- Beim Tausch des Containers ist der Dienst kurz weg. Darf er das nicht, reicht ein Server mit Compose nicht aus.

## Rueckweg

| Fall | Weg |
|---|---|
| Eine Version zurueck, auch nach einer Migration | Vorige Version in `compose.yaml` eintragen, committen, `deploy.sh`. Die Datenbank bleibt, wie sie ist. |
| Ausnahme: weiter zurueck, oder die vorige Version laeuft mit der neuen Datenbank nicht | Datenbank auf den Punkt `before-…` zuruecksetzen, dazu die alte Version. Eine Decision haelt das vorher fest. |

Der erste Weg genuegt, weil jede Migration die vorige Version weiterlaufen laesst, siehe `database` 8 und `delivery` 5
in `software-engineering`. Den Punkt setzt `deploy.sh` trotzdem jedes Mal.
Der zweite Weg steht unter „Ernstfall“ in [postgres-backup](postgres-backup.md). Alles, was nach dem Punkt geschrieben
wurde, ist danach weg. Frag den User vorher.

Dabei haelt eine eigene Shell die Sperre, bis der neue Stand committet ist:

```sh
exec 9> /run/lock/shop-deploy.lock
flock -n 9 || echo "Ein Deployment laeuft, warte und versuch es noch einmal"
# … wiederherstellen, Compose-Dateien aendern, committen
exec 9>&-
```

## Platz aufraeumen

Alte Images fuellen die Platte. Loesch nur unbenutzte Images nach Alter:
`docker image prune --all --force --filter "until=720h"`. Der Rueckweg holt eine alte Version neu aus der Registry.
`prune` mit Volumes gehoert in kein Skript. `docker volume prune --all` loescht auch benannte Volumes, deren Container
gerade fehlt, etwa waehrend einer Wiederherstellung.
