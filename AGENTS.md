# OpenSofa: rules for coding agents

OpenSofa is a free, bring-your-own-playlist M3U/Xtream player for Roku, written in BrighterScript (`.bs`, compiled to BrightScript `.brs`) and SceneGraph.
Goal: pass Roku Streaming Store certification and run well on most Roku TVs, including 512 MB models.

Roku facts below were checked on 2026-12-23. Roku changes its rules, so read the source again before relying on a number or date.

## Working rules

- Run `git status` first. Another agent may be editing this checkout. Never discard, stash or commit changes you did not make.
- Only one agent edits `components/MainScene.*` at a time.
- Keep changes small. Do not mix moving code with changing behavior.
- Refer to functions by name. Line numbers here change often.
- Run `./tests/run.sh` (which runs `npx bsc` + `libretv-guard` plugin + `brs-cli` unit tests) after each change.
- Never edit compiled output under `dist/staging/` or `dist/test-staging/`.
- Ask before installing on the TV, deploying, pushing or submitting to Roku.
- The simulator does not prove performance, memory use, video playback or certification. Say what was not tested on a device.

## Project map

| Path | Purpose |
|---|---|
| `source/main.bs` | Main thread, launch arguments, `roInput` events (global `Main`) |
| `source/Types.bs` | Shared `LibreTV.Types` enums, interfaces and constants |
| `source/Models.bs` | Shared `LibreTV.Models` classes and inheritance (`MediaBase`, `LiveChannel`, `VodItem`, `CompanionState`) |
| `components/MainScene.*` | UI, navigation and playback (`MainScene.bs` + 8 feature modules) |
| `components/*Task.*` | Network, file and parsing work |
| `source/I18n.bs` | All UI text in `en`, `pt`, `es`, `fr` and `de` |
| `source/Store.bs` | Registry: favorites, progress, profiles and settings (`LibreTV.Store`) |
| `source/Net.bs` | Network and file helpers, for Task threads only (`LibreTV.Net`) |
| `tools/bsc-plugin-libretv-guard.js` | Custom `bsc` compiler plugin enforcing render-thread isolation (`LTV001`/`LTV002`) |
| `bsconfig.json` / `bsconfig.test.json` | BrighterScript compiler config (`dist/staging`, `autoImportComponentScript: true`) |
| `web/pairing-worker/` | Phone pairing, QR PNG, server check, authenticated companion & analytics Worker |
| `docs/ROKU_STORE_CHECKLIST.md` | Submission checklist |

## BrighterScript rules

- Write all app and test code in `.bs`. BrighterScript compiles to BrightScript (`.brs`); it is not TypeScript or VB.NET — do not invent syntax or APIs.
- Put shared functions, classes, enums, interfaces and constants in `namespace LibreTV.<Module>`.
- Use `import "pkg:/source/<File>.bs"` in `.bs` files; do not add manual `<script>` tags to component `.xml` files (`bsc` generates them automatically during build).
- Type all function parameters and return values. Check for `invalid` before using node or API results.
- Never import `Net.bs` in `MainScene*.bs` or any render-safe `source/` module. `roUrlTransfer` and `roFileSystem` do not work on the render thread — `tools/bsc-plugin-libretv-guard.js` fails `npx bsc` with `LTV001`/`LTV002` if violated.
- Unsure about syntax? Check `https://github.com/rokucommunity/brighterscript/tree/master/docs` and `https://developer.roku.com/docs`.

## BrightScript & SceneGraph runtime rules

