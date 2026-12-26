# OpenSofa Privacy Policy

*Last updated: December 2026*

OpenSofa is a free, open-source media player for Roku devices.

## Data We Collect

**No personal data collected by default.** OpenSofa does not collect, sell, or share your name, email, device serial number, or viewing history.

### Optional Opt-In Anonymous Aggregate Counters

**Disabled by default.** Only if you explicitly enable **Settings → Anonymous Analytics**, the app sends lightweight anonymous aggregate counters (e.g., daily app launch count by language `en`/`pt`/`es`, playback category `live`/`movie`/`series`, and feature usage counts).

- **No identifiers:** No device ID, no user ID, no titles, and no URLs are sent by the app.
- **Opt-in:** Off until you turn it on; you can turn it off anytime in **Settings → Anonymous Analytics**.

## Local Storage on Your TV

Your playlist URLs, Xtream credentials, favorites, watch progress, Parental Control PIN hash, and preferences are stored locally in your Roku device's registry (`roRegistry`).

## Optional Phone Pairing

If you choose to use the optional 6-digit Phone Pairing page to send a playlist URL or Xtream credentials from your phone to your TV, **that payload (including any Xtream username/password you submit) is stored temporarily on the pairing server (Cloudflare KV) for up to 5 minutes** and is **deleted immediately upon first read** by your TV. If you prefer credentials to stay strictly on your TV, enter them directly on-device via Roku's keyboard or mobile app instead of using Phone Pairing.

To prevent abuse, the pairing server counts requests per IP address for one minute using Cloudflare's rate limiter. The app does not store that address or link it to your playlists.

## Optional Local Phone Setup (Sideloaded Builds)

When compiled with `LOCAL_SETUP=true` (disabled in store builds by default), OpenSofa can run a temporary **plain HTTP** server on your TV (port 8090) only while the Local Setup screen is open. Nothing is sent to an external server. Because local HTTP is unencrypted, use it **only on a trusted home network**. Uploaded `.m3u`/`.m3u8` files are stored in temporary `cachefs:/` storage and may be deleted by Roku OS at any time.

## Third-Party Services

- **Your IPTV / M3U provider:** OpenSofa connects directly from your TV to the playlist or server URL you enter.
- **TMDB (Optional):** Only used if you enter your own TMDB API read token in Settings.
- **NASA Images API & Wikimedia Commons (Optional):** Used only if you open Photos or Ambient Mode; no personal data is sent.

## Contact

Source code & issues: https://github.com/melocalex/tv_project
