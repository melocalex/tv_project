# OpenSofa — Developer Guide

Build, test, simulate, sideload, and self-host OpenSofa's optional Cloudflare Worker.

## Prerequisites

- **Node.js + npm** (runs `bsc` BrighterScript compiler and `brs-cli` unit tests)
- **Python 3** (packaging scripts, simulator proxy, and upload helper)
- **macOS Swift** (optional — only needed to regenerate flat 2D artwork in `images/` and `docs/assets/`)
- **Cloudflare account + Wrangler** (optional — only needed to self-host the phone pairing Worker)

## Common Commands

```bash
# 1. Compile BrighterScript + run libretv-guard plugin + 225 unit tests
./tests/run.sh

# 2. Run only the BrighterScript compiler & guard plugin
npx bsc --project bsconfig.json

# 3. Build the public Roku package (dist/OpenSofa.zip, no credentials or personal playlists)
./scripts/package.sh

# 4. Open the local browser simulator (mouse click, wheel scroll, drag swipe, remote buttons)
./scripts/simulator.sh

# 5. Sideload onto a Roku TV in Developer Mode (same Wi-Fi)
ROKU_IP=<tv-ip> ./scripts/install.sh

# 6. Tail the BrightScript debug console on port 8085
ROKU_IP=<tv-ip> ./scripts/console.sh
```

> Never commit `config/playlist.json`, personal `playlists/*.m3u` files, credentials, real stream URLs, your TV's IP address, or its serial number. Both `./scripts/package.sh` and `./scripts/package-beta.sh` exclude private playlists and fail if one slips in.

## Regenerating Artwork (Optional, macOS)

OpenSofa uses deterministic flat 2D vector artwork rendered with Swift CoreGraphics:

```bash
# Icons, splashes, intro emblem, and blink frames
swift tools/render_flat_opensofa.swift images

# README illustrations in docs/assets/
swift tools/render_readme_tux.swift docs/assets
```

## Optional: Local LAN Setup (`LOCAL_SETUP`)

By default, `manifest` sets:

```ini
bs_const=LOCAL_SETUP=false
```

To compile in the experimental LAN HTTP setup & `.m3u`/`.m3u8` upload server (port 8090) for a sideloaded build, change it to `LOCAL_SETUP=true` before running `./scripts/package.sh` or `./scripts/install.sh`. Read [`LOCAL_SETUP.md`](LOCAL_SETUP.md) for security limits and open Roku certification questions.

## Optional: Browser Simulator With a Local Playlist

`./scripts/simulator.sh` builds a temporary zip inside `tools/simulator/public/` (git-ignored) and starts a local proxy so CORS does not block API calls or artwork:

```bash
SIM_CONFIG_FILE=/path/to/your/playlist.json ./scripts/simulator.sh
```

`dist/OpenSofa.zip` itself is never modified by `SIM_CONFIG_FILE`.

## Optional: Self-Host the Phone Pairing Worker

The pairing & mobile companion page runs on Cloudflare Workers' free tier with a 5-minute KV namespace:

```bash
cd web/pairing-worker
npx wrangler login
npx wrangler kv namespace create PAIR_KV   # paste the returned id into wrangler.toml
npx wrangler deploy
```

Legacy identifier note: the Worker package name (`libretv-pair`) and URL (`https://libretv-pair.pairing-worker.workers.dev`) keep the original name so existing builds and links continue to work.

## Roku Certification & Real-Device Testing

Unit tests and the browser simulator do **not** verify hardware video decoding, 512 MB RAM pressure, `roStreamSocket` file uploads, or Roku Streaming Store certification.

Before submitting to Roku:
- Test on a **512 MB Roku TV** (or Express), a **`3810X` or `3921X`**, and a **4K Roku TV**.
- Run **Static Analysis** and **App Behavior Analysis** in the Roku Developer Dashboard.
- Track open items in [`ROKU_STORE_CHECKLIST.md`](ROKU_STORE_CHECKLIST.md).
- On a dev Roku TV: port `8085` is the BrightScript console; port `8080` serves `loaded_textures`, `logrendezvous`, and `chanperf` (requires `run_as_process=1` temporarily).