- Never load `Net.brs` in `MainScene.xml`. `roUrlTransfer` and `roFileSystem` do not work on the render thread.
- Keep render-thread work under 16 ms per frame. Do network, file and large parsing work in a Task.
- Every access to a render-owned node from a Task is a rendezvous. Build a detached `ContentNode` tree in the Task and hand it over once.
- Do not pass large associative arrays through node fields. They are copied.
- Do not use `pos`, `step`, `run`, `tab`, `dim`, `right` or `box` as variable names.
- Use `.ToStr()`, not `Str()`, for large integers and timestamps.
- Set `loadWidth` and `loadHeight` on remote artwork. Texture memory depends on pixel size, not file size.
- Treat `cachefs:/` as temporary: the OS can delete it at any time.
- Keep registry data under 16 KB, the project's limit. Roku's documented maximum is 32 KB compressed, shared by all apps under one developer ID.
- Put every visible string in `source/I18n.bs`, in all five languages (`en`, `pt`, `es`, `fr`, `de`).

## Roku certification rules that affect this app

| Rule | Requirement |
|---|---|
| 2.2 | No sign-up, sign-in or activation through external web pages or other devices |
| 2.4, 5.3 | No launching or deep linking into other apps |
| 3.1 | Works on every device that receives the current Roku OS |
| 3.2 | Home fully rendered within 15 s; fire `AppLaunchComplete` |
| 3.3 | Screen changes within 3 s |
| 3.4 | Loading indicator for waits over 3 s; respond within 10 s |
| 3.5 | Respond to remote keys within 250 ms |
| 3.6 | Playback starts within 8 s |
| 3.7 | Package is 4 MB or less |
| 4.1 | Updates keep saved data and do not require signing in again |
| 4.4 | `*` belongs to Roku during video, unless app UI is showing over the video |
| 4.5 | No in-app screensaver, and nothing that blocks the system screensaver |
| 4.6 | Back returns to the previous screen; on Home it exits, with at most one confirmation |
| 4.7 | Thumbnails during trick play for VOD over 15 minutes |
| 4.8 | Follow system caption settings: On, Off, On instant replay, On mute (TVs). Follow the autoplay policy |
| 4.9 | Instant Replay rewinds 10 to 25 s |
| 4.10 | Bookmark VOD over 15 minutes and keep it for at least 30 days |
| 4.12 | Voice keyboards for email, PIN and password entry. Do not use the old `KeyboardDialog` |
| 5.1 | Deep links for all media types. Invalid IDs open Home. No resume/start-over dialog |
| 5.2 | Direct to Play and `roInputEvent` support |
| 6.1 | Raise the version for every submitted build |
| 6.4 | Valid HD and FHD splash screens; no transparent artwork |

Rules 3.2 to 3.6 are measured on the Streaming Stick+ (`3810X`) or Premiere+ (`3921X`).

**Required since October 1, 2026.** Roku's docs say Static Analysis reports these as errors that block publishing:

- `rsg_version=1.3` in `manifest`, with the minimum firmware version set to 15.1.0 or later
- Registration for the `roAppMemoryMonitor` APIs. `Liberty`, `Austin`, `Mustang` and `Littlefield` models do not support them, so check for `invalid`.

**Autoplay:** check `roDeviceInfo.isAutoPlayEnabled()`. When it is false, do not start previews or the last channel automatically.

**Beacons:** also fire `AppDialogInitiate` and `AppDialogComplete` around any interactive dialog shown before Home, and `EPGLaunchInitiate` and `EPGLaunchComplete` for the Guide.

**Deep links:** `movie`, `episode`, `series`, `shortFormVideo`, `tvSpecial`, `livefeed`, `sportsevent`; `season` is optional. Live content is `livefeed`, not `live`.

### Questions only Roku can answer

Do not guess. Record Roku's answer in `docs/ROKU_STORE_CHECKLIST.md`.

- Does phone pairing for playlist credentials break rule 2.2?
- How do rules 5.1 and 5.2 apply when the app has no catalog of its own?
- How does rule 4.7 apply to user-supplied streams without thumbnails?
- Are Ambient and Photos modes allowed under rule 4.5?

## Hardware

