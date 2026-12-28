# Sicherheit

So setzt Java die Regeln 4 und 11 bis 14 aus `security` in `software-engineering` um.

## Anfragen von anderen Seiten (Regel 12)

`refuseOtherSites` in [`HttpServer`](../templates/src/main/java/example/acme/shop/api/HttpServer.java) laeuft vor jeder
Route und antwortet mit 403.

- Eine zweite eigene Seite kommt als Liste aus `Settings` dazu und wird mit dem ganzen `Origin` verglichen.
- Ein Aufruf ohne `Sec-Fetch-Site` und `Origin` kommt durch, also auch ein API-Token und die Meldung eines Dienstes.
- `before` gilt nicht fuer WebSockets. Dort prueft `wsBeforeUpgrade` dasselbe, auch bei `GET`.

Pruefung: Ein Test storniert mit `Origin: https://evil.example` und mit `Sec-Fetch-Site: same-site`. `HttpClient` setzt
beide Koepfe.

## Sitzung und Passwoerter (Regeln 4 und 11)

- Schreib das Cookie als Kopf `Set-Cookie`, wie in Regel 11.
- Das Token sind 32 Byte aus `SecureRandom`, als Base64 fuer Adressen. Gespeichert wird ihr SHA-256 aus `MessageDigest`.
- `password4j` nimmt ohne Angabe 15 MiB fuer Argon2id. Nenn die Werte selbst:

```java
    private static final Argon2Function ARGON2 = Argon2Function.getInstance(
            19 * 1024,
            2,
            1,
            32,
            Argon2.ID
    );
```

  Hashen: `Password.hash(password).addRandomSalt().with(ARGON2)`. Salt und Werte stehen im Ergebnis.

## Hochgeladene Dateien (Regel 13)

- `Files.probeContentType` geht nach der Endung: HTML in `foto.png` ist dort `image/png`.
- `URLConnection.guessContentTypeFromStream` liest den Inhalt und erkennt PNG und JPEG. PDF kennt es nicht, und WebP
  haelt es fuer Ton. Vergleich dafuer die ersten Byte selbst: `%PDF-` am Anfang, bei WebP `RIFF` und ab Byte 8 `WEBP`.

## Adressen vom Nutzer (Regel 14)

Gib OkHttp fuer diese Aufrufe eine eigene `SocketFactory`, deren Socket die Adresse prueft, bevor er sich verbindet.
Jede direkte Verbindung beginnt dort, auch nach einer Weiterleitung. Zu einem internen Ziel entsteht so gar keine.

```java
/** OkHttp only calls createSocket() without arguments; the other four throw. */
final class OutsideOnlySockets extends SocketFactory {

    @Override
    public Socket createSocket() {
        return new Socket() {
            @Override
            public void connect(final SocketAddress target, final int timeout) throws IOException {
                if (!(target instanceof final InetSocketAddress address)
                        || address.isUnresolved()
                        || InternalAddresses.isInternal(address.getAddress())) {
                    throw new IOException("internal address refused");
                }
                super.connect(target, timeout);
            }
        };
    }

    @Override
    public Socket createSocket(final String host, final int port) {
        throw new UnsupportedOperationException();
    }

    @Override
    public Socket createSocket(final InetAddress host, final int port) {
        throw new UnsupportedOperationException();
    }

    @Override
    public Socket createSocket(
            final String host,
            final int port,
            final InetAddress localHost,
            final int localPort
    ) {
        throw new UnsupportedOperationException();
    }

    @Override
    public Socket createSocket(
            final InetAddress host,
            final int port,
            final InetAddress localHost,
            final int localPort
    ) {
        throw new UnsupportedOperationException();
    }
}
```

```java
        _client = new OkHttpClient.Builder()
                .socketFactory(new OutsideOnlySockets())
                .proxy(Proxy.NO_PROXY)
                .callTimeout(Duration.ofSeconds(5))
                .build();
```

- Ein eigenes `Dns` genuegt nicht: OkHttp fragt es nicht, wenn die Adresse schon eine IP nennt, etwa
  `http://169.254.169.254/`.
- Ein Network Interceptor prueft zu spaet: Er laeuft erst, wenn die Verbindung samt TLS steht. Es ginge keine Anfrage
  hinaus, aber eine Verbindung nach innen.
- Ohne `Proxy.NO_PROXY` gilt der Proxy des Systems. Der Socket saehe dann nur dessen Adresse, nicht das Ziel.
- Bau den Client neu, nicht mit `newBuilder()` aus einem anderen. Er teilte sich sonst dessen offene Verbindungen, und
  die `SocketFactory` gehoert nicht zu dem, was OkHttp dabei vergleicht.

Was intern ist, sagt `InternalAddresses`:

```java
    static boolean isInternal(final InetAddress address) {
        return address.isAnyLocalAddress()
                || address.isLoopbackAddress()
                || address.isLinkLocalAddress()
                || address.isSiteLocalAddress()
                || address.isMulticastAddress()
                || isReserved(address);
    }

    /** What the methods of InetAddress let through. */
    private static boolean isReserved(final InetAddress address) {
        final var bytes = address.getAddress();
        final var first = Byte.toUnsignedInt(bytes[0]);
        final var second = Byte.toUnsignedInt(bytes[1]);
        if (address instanceof Inet6Address) {
            return (first & 0xfe) == 0xfc
                    || first == 0x00
                    || first == 0x20 && second == 0x02;
        }
        return first == 0
                || first >= 240
                || first == 100 && (second & 0xc0) == 64
                || first == 192 && second == 0 && bytes[2] == 0
                || first == 198 && (second & 0xfe) == 18;
    }
```

Pruefung: Ein Test ruft `127.0.0.1`, `localhost` und eine Weiterleitung dorthin auf. Keiner erreicht das Ziel, auch
nicht mit einer Verbindung ohne Anfrage. `isInternal` lehnt `::127.0.0.1` ab und laesst eine oeffentliche IPv6-Adresse
durch.
