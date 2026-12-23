# Reddit Drafts (Unique Post Per Community)

Do **not** cross-post identical text across subreddits. Space posts out one community at a time, engage honestly as the developer, and never ask for upvotes or use extra accounts.

---

## 1. r/Roku (check sidebar first — consider r/RokuDevelopers instead)

> **Community rules (checked 2026-12-23):**
> - r/Roku strictly restricts standalone app promotion / advertising and often removes promo posts.
> - **r/RokuDevelopers** explicitly welcomes developer showcases and beta tester calls. Check r/Roku's current sidebar rules before posting; if promo is disallowed, post only in **r/RokuDevelopers** instead.
> - Links: https://www.reddit.com/r/Roku/ · https://www.reddit.com/r/RokuDevelopers/

### Draft (tailored for r/RokuDevelopers)
**Title:** `[Beta] Built an open-source M3U/Xtream player for Roku in BrighterScript — looking for 512 MB TV testers`

**Body:**
Hi all — I'm the developer of **OpenSofa**, a free, open-source (MIT) media player for Roku built with BrighterScript and SceneGraph.

`[YOUR STORY]`

Important up front:
- It is a **beta** (`v1.0.0-beta.1`).
- It includes **no channels, movies, or playlists** — it's bring-your-own legal M3U/M3U8 or Xtream Codes only.
- It is **not in the Roku Store yet** — right now it must be sideloaded via Developer Mode.

What I'd love feedback on is mostly Roku engineering and real-device behavior:
- `rsg_version=1.3` and `roAppMemoryMonitor` behavior on 512 MB Roku TVs
- Custom `bsc` compiler plugin (`libretv-guard`) that catches accidental `Net.bs` imports on the render thread
- Smart format fallback (`.m3u8` ↔ `.ts`) and a 25 s live stall restart guard
- Optional compile-gated LAN HTTP setup (`LOCAL_SETUP=false` by default) and Cloudflare Worker QR pairing

Repo & install steps: https://github.com/melocalex/tv_project

**Question:** If you have a 512 MB Roku TV or Streaming Stick+, does memory stay stable after browsing a large playlist for 10+ minutes (or did anything crash on `rsg_version=1.3`)?

---

## 2. r/IPTV

> **Community rules:** **Rules not checked verbatim** (verify r/IPTV's current sidebar before posting).
> General note checked 2026-12-23: IPTV subreddits strictly ban promoting IPTV subscriptions, reseller panels, or copyrighted streams — never mention providers or where to get playlists. Only post if the subreddit currently allows open-source, bring-your-own-player announcements.

**Title:** `I built a free, open-source Roku player for your own M3U/Xtream lists (beta, sideload)`

**Body:**
I'm the developer of **OpenSofa**, a free, MIT-licensed IPTV player for Roku TVs.

`[YOUR STORY]`

A few clear caveats before you click:
- **No channels or playlists included** — bring your own legal M3U/M3U8 or Xtream Codes login. Please don't ask for or share providers in this thread.
- **Beta release (`v1.0.0-beta.1`)** — hardware testing on older Roku models is still ongoing.
- **Sideload required** (Developer Mode, ~10 minutes) because it's not in the Roku Store yet.

Main things built in:
- Live TV, Movies, Series, and Music/Radio tab (with night dimmer)
- Automatic `#EXTM3U` `url-tvg` / `x-tvg-url` EPG loading (4 MB safety cap)
- M3U & Xtream catch-up (`shift`, `append`, `default`, `flussonic`)
- Loaded-guide programme search (past / live / upcoming)
- 6-digit QR phone pairing so you don't have to type URLs with the TV remote
- 5 languages: EN, PT-BR, ES, FR, DE

GitHub: https://github.com/melocalex/tv_project

**Question:** What's the one Roku-specific playback issue (format, EPG size, or remote behavior) that makes you stop using a player?

---

## 3. r/selfhosted

> **Community rules (checked 2026-12-23):**
> - Source: https://www.reddit.com/r/selfhosted/
> - Strict self-promotion limits (90/10 community participation rule).
> - Projects should be documented and ready to use; **repositories younger than 3 months cannot submit standalone showcase posts** — wait until the repo meets the age requirement or post inside the subreddit's New Project Megathread if active. Verify current rules right before posting.

**Title:** `OpenSofa — self-hostable pairing Worker + open-source Roku player for your own M3U/Xtream streams (beta)`

**Body:**
I'm the developer of **OpenSofa**, a free MIT-licensed Roku player written in BrighterScript. It includes a small optional Cloudflare Worker you can self-host for 6-digit QR phone pairing (plus a compile-gated LAN HTTP upload option for sideload builds).

`[YOUR STORY]`

Transparency notes:
- **Beta (`v1.0.0-beta.1`)**, sideload-only via Roku Developer Mode for now.
- **No channels or media bundled** — built strictly for your own legal M3U/M3U8 playlists (e.g., personal home streams/HDHomeRun M3U) or Xtream endpoints.
- Pairing payloads expire in **5 minutes** and are deleted on first read; anonymous analytics are **off by default**.

Repo, architecture & self-hosting guide: https://github.com/melocalex/tv_project

**Question:** For anyone who dislikes cloud relay Workers even with 5-minute TTLs, would you actually prefer enabling the local LAN HTTP setup server (`LOCAL_SETUP=true`) directly on the TV?
