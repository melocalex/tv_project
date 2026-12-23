# Prompt: prepare LibreTV for the Roku Store

Start this only after the `MainScene.brs` split is finished and committed.

```text
Prepare LibreTV for Roku Store certification and for 512 MB Roku TVs.

Read AGENTS.md first. Read the linked Roku doc before changing anything it covers.

HOW TO WORK
- If git status shows uncommitted work other than AGENTS.md and
  docs/ROKU_FIX_PROMPT.md, or another agent is editing, stop and tell me.
- Create the branch fix/roku-certification.
- These findings come from reading the code, not from running it. Confirm each
  one first. If it is wrong or already fixed, skip it and say so.
- Fix one item at a time. Add a test where tests/run.sh can cover it. Run
  ./tests/run.sh, then commit that item alone.
- Find code by function name. Do not refactor or add features.
- Existing users must keep their servers, favorites, progress and settings.
- Do not push, deploy, install on a TV or submit anything without asking me.

ASK ME BEFORE PHASE 1
Give a recommendation for each, then wait for my answers:
1. Turn phone pairing off in the store version? Rule 2.2 may forbid it.
2. Remove Ambient and Photos modes from the store version? Rule 4.5 may forbid them.
3. Turn analytics off by default, or remove it?
4. Which licensed streams can be used for the demo and Roku's reviewers?
Also draft one short message to Roku with the open questions in AGENTS.md. Do not send it.

PHASE 1: STORE BLOCKERS
1. Manifest: add rsg_version=1.3. This setting controls how observer callbacks run,
   and MainScene depends on many of them. Read the application events and data
   transfer docs first, commit it alone, and do not call it done until I have tested
   it on a TV. Remind me to set the minimum firmware to 15.1.0 or later.
2. Memory monitor: register roAppMemoryMonitor in source/main.brs and pass warnings
   to the scene. On a warning, free the search index, old EPG data and content that
   is not on screen. Handle devices where the object is invalid.
3. Private data: package-beta.sh does not exclude playlists/amostra.m3u, but
   package.sh does. Exclude it in both, and make both fail if a private playlist
   gets in. Do not print the file's contents.
4. Screensaver: remove keepAwake() and its hidden looping video. Apply my answer
   about Ambient and Photos modes.
5. Launch: show Home from cached categories, then refresh in the background.
   onPlaylistStatus must also show a usable error screen and fire AppLaunchComplete
   when every server fails. Fire it once, only when the screen is usable. Add the
   AppDialog beacons where they apply, and the EPGLaunch beacons around openGuide().
   Shorten the 2.5 second intro: it counts toward the 15 second limit.
6. Autoplay: when isAutoPlayEnabled() is false, do not start the live preview or
   autoStartLastChannel().
7. Deep links: handleDeepLink() plays the demo for any contentId and ignores
   mediaType. Validate both. Open Home with a short message when either is invalid.
   Known movies and episodes resume without a dialog. Handle links that arrive
   before loading ends and while the app is running. Use livefeed, not live, and
   correct the checklist. Do not build a catalog until Roku answers.
8. Remote during full-screen video:
   - Instant Replay calls lastChannel(). It must rewind 10 to 25 seconds in movies
     and episodes. Tell me what you propose for live streams that cannot rewind.
   - Leave the * key to Roku unless app UI is showing over the video.
   - Check that Back on Home exits, with at most one confirmation.
9. Captions: openSubtitleChoice() only offers Off and tracks. Support Off, On, On
   instant replay, and On mute on Roku TVs, and respect the system setting.
10. Pairing and analytics: apply my answers. defaultPairServer() points to
    https://libretv-pair.workers.dev, and nobody has confirmed that I control that
    address. Playlist credentials and analytics would go there. Ask me to confirm it.
    Until I do, the store version must not contact it. The Worker config also has a
    placeholder KV ID, so it cannot be deployed as it is. The app must work fully
    without the server.
11. Privacy policy: make it match the real behavior, including the pairing data kept
    on the server for up to 5 minutes. Correct any claim in README.md and
    docs/ROKU_STORE_CHECKLIST.md that is not true, such as "zero telemetry".

PHASE 2: PLAYBACK AND DATA BUGS
12. onRetryTimer() calls playCurrent(false) without a position, so a movie restarts
    at zero after a network error. Resume at the last good position, and never
    overwrite saved progress with zero. Also check saveProgress(): Store.brs limits
    how many titles keep progress, but rule 4.10 requires 30 days. Propose a fix that
    fits the registry limit.
13. m.directPlayItem stays set after autoStartLastChannel(), so zap() reopens the
    same channel. Make channel up/down continue from the channel being played.
14. lastChannel stores a list position. Store a stable server and channel identity,
    and still read the old format.
15. requestEpgFor() uses the first item's server for the whole batch, and m.nowCache
    has no server in its key. Group requests and cache entries by server.
16. If pairing stays: onPairTimer() starts a new request every 3 seconds and drops
    late replies, but the server deletes the data on first read. Allow one request at
    a time and do not lose a late reply.

PHASE 3: SPEED AND MEMORY
17. PlaylistTask: cache Xtream categories, use shorter timeouts, and do not let one
    slow server hold back the others.
18. SearchTask: load the index only when Search opens, and free it on a memory
    warning. While building, do not rewrite the whole file every 5 categories.
19. M3U: do not create a node for every item up front. Load by category or page, and
    use a lower item limit on 512 MB models. fetchUrlWithTick() limits the whole
    download to 20 seconds, so large lists fail on slow Wi-Fi. Time out when data
    stops arriving instead.
20. EpgTask: send results as they arrive, with short timeouts and a few parallel
    requests. Cancel requests for rows no longer on screen.
21. Live preview: off by default on low-memory models, with a setting to turn it on.
22. emitSimState() must do nothing in the store version. syncFavoriteFlag() must not
    walk every loaded item.
23. Store.brs: favorites hold full URLs with credentials. Store server and item IDs
    instead where possible, and migrate existing data safely.

PHASE 4: COMPATIBILITY AND TEXT
24. streamFormatFor() returns "ts", which Roku does not list as a valid value, and
    treats .avi and .wmv as HLS. Check the media docs, test real MPEG-TS on a TV
    before changing it, and show a clear message for unsupported formats.
25. Read the user-agent and referrer lines in M3U files and send them with that
    stream, if the Roku docs confirm how.
26. Move the remaining hardcoded Portuguese text to I18n.brs in en, pt and es.

FINISH
- Run ./tests/run.sh and ./scripts/package.sh. Check that the package is 4 MB or
  less and list its files.
- Update docs/ROKU_STORE_CHECKLIST.md. Tick only what was really verified.
- Report: fixed, skipped and why, and not tested.
- Give me a test plan for a 512 MB Roku, a 3810X or 3921X, and a 4K Roku TV:
  launch time, playback start, a large M3U, a large Xtream account, a dead server,
  slow Wi-Fi, 2 hours of playback, Back, Instant Replay, * and captions.
- Remind me to run Static Analysis and App Behavior Analysis in the Roku dashboard.
```
