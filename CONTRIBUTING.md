# Contributing to LibreTV

Thank you for helping make free, open-source TV software better for everyone!

## Project Layout

- `source/` — Pure BrightScript modules (`I18n.brs`, `Store.brs`, `M3U.brs`, `Xtream.brs`, `Net.brs`, `Settings.brs`, `Text.brs`, `Tmdb.brs`, `main.brs`)
- `components/` — SceneGraph XML & BrightScript components (`MainScene`, `NowPlaying`, `PairingTask`, `PlaylistTask`, `CategoryTask`, `EpgTask`, `SearchTask`, `PhotoMode`, `AmbientMode`)
- `tools/gen_images.py` — Zero-dependency PNG asset generator
- `web/pairing-worker/` — Free Cloudflare Worker for 6-digit phone pairing
- `tests/` — Automated BrighterScript static checks + `brs-cli` unit tests

## BrightScript Rules (Measured on Real Roku Hardware)

1. **No external dependencies or bundled API keys** — LibreTV must stay clean, self-contained, and privacy-respecting.
2. **Avoid BrightScript reserved words** as variable names: `pos`, `step`, `run`, `tab`, `dim`, `right`, `box`.
3. **Never use `Str()` on large integers/epochs** — Roku's `Str()` converts to 32-bit float; always use `.ToStr()`.
4. **Never attach `Net.brs` to `MainScene.xml`** — `roFileSystem` / `roUrlTransfer` only work on Task/main threads.
5. **Respect Roku's 16 KB `roRegistry` cap** — use `compactEntry()` and `storeWriteTrimmed()` when saving lists.
6. **Keep all UI strings in `source/I18n.brs`** with complete `en`, `pt`, and `es` translations.

## Before Opening a Pull Request

Run the full check suite:

```bash
./tests/run.sh
```

Ensure `brighterscript` reports **0 errors** and all unit tests pass.
