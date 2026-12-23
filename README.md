# LibreTV

**A free, open-source, ad-free M3U & Xtream Codes media player for Roku TVs.**

Built in pure BrightScript + SceneGraph — engineered to run smoothly even on entry-level 450 MB Roku TVs with 300,000+ item playlists, in **English, Português (Brasil), and Español**.

> **Disclaimer (BYOC):** LibreTV is a media player only. It does **not** provide, host, sell, or distribute any TV channels, movies, series, or IPTV subscriptions. Users supply their own legal M3U/M3U8 playlists or Xtream Codes credentials.

---

## Why LibreTV Exists

Most Roku IPTV players charge \$10–\$20, track device MAC addresses through closed servers, and lag on large catalogs. LibreTV exists to give everyone a fast, clean, living-room-grade player completely **free**, **open source (MIT)**, and **private** (zero ads, zero API keys, and optional opt-in anonymous counters that default to **off**).

## Features

- **Trilingual UI (`EN` / `PT-BR` / `ES`)**: Auto-detects your Roku TV's system language, switchable anytime in Settings.
- **Phone Pairing (6-digit code)**: Paste long M3U URLs or Xtream credentials from your phone browser into the TV — powered by a tiny zero-database Cloudflare Worker (`web/pairing-worker/`) that deletes credentials immediately after the TV reads them.
- **Xtream Codes + M3U/M3U8 + Multi-Server Merge**: Combine multiple playlists into one unified guide.
- **TV Guide & EPG**: Automatic on-demand EPG for Xtream servers (list preview + full TimeGrid guide + fullscreen player EPG overlay) and sliced JSON EPG support for M3U lists.
- **Movies & Series**: Detail sheets, optional free user-supplied TMDB enrichment, Continue Watching, and **Auto-Next-Episode** (even when resuming from Home).
- **Instant Global Search**: Background-built catalog index with Roku's native keyboard (supports typing from the Roku mobile app).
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

LibreTV is open source and welcomes contributors — translations, BrightScript improvements, Roku hardware testing, and UI polish. See [`CONTRIBUTING.md`](CONTRIBUTING.md).

## License

[MIT](LICENSE)
