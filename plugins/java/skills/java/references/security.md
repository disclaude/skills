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

`HttpClient` aus dem JDK loest den Namen selbst auf und laesst sich keine gepruefte Adresse geben. Nimm nur fuer diese
Aufrufe Apache HttpClient 5: Dessen `DnsResolver` laeuft vor jeder neuen Verbindung, auch nach einer Weiterleitung. Ein
eigener ruft `InetAddress.getAllByName` auf und wirft `UnknownHostException`, sobald eine Adresse intern ist:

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
                    || first == 0x00 && second == 0x64
                    || first == 0x20 && second == 0x02;
        }
        return first == 0
                || first >= 240
                || first == 100 && (second & 0xc0) == 64
                || first == 192 && second == 0 && bytes[2] == 0
                || first == 198 && (second & 0xfe) == 18;
    }
```

Pruefung: Ein Test ruft `127.0.0.1`, `localhost` und eine Weiterleitung dorthin auf. Keiner erreicht das Ziel.
