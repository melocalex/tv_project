<p align="center">
  <img src="docs/assets/opensofa_hero.png" alt="OpenSofa — Tux entspannt auf dem Sofa" width="100%" />
</p>

<p align="center">
  <a href="README.md">🇺🇸 English</a> &nbsp;·&nbsp;
  <a href="README.pt-BR.md">🇧🇷 Português (BR)</a> &nbsp;·&nbsp;
  <a href="README.es.md">🇪🇸 Español</a> &nbsp;·&nbsp;
  <a href="README.fr.md">🇫🇷 Français</a> &nbsp;·&nbsp;
  <a href="README.de.md"><b>🇩🇪 Deutsch</b></a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Lizenz-MIT-00d8ff?style=flat-square" alt="MIT Lizenz" />
  <img src="https://img.shields.io/badge/Roku-BrighterScript-8b5cf6?style=flat-square" alt="Roku BrighterScript" />
  <img src="https://img.shields.io/badge/Paket-1.1%20MB-10b981?style=flat-square" alt="Paket 1.1 MB" />
  <img src="https://img.shields.io/badge/Sprachen-5-f59e0b?style=flat-square" alt="5 Sprachen" />
  <img src="https://img.shields.io/badge/Werbung-NULL-f43f5e?style=flat-square" alt="Keine Werbung" />
</p>

---

**Das ist OpenSofa** — ein kostenloser, werbefreier Open-Source-Player für **M3U & Xtream Codes** auf Roku TVs.  
Entwickelt in **BrighterScript + SceneGraph**, optimiert für 512-MB-Roku-TVs und große Playlists.

> **Hinweis (BYOC):** OpenSofa ist nur ein Mediaplayer. Es stellt keine Sender, Filme, Serien oder Abos bereit.

## Funktionen

- 🍿 **Filme, Serien, Musik & Catch-up:** Xtream + M3U/M3U8 kombiniert, optionales TMDB, Weiterschauen, Auto-Nächste-Folge, Raster/Liste, Sortierung/Zufall und **M3U-/Xtream-Catch-up** (`shift`, `append`, `default`, `flussonic`) + Vortag im EPG.
- 📱 **Handy-Companion:** 6-stelliger QR-Code (Cloudflare Worker löscht Zugangsdaten sofort beim Lesen), Profile, Katalog-Suche und Fernbedienung. Optionale lokale HTTP-Einrichtung + `.m3u`/`.m3u8`-Upload hinter `bs_const=LOCAL_SETUP=false` ([`docs/LOCAL_SETUP.md`](docs/LOCAL_SETUP.md)).
- 🛟 **Stabile Wiedergabe:** verständliche Fehler in 5 Sprachen, `.m3u8` ↔ `.ts` Fallback (max. 4 Versuche), Neustart bei hängendem Stream (25 s), 3-s-Debounce, Reset nach 2 Min.
- 📺 **EPG-Suche:** `url-tvg` / `x-tvg-url` (4-MB-Limit, gzip übersprungen), Suche in geladenen Sendungen (vorbei/live/demnächst, Jugendschutz-Filter).
- 🌙 **Komfort:** Overscan-Ränder, bis zu 4 Profile, Jugendschutz-PIN, Sleep-Timer, Nachtmodus, NASA-Fotos & Ambiente.
- 🧑‍💻 **BrighterScript + MIT:** `libretv-guard`-Plugin, **1,1 MB** Paketgröße und **225 Unit-Tests**.

```bash
./tests/run.sh && ./scripts/package.sh && ./scripts/simulator.sh
```

> *Ich vermisse meine Oma. · Jesus Christus ist der Herr.*

Lizenz: **[MIT](LICENSE)** · Echte Roku-TV-Tests vor Store-Einreichung noch offen.
