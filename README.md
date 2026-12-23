<p align="center">
  <img src="docs/assets/opensofa_hero.png" alt="OpenSofa — Tux lounging on a sofa with a TV remote" width="100%" />
</p>

<p align="center">
  <a href="README.md"><b>🇺🇸 English</b></a> &nbsp;·&nbsp;
  <a href="README.pt-BR.md">🇧🇷 Português (BR)</a> &nbsp;·&nbsp;
  <a href="README.es.md">🇪🇸 Español</a> &nbsp;·&nbsp;
  <a href="README.fr.md">🇫🇷 Français</a> &nbsp;·&nbsp;
  <a href="README.de.md">🇩🇪 Deutsch</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/license-MIT-00d8ff?style=flat-square" alt="MIT License" />
  <img src="https://img.shields.io/badge/Roku-BrighterScript-8b5cf6?style=flat-square" alt="Roku BrighterScript" />
  <img src="https://img.shields.io/badge/package-1.1%20MB-10b981?style=flat-square" alt="Package size 1.1 MB" />
  <img src="https://img.shields.io/badge/languages-5-f59e0b?style=flat-square" alt="5 Languages" />
  <img src="https://img.shields.io/badge/ads%20%26%20paywalls-ZERO-f43f5e?style=flat-square" alt="Zero ads and paywalls" />
</p>

---

**Meet OpenSofa** — a free, open-source, living-room-grade **M3U & Xtream Codes** player for Roku TVs.  
Built with **BrighterScript + SceneGraph**, tuned for 512 MB Roku TVs and giant playlists, and starring one very relaxed penguin who refuses to pay \$20 just to open his own playlist.

> **Disclaimer (BYOC):** OpenSofa is a media player **only**. It does **not** include, host, sell, or link to any TV channels, movies, series, or subscriptions. Bring your own legal M3U/M3U8 playlist or Xtream Codes account.

---

## Why OpenSofa?

| Feature | Typical Paid IPTV App | **OpenSofa** |
|---|:---:|:---:|
| Price | \$10 – \$20 / yr or lifetime | **Free forever (MIT)** |
| Ads / paywalls / NAG screens | Often | **None** |
| Multi-server merge (Xtream + M3U) | Sometimes | **Yes** |
| Smart format fallback & stall recovery | Rare | **Yes (4 attempts, 25 s stall guard)** |
| M3U + Xtream Catch-up | Paid / Xtream only | **Both (`shift`, `append`, `default`, `flussonic`)** |
| Phone Pairing + Mobile Companion Browser | Extra app / subscription | **Built-in (Cloudflare Worker)** |
| Optional Local LAN HTTP Setup & Upload | No | **Yes (sideload builds)** |
| Profiles, Watchlist, Parental PIN | Sometimes | **Yes (PIN + 3-strike lock)** |
| Languages | 1 – 2 | **5 (`EN`, `PT-BR`, `ES`, `FR`, `DE`)** |
| Telemetry | Closed servers / MAC tracking | **Off by default (opt-in counters only)** |

---

## Everything Tux Built While Lounging Around

