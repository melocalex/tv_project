# Contributing to OpenSofa

Thank you for helping make free, open-source TV software better for everyone!

## Project Layout

- `source/` — BrighterScript (`.bs`) modules compiled to `.brs` in `dist/staging/`:
  - `Types.bs` (`LibreTV.Types` enums, interfaces, constants)
  - `Models.bs` (`LibreTV.Models` classes & inheritance: `MediaBase`, `LiveChannel`, `VodItem`, `CompanionState`, `SourceEntry`, `ProfileModel`, `EpgEntry`)
  - `I18n.bs` (all UI strings in 5 languages: `en`, `pt`, `es`, `fr`, `de`)
  - `Store.bs` (registry persistence: favorites, progress, profiles, settings)
  - `Playback.bs` (error classification, format fallback attempts, stall/debounce helpers)
  - `LocalSetup.bs` (HTTP request parsing, code/size validation, HTML UI for optional LAN setup)
  - `M3U.bs`, `Xmltv.bs`, `Xtream.bs`, `Settings.bs`, `Text.bs`, `Tmdb.bs`
  - `Net.bs` (Task-thread only — never import into `MainScene*.bs` or render-safe modules)
  - `main.bs` (global `Main()`, launch args, `roInput`, `roAppMemoryMonitor`)
- `components/` — SceneGraph `.xml` and `.bs` components (no manual `<script>` tags; `bsc` auto-imports them):
  - `MainScene.bs` + 8 feature modules (`Browse`, `Epg`, `Extras`, `Nav`, `Player`, `Search`, `Servers`, `Vod`)
  - Tasks: `PlaylistTask`, `CategoryTask`, `EpgTask`, `SearchTask`, `PairingTask`, `RemoteTask`, `LocalSetupTask`, `AnalyticsTask`, `PhotoTask`, `AmbientTask`
  - UI items & modes: `ChannelItem`, `ChannelListItem`, `NavItem`, `TabItem`, `ActionItem`, `LetterItem`, `ServerItem`, `SettingsItem`, `TypeCard`, `NowPlaying`, `PhotoMode`, `AmbientMode`
- `tools/` — `render_flat_opensofa.swift`, `render_readme_tux.swift`, `gen_images.py`, `bsc-plugin-libretv-guard.js`, and `simulator/`
- `web/pairing-worker/` — Cloudflare Worker for 6-digit phone pairing & mobile companion (legacy Worker name `libretv-pair`)
- `tests/` — BrighterScript compiler checks, `libretv-guard` plugin (`LTV001`–`LTV003`), and `brs-cli` unit tests

## BrighterScript & Roku Rules

1. **No external dependencies or bundled API keys** — OpenSofa stays clean, self-contained, and privacy-respecting.
2. **Read `AGENTS.md` before editing** — it documents BrighterScript rules, SceneGraph threading, memory limits, and Roku certification rules.
3. **Avoid BrightScript reserved words** as variable names: `pos`, `step`, `run`, `tab`, `dim`, `right`, `box`.
4. **Never use `Str()` on large integers/epochs** — always use `.ToStr()`.
5. **Never import `Net.bs` in `MainScene*.bs` or render-safe `source/` modules** — `libretv-guard` enforces this at compile time.
6. **Respect the 16 KB `roRegistry` limit** — use `compactEntry()` and `storeWriteTrimmed()` when saving lists.
7. **Keep all UI strings in `source/I18n.bs`** across all 5 languages (`en`, `pt`, `es`, `fr`, `de`).
8. **Keep legacy storage identifiers intact** (`roRegistrySection("LibreTV")`, `meloplayer-` cache prefixes, `meloplayer-tv` / `meloplayer-pkg-key` Keychain items, `libretv_*` browser storage keys, and `libretv-pair` Worker URL) so updates never lose user data.

## Before Opening a Pull Request

Run the full check suite:

```bash
./tests/run.sh
```

Ensure `npx bsc` reports **0 errors** and all `brs-cli` unit tests pass. Never commit `config/playlist.json`, personal `playlists/*.m3u` files, credentials, or real stream URLs.
