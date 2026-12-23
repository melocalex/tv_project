# OpenSofa

**A free, open-source, ad-free M3U & Xtream Codes media player for Roku TVs.**

Built in BrighterScript + SceneGraph — engineered to run smoothly even on entry-level 512 MB Roku TVs with large playlists, in **English, Português (Brasil), Español, Français, and Deutsch**.

> **Disclaimer (BYOC):** OpenSofa is a media player only. It does **not** provide, host, sell, or distribute any TV channels, movies, series, or IPTV subscriptions. Users supply their own legal M3U/M3U8 playlists or Xtream Codes credentials.

---

## Why OpenSofa Exists

Most Roku IPTV players charge \$10–\$20, track device MAC addresses through closed servers, and lag on large catalogs. OpenSofa exists to give everyone a fast, clean, living-room-grade player completely **free**, **open source (MIT)**, and **private** (zero ads, zero API keys, and optional opt-in anonymous counters that default to **off**).

## Features

- **5-Language UI (`EN` / `PT-BR` / `ES` / `FR` / `DE`)**: Auto-detects your Roku TV's system language, switchable anytime in Settings.
- **Phone Pairing (6-digit code)**: Paste long M3U URLs or Xtream credentials from your phone browser into the TV — powered by a tiny Cloudflare Worker (`web/pairing-worker/`) that deletes credentials immediately after the TV reads them.
- **Local Phone Setup (Sideloaded Builds, Optional)**: Behind `bs_const=LOCAL_SETUP=false` in `manifest` — see [`docs/LOCAL_SETUP.md`](docs/LOCAL_SETUP.md) for the temporary LAN HTTP setup and `.m3u`/`.m3u8` upload server (trusted home network only).
- **Xtream Codes + M3U/M3U8 + Multi-Server Merge**: Combine multiple playlists into one unified guide.
- **Playback Recovery & Explained Errors**: Localized error explanations (refused, not found, no response, unsupported format, 1-screen account hint), ordered format fallback (`.m3u8` ↔ `.ts` for live Xtream, format-only fallback otherwise, max 4 attempts), and live stall detection (25 s buffering, 3 s event debounce, retry reset only after 2 min of continuous playback).
- **TV Guide, Header EPG & Catch-up**: Automatic on-demand EPG for Xtream servers, sliced JSON/XMLTV EPG for M3U lists (reads `url-tvg`/`x-tvg-url` from `#EXTM3U` with a 4 MB streaming limit and gzip rejection), **M3U catch-up** (`shift`, `append`, `default`, `flussonic`) alongside Xtream catch-up, and an optional **previous day** guide toggle when archive data is available.
- **Movies & Series**: Detail sheets, optional free user-supplied TMDB enrichment, Continue Watching, and **Auto-Next-Episode** (even when resuming from Home).
- **Global Search + Loaded Guide Search**: Background-built catalog index plus search over already-loaded guide programmes (past/live/upcoming, parental-filtered, up to 100 results) with Roku's native keyboard.
- **Screen Margins (Overscan)**: Optional fixed UI safe margins (0 / 16 / 28 / 40 px) in Settings that leave fullscreen video uncropped.
- **Music & Night Screen Dimmer**: Dedicated Music/Radio tab + burn-in-safe pure-black screen dimmer with drifting clock.
- **Sleep Timer, Last-Channel Resume & "Surprise Me"**: 15/30/60/90-min sleep timer, optional auto-open on last watched channel, and random unwatched title picker.
- **Parental Control (Hidden by Default)**: Adult/restricted categories are hidden by default behind a hashed PIN with 3-strike 60-second lockout, customizable keywords, and safe reset.
- **NASA Photos & Ambient Mode**: Built-in public-domain space photography & calm quote gallery — zero API keys required.

## Quick Start (Development & Testing)

```bash
# 1. Generate icons & UI assets (no external deps)
python3 tools/gen_images.py images

# 2. Run static validation + unit tests
./tests/run.sh

# 3. Package zip
./scripts/package.sh

# 4. Run locally in browser simulator (brs-engine)
./scripts/simulator.sh

# 5. Sideload to a local Roku TV in Developer Mode
ROKU_IP=192.168.1.50 ./scripts/install.sh
```

## Phone Pairing Worker (Optional Self-Hosting)

See [`web/pairing-worker/`](web/pairing-worker/worker.js) — deploys in 1 minute on Cloudflare Workers free tier (100,000 requests/day):

```bash
cd web/pairing-worker
npx wrangler kv namespace create PAIR_KV
# paste namespace id into wrangler.toml
npx wrangler deploy
```

## Contributing

OpenSofa is open source and welcomes contributors — translations, BrightScript improvements, Roku hardware testing, and UI polish. See [`CONTRIBUTING.md`](CONTRIBUTING.md).

## License

[MIT](LICENSE)
