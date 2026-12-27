# Laufzeit-Images

Die Nummern verweisen auf die Regeln in [`SKILL.md`](../SKILL.md). Stand der Angaben zu fremden Images: Dezember 2026.

## Auswahl

| Dienst | Image | Startet mit |
|---|---|---|
| Go, statisch gebaut | `gcr.io/distroless/static-debian13:nonroot` | eigenem `ENTRYPOINT` |
| Java | `gcr.io/distroless/java25-debian13:nonroot` | `java -jar`, das Jar steht in `CMD` |
| Node | `gcr.io/distroless/nodejs24-debian13:nonroot` | `node`, das Skript steht in `CMD` |
| Binary mit glibc | `gcr.io/distroless/base-debian13:nonroot`, mit C++ `cc-debian13` | eigenem `ENTRYPOINT` |
| braucht ein fremdes Programm, etwa `git` | `debian:trixie-slim` mit nur diesem Paket | eigenem `ENTRYPOINT` |

- Die gueltige Liste steht im [README von distroless](https://github.com/GoogleContainerTools/distroless). Was dort
  fehlt, bekommt keine Updates mehr. Images mit `-debian12` sind schon nicht mehr aufgefuehrt.
- Nimm dieselbe Hauptversion der Sprache wie beim Bauen, also Node 24 fuer beides.
- Die Images sind signiert. Den Befehl fuer `cosign verify` nennt das README.

**Docker Hardened Images** sind die Alternative, wenn ein Image bei distroless fehlt oder du feste Versionen im Tag
brauchst. Die Stufe Community ist kostenlos und steht unter Apache 2.0.

- Sie liegen unter `dhi.io/<image>:<tag>`, und auch Community verlangt
  [`docker login dhi.io`](https://docs.docker.com/dhi/how-to/use/). Jede CI und jeder Rechner, der baut, braucht also
  ein Docker-Konto.
- Zum Bauen gibt es Tags mit `-dev`, darin sind Shell und Paketmanager. Die letzte Stufe nimmt ein Tag ohne `-dev`.
- Der Benutzer hat die UID 65532 und kann nicht ueberall Ports unter 1025 oeffnen. Weitere Punkte nennt die
  [Checkliste zum Umstieg](https://docs.docker.com/dhi/migration/checklist/).
- Eine zugesagte Frist fuer Sicherheitsupdates haben erst die bezahlten Stufen.

## Vollstaendige Beispiele

`<digest>` ist ein Platzhalter. Den Wert liefert `docker buildx imagetools inspect <image>:<tag>` in der Zeile `Digest`.
Er gilt fuer alle Architekturen zugleich.

### Go

```dockerfile
# The Go image is the one of .devcontainer/Dockerfile.
FROM --platform=$BUILDPLATFORM golang:1.27.5-trixie@sha256:<digest> AS build
ARG TARGETOS
ARG TARGETARCH
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 GOOS=$TARGETOS GOARCH=$TARGETARCH go build -trimpath -o /out/shop ./cmd/shop

FROM gcr.io/distroless/static-debian13:nonroot@sha256:<digest>
COPY --from=build /out/shop /usr/local/bin/shop
EXPOSE 8080
USER 65532:65532
HEALTHCHECK CMD ["/usr/local/bin/shop", "healthcheck"]
ENTRYPOINT ["/usr/local/bin/shop"]
```

### Node

```dockerfile
FROM --platform=$BUILDPLATFORM node:24.22.0-trixie-slim@sha256:<digest> AS build
WORKDIR /src
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
RUN npm run build

# The build bundles every dependency into dist/, so the runtime needs no node_modules.
FROM gcr.io/distroless/nodejs24-debian13:nonroot@sha256:<digest>
WORKDIR /app
COPY --from=build /src/dist dist
ENV NODE_ENV=production
EXPOSE 3000
USER 65532:65532
CMD ["dist/server.js"]
```

- Bau mit allen Abhaengigkeiten. `npm ci --omit=dev` vor `npm run build` laesst den Bundler weg.
- Buendelt der Build nicht alles, kopier `node_modules` nach `npm prune --omit=dev` mit. Pakete mit nativem Code muessen
  dann fuer die Zielarchitektur gebaut sein, also ohne `--platform=$BUILDPLATFORM`.

### Java

```dockerfile
# Built and tested before by ./dev build in the devcontainer.
FROM gcr.io/distroless/java25-debian13:nonroot@sha256:<digest>
WORKDIR /app
# The manifest of the jar names lib/ relative to itself, so both stay side by side.
COPY target/lib/ lib/
COPY target/shop.jar shop.jar
EXPOSE 8080
USER 65532:65532
CMD ["shop.jar"]
```

## Healthcheck

Ohne Shell und `curl` prueft das Programm sich selbst:

- Go: `shop healthcheck` ruft `http://127.0.0.1:8080/healthz` auf und endet mit 0 oder 1.
- Node: `HEALTHCHECK CMD ["/nodejs/bin/node", "dist/healthcheck.js"]`.
- Kubernetes beachtet `HEALTHCHECK` nicht. Dort fragt eine `httpGet`-Probe von aussen.

## Fehlersuche ohne Shell

Distroless hat zu jedem Image ein Tag mit einer Shell, fuer den normalen Benutzer `debug-nonroot`:

```bash
docker run --rm -it --entrypoint sh gcr.io/distroless/static-debian13:debug-nonroot
```

Tausch dafuer das letzte `FROM` nur lokal aus. Veroeffentlicht wird dieses Image nie.

## Herkunft nachweisen

`docker buildx build --sbom=true --provenance=mode=max` legt Stueckliste und Herkunft zum Image. Der Treiber `docker`
braucht dafuer den
[containerd-Image-Store](https://docs.docker.com/build/metadata/attestations/), sonst scheitert der Build. Pflicht ist
es nur, wenn der Empfaenger danach fragt.
