# Beispiel einer ui-Regeldatei

Das Repo `acme/shop` ist erfunden und zeigt nur die Form: Go-API unter `api/`, React-Web unter `web/`, Swift-App unter
`app/`. Auch die Befehle mit `./dev` sind erfunden. So saehe dort `ui-web.md` aus:

```markdown
---
paths:
  - "web/**"
  - "design/states/**"
---

# Review: Web-UI

- Dummydaten: je Komponente und Seite `design/states/{name}.json`, ein Schluessel je Zustand.
  Web und App lesen dieselbe Datei.
  Beispiel: `design/states/cart.json` mit `leer`, `laedt`, `fehler`, `gefuellt`, `gutschein`.
- Katalog: je Komponente eine Story unter `web/src/{bereich}/{Name}.stories.tsx`, eine Story je
  Schluessel aus der Dummydaten-Datei. Beispiel: `web/src/cart/Cart.stories.tsx`.
- Pflichtzustaende: Seiten mit Liste zeigen zusaetzlich `viele-artikel` (mindestens 50 Eintraege)
  und `langer-name`.
- Bilder: `./dev web shots` schreibt je Story 1280 und 390 px, hell und dunkel, nach `web/shots/`.
- Entwurf: `design/mockups/shop.html`; Bilder davon mit `./dev design shots`.
- Grenzen: keine; laeuft im Devcontainer.
```

`paths` nennt neben `web/**` auch `design/states/**`, weil die Web-Stories aus dieser Quelle lesen. Sonst waehlt ein PR,
der nur die Dummydaten aendert, keine Regeldatei.

In `ui-app.md` desselben Repos stuende:

- unter Grenzen: „Simulator nur auf dem Mac“,
- unter Breiten: „375 pt statt 390, das festgelegte Simulator-Geraet ist 375 pt breit; 1280 entfaellt, die App laeuft
  nur auf dem iPhone“.
