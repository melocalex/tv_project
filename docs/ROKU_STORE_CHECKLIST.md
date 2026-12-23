# Roku Channel Store Certification Checklist — OpenSofa

## 1. Content & Policy (BYOC Compliance)
- [x] Launches completely empty with zero bundled channels or credentials
- [x] Explicit BYOC disclaimer on Welcome screen and About screen
- [x] Adult/restricted categories hidden by default behind Parental Control PIN + 3-strike lockout
- [x] Free with zero ads and zero in-app purchases (no RAF or Roku Pay required)
- [x] Zero API keys bundled in package

## 2. Technical Certification
- [x] `AppLaunchComplete` beacon signaled once on launch, onboarding, and error states (`MainScene.bs`)
- [x] `AppDialogInitiate`/`AppDialogComplete` on Welcome dialog and `EPGLaunchInitiate`/`EPGLaunchComplete` on Guide
- [x] `rsg_version=1.3` added to `manifest` (**pending real TV verification + set minimum firmware `15.1.0+` in dashboard**)
- [x] `roAppMemoryMonitor` registered with `roDeviceInfo` fallback (**pending real TV verification**)
- [x] Autoplay policy respected via `roDeviceInfo.isAutoPlayEnabled()`
- [x] Instant Replay rewinds 15 s in VOD; `*` reserved for Roku unless overlay is visible
- [x] Captions menu supports Off, On, On instant replay, and On mute (Roku TVs)
- [x] Launch + runtime deep linking validation (`contentId` + `mediaType`, `livefeed` not `live`)
- [x] `supports_input_launch=1` in `manifest`
- [x] FHD/HD/SD icons & splash screens declared in `manifest`
- [x] 5-language UI (`EN`, `PT-BR`, `ES`, `FR`, `DE`) auto-detecting `roDeviceInfo.GetCurrentLocale()`
- [ ] Run Roku Static Analysis Tool & App Behavior Analysis in Roku Developer Dashboard (target: 0 errors)
- [x] `PAIR_KV` namespace created in `web/pairing-worker/wrangler.toml` and Worker deployed to `https://libretv-pair.pairing-worker.workers.dev` (**re-verify TLS propagation + end-to-end phone-to-TV test**)
- [ ] Verify real hardware (512 MB Roku, `3810X`/`3921X`, 4K Roku TV)
- [ ] Replace/confirm licensed demo & review streams before Store submission

## 3. Sample Deep Link Test IDs (for Roku QA Dashboard)
- `contentId`: `demo` · `mediaType`: `livefeed` (plays royalty-free public Mux HLS test stream)

## 4. Store Listing Copy (Ready to Paste)

**English:**
> OpenSofa is a free, open-source, ad-free media player for your own M3U/M3U8 playlists and Xtream Codes servers. Includes live channel previews, TV Guide (EPG), global catalog search, Continue Watching, sleep timer, night screen dimmer, and Parental Controls.
> Disclaimer: OpenSofa is a media player only and does not provide, host, or sell any TV channels, movies, or playlists.

**Português (BR):**
> OpenSofa é um player gratuito, de código aberto e sem anúncios para suas listas M3U/M3U8 e servidores Xtream Codes. Inclui prévia ao vivo, Guia de programação (EPG), busca global, Continuar assistindo, temporizador, tela escura para rádio e Controle Parental.
> Aviso: o OpenSofa é apenas um player de mídia e não fornece, hospeda nem vende canais, filmes ou listas.

**Español:**
> OpenSofa es un reproductor gratuito, de código abierto y sin anuncios para tus listas M3U/M3U8 y servidores Xtream Codes. Incluye vista previa en vivo, Guía de TV (EPG), búsqueda global, Seguir viendo, temporizador, pantalla oscura y Control Parental.
> Aviso: OpenSofa es solo un reproductor multimedia y no proporciona, aloja ni vende canales, películas ni listas.
