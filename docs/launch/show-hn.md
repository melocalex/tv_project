# Show HN Draft

> **Community rules (checked 2026-12-23):**
> - Source: https://news.ycombinator.com/showhn.html
> - Must be something people can try out (open-source repo qualifies). Avoid hype/PR phrasing — write plainly as the builder.
> - Prefix title with **`Show HN:`**.
> - Be present in the thread to answer questions. **Never ask friends or communities to upvote.**

## Title
```text
Show HN: OpenSofa – Open-source M3U/Xtream IPTV player for Roku (BrighterScript)
```

## URL
```text
https://github.com/melocalex/tv_project
```

## First Comment
Hi HN — I built OpenSofa, a free, MIT-licensed M3U/M3U8 and Xtream Codes player for Roku TVs written in BrighterScript and SceneGraph.

`[YOUR STORY]`

Up front: this is a **beta** (`v1.0.0-beta.1`), it ships with **no channels or playlists** (bring your own legal streams), and it currently requires **sideloading** via Roku Developer Mode (~10 minutes).

A few technical details that made Roku interesting to target:
- **512 MB RAM ceiling:** Many supported Roku TVs still have 512 MB of RAM. The UI stays at `ui_resolutions=hd`, loads categories lazily into `cachefs:/`, streams header EPG (`url-tvg`/`x-tvg-url`) with a hard 4 MB cap (skipping gzip cleanly), and registers `roAppMemoryMonitor` with a fallback for unsupported models.
- **Compile-time thread guard:** Calling `roUrlTransfer` or `roFileSystem` on SceneGraph's render thread crashes the channel at launch. I wrote a small `bsc` plugin (`tools/bsc-plugin-libretv-guard.js`) that fails the build if `Net.bs` leaks into render-safe modules or if a private playlist slips into the repo.
- **Playback resilience:** Plain error reasons, `.m3u8` ↔ `.ts` format fallback (max 4 attempts), 25-second live stall restart, 3-second error/finished debounce, and VOD resume on retry.
- **Phone pairing without remote typing:** An optional Cloudflare Worker handles 6-digit QR pairing (5-minute KV TTL, deleted on first read). For sideload builds there's also a compile-gated LAN HTTP setup/upload server (`bs_const=LOCAL_SETUP=false` by default).
- **249 unit tests + browser simulator:** `bsc` + `brs-cli` test parsing, M3U catch-up (`shift`/`append`/`default`/`flussonic`), programme search, and HTTP request parsing without needing hardware for every edit. Real-device testing on 512 MB, `3810X`/`3921X`, and 4K Roku TVs is still open before store submission.

Happy to answer questions about BrighterScript, Roku's constraints, or the architecture.

**One question for HN:** If you've shipped apps on constrained TV platforms, what's the trickiest memory or playback edge case you only caught on physical hardware?
