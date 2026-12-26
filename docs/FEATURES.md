# OpenSofa — Full Feature List

OpenSofa is a free, open-source, bring-your-own-playlist (BYOC) **M3U/M3U8 & Xtream Codes** media player for Roku TVs, written in **BrighterScript + SceneGraph**.

> **BYOC Notice:** OpenSofa includes no TV channels, movies, series, or subscriptions. Bring your own legal playlist or Xtream Codes account.

---

<p align="center">
  <img src="assets/tux_popcorn.png" alt="Tux eating popcorn on the sofa" width="420" />
</p>

## Live TV, Movies, Series & Music

- **Multi-server support:** Combine multiple M3U/M3U8 playlists and Xtream Codes accounts in one unified browsing experience.
- **Dedicated sections:** Home, Live TV, Movies, Series, Music / Radio, Search, and Settings.
- **Grid & List views:** Switch between poster grid and detailed list view with synopsis, year, rating, genre, cast, and director filters (shown only when the provider supplies metadata).
- **Sorting & Random:** Sort by A–Z, Z–A, newest added, year, or rating. Includes shuffle and "Surprise Me (Random)" playback.
- **Continue Watching & Auto-Next-Episode:** Saves playback position locally and queues the next episode automatically.
- **Favorites & Category Ordering:** Favorite channels, movies, series, and episodes; reorder or hide categories from the `*` options menu.
- **Optional TMDB metadata:** Enter your own free TMDB API read token in Settings to enrich movie and series artwork/synopses. No API keys are bundled.
- **Audio-only Music / Radio mode:** Dedicated Music tab with a pure-black night dimmer that moves the clock every 60 seconds to help prevent screen burn-in.
- **Catch-up (archive playback):**
  - Supports Xtream catch-up and M3U catch-up (`shift`, `append`, `default`, `flussonic`, reading `catchup`, `catchup-type`, `catchup-source`, `catchup-days`, `tvg-rec` from channel or `#EXTM3U` header).
  - Previous guide day row appears when the channel has an archive and the source provides it.

## TV Guide (EPG) & Search

- **Automatic header EPG:** Reads `url-tvg` and `x-tvg-url` from the `#EXTM3U` header (single or double quotes; comma, semicolon, or space-separated; first valid HTTP/HTTPS link). User-entered EPG URL always wins.
- **Safe streaming limits for 512 MB TVs:** Header XMLTV downloads stop at 4 MB during streaming and skip gzip payloads cleanly with a short message.
- **Loaded-guide programme search:** Searches already-loaded EPG programmes alongside channels, movies, and series — zero extra downloads. Marks results as past, live, or upcoming (up to 100 results). Locked parental categories are excluded.

---

<p align="center">
  <img src="assets/tux_phone.png" alt="Tux casting from a phone" width="420" />
</p>

## Phone Pairing & Mobile Companion

- **6-digit QR Pairing (Cloudflare Worker):** Scan the QR code or type the 6-character code on your phone to send M3U or Xtream credentials without typing long URLs on the TV remote.
  - Temporary payloads expire in **5 minutes** and are **deleted immediately on first read** by the TV.
  - Optional pre-flight server test and opt-in browser-local saved connection profile (remember/forget controls).
- **Mobile-first Companion Browser:** Once paired with an authenticated short-lived session (`X-Companion-Token`), browse Movies, Series, Live TV, and Music, switch profiles, sort/shuffle, and send playback commands to the TV.
- **Optional Local LAN HTTP Setup (Sideload Builds Only):** Compiled out of default/store builds via `bs_const=LOCAL_SETUP=false`. When enabled for sideload builds, serves a temporary plain-HTTP setup & `.m3u`/`.m3u8` upload page (up to 100 MB, 6-digit code, 5-attempt lockout, 5-min expiry). See [`LOCAL_SETUP.md`](LOCAL_SETUP.md).

---

<p align="center">
  <img src="assets/tux_sleep.png" alt="Tux sleeping under a crescent moon" width="420" />
</p>

## Playback Resilience & Living-Room Comfort

- **Clear error explanations:** Translates playback failures into plain messages (connection refused, not found, no response, unsupported format) with a 1-screen account hint.
- **Smart format fallback:** Tries ordered `{ url, streamFormat }` attempts without duplicates (`.m3u8` ↔ `.ts` for live Xtream URLs, declared format changes for others, max 4 attempts per channel, remembers working format for the session).
- **Live stall recovery:** Restarts live channels that stall in buffering for more than 25 seconds. Debounces `error` + `finished` events within 3 seconds as one failure. Resets retry counters only after 2 minutes of continuous playback.
- **VOD resume on retry:** Retries keep the current playback position for movies and episodes instead of restarting from zero.
- **Captions & Remote behavior:** Supports Off, On, On instant replay, and On mute (Roku TVs); Instant Replay rewinds 15 s in VOD; leaves `*` to Roku during fullscreen video unless an app overlay is open.
- **Overscan safe margins:** Configurable fixed UI margins (0 / 16 / 28 / 40 px, off by default). Fullscreen video is untouched.
- **Sleep timer, Last Channel resume & Profiles:** Up to 4 user profiles and optional auto-resume of the last channel (respects `roDeviceInfo.isAutoPlayEnabled()`).
- **Parental Control PIN:** Adult/restricted categories are hidden by default behind a PIN with a 3-strike 60-second lockout.
- **5 languages:** English (`en`), Português (Brasil) (`pt`), Español (`es`), Français (`fr`), and Deutsch (`de`) — auto-detects Roku locale and can be changed in Settings.
- **Photos & Ambient Mode:** Optional public-domain NASA Images and Wikimedia Commons slideshows (no API keys required; status under Roku Store rule 4.5 is still unconfirmed).
- **Privacy defaults:** Anonymous aggregate counters are **off by default** (opt-in only in Settings). See [`PRIVACY_POLICY.md`](PRIVACY_POLICY.md).

---

<p align="center">
  <img src="assets/tux_builder.png" alt="Tux coding BrighterScript" width="420" />
</p>

## Engineering & Performance

- **BrighterScript (`.bs`) + SceneGraph:** Namespaces, classes, inheritance, enums, interfaces, constants, null coalescing (`??`), optional chaining (`?.`), ternary expressions, and template strings.
- **Custom compiler plugin (`libretv-guard`):** Enforces render-thread isolation (`LTV001`/`LTV002`, preventing `Net.bs` imports in render-safe code) and checks for accidental private playlists (`LTV003`).
- **Low-memory tuning:** `ui_resolutions=hd`, lazy category loading, disk caching in `cachefs:/`, background search index, and `roAppMemoryMonitor` registration (with fallback for older OS/models).
- **Unit tested:** 249 `brs-cli` unit tests covering parsing, URL building, error classification, format fallback, EPG headers, M3U catch-up, programme search, and local HTTP setup parsing.
