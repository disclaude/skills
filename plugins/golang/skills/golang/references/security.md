# Sicherheit

So setzt Go die Regeln 4 und 11 bis 14 aus `security` in `software-engineering` um.

## Anfragen von anderen Seiten (Regel 12)

`net/http` bringt die Pruefung mit. Haeng sie mit `r.Use(a.sameSite())` vor alle Routen, hinter die Logzeile:

```go
// internal/api/routes.go
// Refuses a change that a browser sends from another site.
func (a *api) sameSite() func(http.Handler) http.Handler {
	protection := http.NewCrossOriginProtection()
	protection.SetDenyHandler(a.public(func(http.ResponseWriter, *http.Request) error { return errOtherSite }))
	return protection.Handler
}
```

- `errOtherSite` steht in `refusals` mit 403 und „Diese Anfrage kam von einer anderen Seite.“ Ohne `SetDenyHandler`
  antwortet Go mit reinem Text.
- Eine zweite eigene Seite traegst du mit `AddTrustedOrigin` ein. `AddInsecureBypassPattern` brauchst du nicht: Ein
  Aufruf ohne `Sec-Fetch-Site` und `Origin` kommt durch, also auch ein API-Token und die Meldung eines Dienstes.
- `coder/websocket` prueft `Origin` in `Accept` selbst. Schalte das nicht mit `InsecureSkipVerify` ab.

Pruefung: Ein Test storniert mit `Origin: https://evil.example` und mit `Sec-Fetch-Site: same-site`.

## Sitzung und Passwoerter (Regeln 4 und 11)

```go
// Sent at sign-in and again whenever the last use is stored. The limit differs for customers and staff.
func sessionCookie(token string, idle time.Duration) *http.Cookie {
	return &http.Cookie{
		Name:     "__Host-session",
		Value:    token,
		Path:     "/",
		MaxAge:   int(idle.Seconds()),
		HttpOnly: true,
		Secure:   true,
		SameSite: http.SameSiteLaxMode,
	}
}
```

- Das Token kommt aus `rand.Text()` in `crypto/rand`, gespeichert wird `sha256.Sum256([]byte(token))`.
- Passwoerter: `argon2.IDKey` aus `golang.org/x/crypto/argon2` mit `time` 2, `memory` 19\*1024, `threads` 1 und 32 Byte
  Laenge, dazu 16 Byte Salt aus `crypto/rand`. Die Funktion gibt nur den Hash zurueck. Speicher Salt und Parameter
  daneben, sonst laesst sich spaeter nichts erhoehen. Vergleich mit `subtle.ConstantTimeCompare`.

## Hochgeladene Dateien (Regel 13)

`http.DetectContentType` liest die ersten 512 Byte und reicht fuer PNG, JPEG, GIF, WebP und PDF. Ein `.docx` meldet es
als `application/zip`, ein SVG als Text. Beides gehoert nicht ungeprueft auf die Liste.

## Adressen vom Nutzer (Regel 14)

`Control` laeuft nach der Namensaufloesung und vor jeder Verbindung, also auch nach einer Weiterleitung:

```go
// internal/outside/client.go
// What IsPrivate and IsGlobalUnicast let through.
var reserved = []netip.Prefix{
	netip.MustParsePrefix("0.0.0.0/8"),
	netip.MustParsePrefix("100.64.0.0/10"),
	netip.MustParsePrefix("192.0.0.0/24"),
	netip.MustParsePrefix("198.18.0.0/15"),
	netip.MustParsePrefix("240.0.0.0/4"),
	netip.MustParsePrefix("::/96"),
	netip.MustParsePrefix("64:ff9b::/96"),
	netip.MustParsePrefix("64:ff9b:1::/48"),
	netip.MustParsePrefix("2002::/16"),
	netip.MustParsePrefix("fec0::/10"),
}

func refuseInternal(
	_ string,
	address string,
	_ syscall.RawConn,
) error {
	target, err := netip.ParseAddrPort(address)
	if err != nil {
		return fmt.Errorf("read target: %w", err)
	}
	ip := target.Addr().Unmap()
	isReserved := slices.ContainsFunc(reserved, func(p netip.Prefix) bool { return p.Contains(ip) })
	if !ip.IsGlobalUnicast() || ip.IsPrivate() || isReserved {
		return ErrInternalTarget
	}
	return nil
}

func NewClient() *http.Client {
	dialer := &net.Dialer{Timeout: 2 * time.Second, Control: refuseInternal}
	return &http.Client{
		Timeout: 5 * time.Second,
		// No Proxy: behind one, the check would see only its address.
		Transport: &http.Transport{DialContext: dialer.DialContext, ForceAttemptHTTP2: true},
	}
}
```

Der Fehler von `Get` nennt die IP-Adresse. Er gehoert ins Log, nicht in die Antwort.
Pruefung: Ein Test ruft `127.0.0.1`, `localhost` und eine Weiterleitung dorthin auf und findet `ErrInternalTarget`.
