# Sicherheit

So setzt ein Cloudflare Worker die Regeln 4 und 11 bis 14 aus `security` in `software-engineering` um. Im Browser bleibt
davon nur: Die Sitzung steht nie im `localStorage`.

**1. Ruf `comesFromOtherSite` in `fetch` vor allen Routen auf und antworte dann mit 403 (Regel 12).**

```ts
// src/worker/site.ts
const READING: ReadonlySet<string> = new Set(['GET', 'HEAD', 'OPTIONS']);

/** Only a browser sends these headers. A token or a webhook has neither and brings no cookie. */
export const comesFromOtherSite = (request: Request): boolean => {
    if (READING.has(request.method)) {
        return false;
    }
    const site = request.headers.get('sec-fetch-site');
    if (site !== null) {
        return site !== 'same-origin' && site !== 'none';
    }
    const origin = request.headers.get('origin');
    return origin !== null && origin !== new URL(request.url).origin;
};
```

Ein WebSocket beginnt mit `GET`. Pruef dort `Origin` eigens, bevor du 101 antwortest.
Pruefung: Ein Test im Worker storniert mit `origin: 'https://evil.example'` und mit `'sec-fetch-site': 'same-site'` und
findet die Bestellung danach offen.

**2. Speicher vom Token der Sitzung nur den SHA-256 (Regeln 4 und 11).** Das Token sind 32 Byte aus
`crypto.getRandomValues`, den Hash macht `crypto.subtle.digest('SHA-256', token)`. Die letzte Nutzung schreibst du
seltener fort als sie geschieht, D1 rechnet jede geschriebene Zeile ab. Nur dann schickst du auch das Cookie neu.
Pruefung: `rows_written` ist beim zweiten Lesen in fuenf Minuten null.

**3. Hash Passwoerter im Worker mit `scrypt` aus `node:crypto`.** Abweichung von Regel 4: Argon2id gibt es dort nicht.
Besser ist es, im Worker gar keine Passwoerter zu halten, etwa mit einer Anmeldung ueber einen fremden Anbieter.

```ts
// src/worker/password.ts
// 32 MiB. Without maxmem scrypt refuses to use that much.
const COST: ScryptOptions = {
    N: 2 ** 15,
    r: 8,
    p: 3,
    maxmem: 64 * 1024 * 1024,
};
```

Speicher Salt und Werte neben dem Hash und vergleich mit `timingSafeEqual`. Alle Anfragen einer Instanz teilen sich
128 MB. Ein Hash braucht mehr Rechenzeit als die 10 ms des kostenlosen Plans.
Pruefung: Ein Test im Worker hasht dasselbe Passwort zweimal mit demselben Salt.

**4. Vergleich den Anfang einer hochgeladenen Datei mit der Signatur der erlaubten Typen (Regel 13).** `file.type` nennt
der Absender. Liefer sie mit `content-disposition: attachment` und `x-content-type-options: nosniff` aus, auch aus R2.
Beispiel: PNG beginnt mit den Byte `89 50 4E 47 0D 0A 1A 0A`.
Pruefung: Ein Test laedt HTML mit `type: 'image/png'` hoch und bekommt 400.

**5. Ruf eine Adresse vom Nutzer mit `redirect: 'error'` auf und schalte `global_fetch_strictly_public` ein
(Regel 14).** Private Ziele sperrt Cloudflare im Betrieb selbst, auch nach der Namensaufloesung. Ohne den Schalter geht
ein Aufruf an die eigene Zone aber direkt zum Server dahinter, an Access und WAF vorbei.
`redirect: 'error'` braucht ein `compatibility_date` ab `2026-12-22`, davor den Schalter `fetch_redirect_error`. Braucht
der Zweck Weiterleitungen, nimm `'manual'` und pruef jedes Ziel.
Beispiel: `"compatibility_flags": ["global_fetch_strictly_public", "fetch_redirect_error"]`
Pruefung: Review. Die Sperre von Cloudflare gilt nur ausgeliefert, ein Test im lokalen `workerd` zeigt sie nicht.
