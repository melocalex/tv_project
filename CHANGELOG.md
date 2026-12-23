# Changelog

All notable changes to OpenSofa are documented here.

## [1.0.0-beta.1] — 2026-12-23

First public **Beta** release for sideload testing on Roku TVs. Real-device testing on 512 MB models, `3810X`/`3921X`, and 4K Roku TVs is still pending before Roku Streaming Store submission.

### Added
- **Bring-your-own M3U/M3U8 & Xtream Codes player** with multi-server merging, Live TV, Movies, Series, Music/Radio, Search, and Settings.
- **5-language interface:** English (`en`), Português (Brasil) (`pt`), Español (`es`), Français (`fr`), and Deutsch (`de`) with locale auto-detection.
- **Smart playback recovery:** Plain error messages (refused, not found, no response, unsupported format, 1-screen hint), ordered `.m3u8` ↔ `.ts` format fallback (up to 4 attempts), 25-second live stall restart, 3-second failure debounce, 2-minute retry reset, and VOD resume on retry.
- **TV Guide (EPG) improvements:** Automatic `#EXTM3U` `url-tvg`/`x-tvg-url` parsing (4 MB streaming cap, gzip skipped cleanly), previous guide day when supported, and loaded-guide programme search (past/live/upcoming, parental-filtered, max 100 results).
- **M3U & Xtream catch-up:** Support for `shift`, `append`, `default`, and `flussonic` M3U archive URLs alongside Xtream catch-up.
- **Phone Pairing & Mobile Companion:** 6-digit QR pairing via Cloudflare Worker (5-minute expiry, delete on first read), authenticated mobile browsing and TV playback control, server pre-flight test, and opt-in browser-local saved connection profiles.
- **Optional Local LAN Setup (compile-gated):** `bs_const=LOCAL_SETUP=false` in default builds; when enabled for sideload builds, serves a temporary plain-HTTP form and `.m3u`/`.m3u8` upload server on port 8090 (`docs/LOCAL_SETUP.md`).
- **Living-room features:** Profiles (up to 4), Parental Control PIN (adult categories hidden by default, 3-strike lockout), grid/list views, adaptive metadata filters (year, rating, director), sort & random modes, favorites, category reordering, overscan safe margins, sleep timer, audio-only night dimmer, NASA Photos, and Ambient Mode.
- **BrighterScript architecture:** 100% `.bs` codebase with `Types.bs`, `Models.bs`, `libretv-guard` compiler plugin (`LTV001`–`LTV003`), and 249 `brs-cli` unit tests.
- **OpenSofa rebrand & flat 2D artwork:** Tux-on-a-sofa icons, splashes, blink animation frames, and README illustrations (`docs/assets/`).

### Fixed
- Startup no longer waits for every server in turn: category lists load in parallel with one 8-second limit, an expired playlist copy is used while the new one downloads, and the tabs and Settings become usable after 10 seconds.
- Instant Replay key now rewinds movies and episodes 15 seconds, and reloads the playlist from lists.
- Resume points are kept for more than 15 titles, and Xtream entries no longer repeat the username and password in saved progress.
- Remaining Portuguese labels are translated in all five languages.
- M3U server details show only the host, not the full link.
- Pairing server limits requests per IP address and checks every redirect.
- Removed `InitClientCertificates()`, deprecated since Roku OS 16.
- Increased vertical spacing between the top navigation tab bar and category breadcrumb/action bar so category names no longer crowd the tab pills.
- Renamed build output from `dist/LibreTV.zip` to `dist/OpenSofa.zip` while preserving legacy registry, cache, Keychain, browser storage, and Worker identifiers for existing users.