<table>
  <tr>
    <td width="50%" valign="top">
      <img src="docs/assets/tux_popcorn.png" alt="Tux eating popcorn on the sofa" width="100%" /><br/>
      <b>Movies, Series, Music & Catch-up</b><br/>
      • <b>Xtream + M3U/M3U8 + Multi-Server Merge</b> in one guide<br/>
      • <b>Optional TMDB enrichment</b> (your own free token)<br/>
      • <b>Continue Watching & Auto-Next-Episode</b> (even from Home)<br/>
      • <b>Grid & List views</b> with synopsis, year, rating & director filters<br/>
      • <b>Sort & Random</b>: A–Z, Z–A, newest, year, rating, shuffle & Surprise Me<br/>
      • <b>Dedicated Music / Radio tab</b> + clean audio-only dimmer<br/>
      • <b>M3U & Xtream Catch-up</b> + previous guide day when archive data exists
    </td>
    <td width="50%" valign="top">
      <img src="docs/assets/tux_phone.png" alt="Tux casting from a glowing phone" width="100%" /><br/>
      <b>Phone Companion & Remote</b><br/>
      • <b>6-digit QR Pairing</b> — skip typing long URLs with the TV remote<br/>
      • <b>Mobile-first companion UI</b>: switch profiles, browse Movies/Series/Live/Music, sort & tap to play on TV<br/>
      • <b>Authenticated session</b> (`X-Companion-Token`), short-lived 5-min KV pairing, instant delete on read<br/>
      • <b>Pre-flight server test</b> + opt-in local connection profile memory<br/>
      • <b>Optional LAN HTTP setup</b> & <code>.m3u</code>/<code>.m3u8</code> upload (up to 100 MB, gated behind <code>bs_const=LOCAL_SETUP=false</code> — see <a href="docs/LOCAL_SETUP.md">docs/LOCAL_SETUP.md</a>)
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <img src="docs/assets/tux_sleep.png" alt="Tux sleeping under a crescent moon on the sofa" width="100%" /><br/>
      <b>Living-Room Comfort & Safety</b><br/>
      • <b>Smart playback recovery</b>: plain error reasons (refused, not found, timeout, format, 1-screen hint), <code>.m3u8</code> ↔ <code>.ts</code> fallback (max 4 tries), 25 s live stall restart, 3 s event debounce, 2-min retry reset<br/>
      • <b>Automatic header EPG</b> (<code>url-tvg</code> / <code>x-tvg-url</code>, 4 MB streaming limit, gzip skipped cleanly)<br/>
      • <b>Loaded guide search</b>: find past/live/upcoming programmes with zero extra downloads (parental-filtered, max 100)<br/>
      • <b>Overscan safe margins</b> (0 / 16 / 28 / 40 px — fullscreen video untouched)<br/>
      • <b>Sleep timer, Night dimmer, Last Channel resume</b><br/>
      • <b>Profiles (up to 4)</b> + <b>Parental PIN</b> (hidden by default, 3-strike 60 s lock)<br/>
      • <b>NASA Photos & Ambient Mode</b> (public-domain imagery, zero keys needed)
    </td>
    <td width="50%" valign="top">
      <img src="docs/assets/tux_builder.png" alt="Tux wearing glasses coding BrighterScript" width="100%" /><br/>
      <b>Under the Hood (BrighterScript)</b><br/>
      • <b>100% BrighterScript (<code>.bs</code>)</b> with namespaces, classes, inheritance, enums, interfaces, constants, <code>??</code>, <code>?.</code>, ternary & template strings<br/>
      • <b>Custom <code>libretv-guard</code> compiler plugin</b> (<code>LTV001</code>–<code>LTV003</code>): enforces render-thread isolation & blocks private playlists at compile time<br/>
      • <b>Tiny footprint</b>: <b>1.1 MB</b> zip, lazy category loading, background search index, capped memory for 512 MB Roku TVs<br/>
      • <b>225 passing unit tests</b> via <code>brs-cli</code> + browser simulator<br/>
      • <b>MIT Open Source</b> — PRs, translations & TV test reports welcome!
    </td>
  </tr>
</table>

---

## Quick Start

```bash
# 1. Regenerate flat 2D OpenSofa icons, splashes & blink frames (macOS Swift)
swift tools/render_flat_opensofa.swift images

# 2. Compile BrighterScript + run libretv-guard plugin + 225 unit tests
./tests/run.sh

# 3. Build public Roku zip (dist/LibreTV.zip, ~1.1 MB, zero private data)
./scripts/package.sh

# 4. Run in the local browser simulator (clickable + mouse scroll + remote)
./scripts/simulator.sh

# 5. Sideload to a Roku TV in Developer Mode
ROKU_IP=192.168.1.50 ./scripts/install.sh
```

> **Honest Hardware Note:** Unit tests and the browser simulator do **not** verify real video decoding, 512 MB RAM limits, `roStreamSocket` file uploads, or Roku Store certification. Before submitting to the Roku Streaming Store, test on a physical 512 MB Roku TV, a `3810X`/`3921X`, and a 4K Roku TV, and run Static Analysis + App Behavior Analysis. See [`docs/ROKU_STORE_CHECKLIST.md`](docs/ROKU_STORE_CHECKLIST.md) and [`docs/LOCAL_SETUP.md`](docs/LOCAL_SETUP.md).

## Optional Phone Companion Worker

Deploy your own instance in ~1 minute on Cloudflare Workers' free tier:

```bash
cd web/pairing-worker
npx wrangler login
npx wrangler kv namespace create PAIR_KV   # paste the id into wrangler.toml
npx wrangler deploy
```

## Contributing & Dedication

OpenSofa is built in the open for anyone who wants a fast, fair, respectful TV player.  
Found a bug? Want to improve translations or test on a real Roku? See [`CONTRIBUTING.md`](CONTRIBUTING.md).

> *I miss my grandma. · Jesus Christ is the Lord.*

## License

[MIT](LICENSE) · M3U catch-up URL conventions inspired by MIT-licensed [ShaGa IPTV Player](https://github.com/shamilganiev/shaga-iptv-player).