- Many supported models have 512 MB of RAM and a 720p UI, including the 2025 Roku TV `T100X`. Keep `ui_resolutions=hd`.
- Roku closes apps that use too much memory. Load indexes, EPG and artwork only when needed, and limit what stays in memory.
- Before release, test a 512 MB model, a `3810X` or `3921X`, and a 4K Roku TV.

## Privacy and content

- Never commit, log or package credentials, personal playlists or full stream URLs. Xtream URLs contain the username and password.
- `playlists/amostra.m3u` and `config/playlist.json` are git-ignored personal files. Treat them as private. Check the contents of every package before sharing it.
- The app ships without channels. Demo and review content must be licensed for that use.
- `docs/PRIVACY_POLICY.md` must match what the app and the pairing server really do.

## Commands

```bash
npx bsc --project bsconfig.json   # compile .bs -> dist/staging + run libretv-guard plugin
./tests/run.sh                    # compile, plugin check, and brs-cli unit tests
./scripts/simulator.sh            # browser simulator (packages from dist/staging)
./scripts/package.sh              # compiles and writes dist/OpenSofa.zip
```

`scripts/install.sh` and `scripts/package-beta.sh` control a real TV. Ask first.

On a development device: port 8085 is the BrightScript console; port 8080 accepts `loaded_textures`, `logrendezvous` and `chanperf` (needs `run_as_process=1`).

## Where to find Roku docs

1. Context7, library ID `/rokudev/dev-doc`.
2. Roku's docs source, readable without a browser. Add a path below to this base:
   `https://raw.githubusercontent.com/rokudev/dev-doc/v2.0/docs/`
3. The website, <https://developer.roku.com/dev/docs/certification>. It may refuse automated requests.

| Topic | Path |
|---|---|
| Certification rules | `DEVELOPER/certification-overview/certification.md` |
| Static Analysis checks and dates | `DEVELOPER/dev-tools/static-analysis-tool/index.md` |
| App Behavior Analysis | `DEVELOPER/certification-overview/cert-tests/channel-behavior-analysis-tool.md` |
| Publishing | `DEVELOPER/publishing/channel-publishing-guide.md` |
| Manifest | `DEVELOPER/getting-started/architecture/channel-manifest.md` |
| Deep linking | `DEVELOPER/discovery/implementing-deep-linking.md` |
| Direct to Play | `DEVELOPER/discovery/direct-to-play.md` |
| On-device sign-in | `DEVELOPER/authentication/on-device-authentication.md` |
| Screensavers | `DEVELOPER/media-playback/screensavers.md` |
| Autoplay | `DEVELOPER/media-playback/autoplay.md` |
| Captions | `DEVELOPER/media-playback/closed-caption.md` |
| Bookmarks | `DEVELOPER/media-playback/bookmarking.md` |
| Trick play | `DEVELOPER/media-playback/trick-mode/index.md` |
| Remote buttons | `DEVELOPER/design/remote-control-buttons.md` |
| Launch time and beacons | `DEVELOPER/performance-guide/measuring-channel-performance.md` |
| Memory | `DEVELOPER/performance-guide/memory-management.md` |
| Memory monitor | `REFERENCES/brightscript/interfaces/ifappmemorymonitor.md` |
| Optimization | `DEVELOPER/performance-guide/optimization-techniques.md` |
| Threads | `DEVELOPER/core-concepts/threads.md` |
| Observers and `rsg_version` | `DEVELOPER/core-concepts/handling-application-events.md` |
| Passing data between threads | `DEVELOPER/performance-guide/data-transfer-apis.md` |
| Storage | `DEVELOPER/getting-started/architecture/file-system.md` |
| Video node | `REFERENCES/scenegraph/media-playback-nodes/video.md` |
| Stream metadata | `DEVELOPER/getting-started/architecture/content-metadata.md` |
| Media formats | `SPECIFICATIONS/media/index.md` |
| Device models | `SPECIFICATIONS/hardware.md` |
| Deprecated APIs | `REFERENCES/deprecated-apis.md` |
