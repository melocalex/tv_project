# Roku Channel Store Certification Checklist — LibreTV

## 1. Content & Policy (BYOC Compliance)
- [x] Launches completely empty with zero bundled channels or credentials
- [x] Explicit BYOC disclaimer on Welcome screen and About screen
- [x] Adult/restricted categories hidden by default behind Parental Control PIN + 3-strike lockout
- [x] Free with zero ads and zero in-app purchases (no RAF or Roku Pay required)
- [x] Zero API keys bundled in package

## 2. Technical Certification
- [x] `AppLaunchComplete` beacon signaled on launch (`MainScene.brs`)
- [x] Launch + runtime deep linking (`Main(args)` + `roInputEvent` → `contentId` / `mediaType`)
- [x] `supports_input_launch=1` in `manifest`
- [x] FHD/HD/SD icons & splash screens declared in `manifest`
- [x] Trilingual UI (`EN`, `PT-BR`, `ES`) auto-detecting `roDeviceInfo.GetCurrentLocale()`
- [ ] Run Roku Static Analysis Tool in Roku Developer Dashboard (target: 0 errors)
- [ ] Deploy `web/pairing-worker/` to Cloudflare Workers and update `defaultPairServer()` in `MainScene.brs`

## 3. Sample Deep Link Test IDs (for Roku QA Dashboard)
- `contentId`: `demo` · `mediaType`: `livefeed` (plays royalty-free public Mux HLS test stream)

## 4. Store Listing Copy (Ready to Paste)

**English:**
> LibreTV is a free, open-source, ad-free media player for your own M3U/M3U8 playlists and Xtream Codes servers. Includes live channel previews, TV Guide (EPG), global catalog search, Continue Watching, sleep timer, night screen dimmer, and Parental Controls.
> Disclaimer: LibreTV is a media player only and does not provide, host, or sell any TV channels, movies, or playlists.

**Português (BR):**
> LibreTV é um player gratuito, de código aberto e sem anúncios para suas listas M3U/M3U8 e servidores Xtream Codes. Inclui prévia ao vivo, Guia de programação (EPG), busca global, Continuar assistindo, temporizador, tela escura para rádio e Controle Parental.
> Aviso: o LibreTV é apenas um player de mídia e não fornece, hospeda nem vende canais, filmes ou listas.

**Español:**
> LibreTV es un reproductor gratuito, de código abierto y sin anuncios para tus listas M3U/M3U8 y servidores Xtream Codes. Incluye vista previa en vivo, Guía de TV (EPG), búsqueda global, Seguir viendo, temporizador, pantalla oscura y Control Parental.
> Aviso: LibreTV es solo un reproductor multimedia y no proporciona, aloja ni vende canales, películas ni listas.
