# shop

- Onlineshop von `acme`: Go-API unter `api/`, React-Web unter `web/`.

## Verbote

- `.env`: nie lesen, nie bearbeiten. Nur der User aendert sie.
- Build, Test, Lint nur ueber `./dev`. Nie direkt `go` oder `npm`.
- Migrationen unter `api/migrations/`: gemergte nie aendern, immer eine neue anlegen.

## Git

- Nie direkt auf `main`, immer Branch und Pull Request. Ausnahme: Tippfehler in `README.md`.
- Merge nur durch den User. Gruener Build ist keine Freigabe.

## Skills ohne Aufruf

| Bedingung | Skill |
|---|---|
| Version veroeffentlichen, Changelog schreiben | `release` |
