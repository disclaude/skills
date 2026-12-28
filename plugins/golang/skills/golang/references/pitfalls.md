# Fallen

## JSON

- Ein `nil`-Slice wird zu `null`. Leg Listen fuer die Antwort mit `make` und Laenge 0 an.
- `omitempty` laesst `time.Time` stehen und schreibt das Jahr 1. Nimm `omitzero` oder einen Zeiger.
- Ein fehlendes Feld sieht aus wie `0` oder `""`. Nimm in der Anfrage Zeiger und pruef sie auf `nil`.
- `Decode` liest nur den ersten Wert, und `More` uebersieht ein `]` dahinter. Pruef das Ende mit
  `decoder.Token()` auf `io.EOF`, dazu `DisallowUnknownFields` und `http.MaxBytesReader`. Dessen `*http.MaxBytesError`
  wird zu 413.
- `uuid.Parse` nimmt auch `{…}`, `urn:uuid:…` und 32 Zeichen ohne Striche. Wo die Schreibweise zaehlt, vergleich
  `id.String()` mit der Eingabe.

## HTTP

- `http.Server` hat keine Zeitlimits. Setz `ReadHeaderTimeout`, `ReadTimeout`, `WriteTimeout` und `IdleTimeout`.
- `middleware.RealIP` ist veraltet, weil jeder Client die Adresse faelschen kann. Nimm `ClientIPFromHeader` mit genau
  dem Header, den dein Proxy setzt.
- `middleware.RequestID` uebernimmt die Kennung vom Client und beginnt eigene mit dem Hostnamen. Die Kennung geht in
  die Antwort, also erzeug sie mit `rand.Text()` aus `crypto/rand`.
- `middleware.Timeout` beendet nur den `ctx`, nicht den Handler. Auf Routen mit Datenstrom hat es nichts zu suchen.
- Ein eigener `ResponseWriter` verdeckt `Flush` und Fristen. Nimm `middleware.NewWrapResponseWriter` oder gib ihm
  `Unwrap`.

## Datenbankadresse

- `sql.Open("pgx", url)` und `pgx.Connect` scheitern an `pool_…` in der Adresse, denn das kennt nur `pgxpool`. Lies sie
  mit `pgxpool.ParseConfig` und oeffne mit `stdlib.OpenDB(*config.ConnConfig)`, wie `Config` in
  [`migrate.go`](../templates/internal/postgres/migrate.go).

## Konfiguration

- `required` in envconfig laesst eine leere Variable durch und meldet nur die erste fehlende. Lies alles als `string`
  ohne `required`, pruef danach und sammle mit `errors.Join`.
- Version und Commit (`operations` 5) kommen im Image aus `APP_VERSION` und `APP_COMMIT`. Ein direkt installiertes
  Programm bekommt sie beim Bau: `-ldflags "-X main.version=1.8.0 -X main.commit=6a43207"`.
- Kann envconfig einen Wert nicht umwandeln, steht er im Fehler. Auch deshalb `string`.

## Start und Ende

- `os.Exit` und `log.Fatal` ueberspringen jedes `defer`. `main` ruft `run(ctx) error` und beendet erst danach.
- `signal.NotifyContext` beendet `ctx`. Gib `server.Shutdown` einen frischen mit
  `context.WithTimeout(context.WithoutCancel(ctx), …)`, sonst wartet es nicht.
- Schliess in dieser Reihenfolge: Server, Jobs (`sync.WaitGroup`), Datenbank.
- Arbeit nach der Antwort laeuft nie am `ctx` der Anfrage, er endet mit ihr. Sie gehoert in die Ausgangstabelle.

## Speicher beim Build

Go uebersetzt jedes importierte Paket ganz. `aws-sdk-go-v2/service/ec2` braucht allein 2,9 GB fuer fuenf Abfragen
(gemessen mit Go 1.27, 4 Threads).

- Miss vor einem neuen grossen SDK mit leerem `GOCACHE` und halt es gegen den kleinsten Runner.
- Fuer wenige Aufrufe schreib einen eigenen Client.
- Sonst in dieser Reihenfolge: `-gcflags='github.com/aws/...=-l'` (2,9 auf 1,5 GB), `GOMEMLIMIT=2000MiB` fuer
  `golangci-lint` (3,3 auf 2,0 GB), zuletzt `go test -p 2` (deutlich langsamer).
- `-race` weglassen, `GOGC=50` oder `golangci-lint -j 2` bringen kaum etwas.
