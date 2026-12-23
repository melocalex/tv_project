# LibreTV Privacy Policy

*Last updated: December 2026*

LibreTV is a free, open-source media player for Roku devices.

## Data We Collect

**No personal data collected by default.** LibreTV does not collect, sell, or share your name, email, device serial number, or viewing history.

### Optional Opt-In Anonymous Aggregate Counters

**Disabled by default.** Only if you explicitly enable **Settings → Anonymous Analytics**, the app sends lightweight anonymous aggregate counters (e.g., daily app launch count by language `en`/`pt`/`es`, playback category `live`/`movie`/`series`, and feature usage counts).

- **No identifiers:** No device ID, no user ID, no titles, and no URLs are sent by the app.
- **Opt-in:** Off until you turn it on; you can turn it off anytime in **Settings → Anonymous Analytics**.

## Local Storage on Your TV

Your playlist URLs, Xtream credentials, favorites, watch progress, Parental Control PIN hash, and preferences are stored locally in your Roku device's registry (`roRegistry`).

## Optional Phone Pairing

If you choose to use the optional 6-digit Phone Pairing page to send a playlist URL or Xtream credentials from your phone to your TV, **that payload (including any Xtream username/password you submit) is stored temporarily on the pairing server (Cloudflare KV) for up to 5 minutes** and is **deleted immediately upon first read** by your TV. If you prefer credentials to stay strictly on your TV, enter them directly on-device via Roku's keyboard or mobile app instead of using Phone Pairing.

## Third-Party Services

- **Your IPTV / M3U provider:** LibreTV connects directly from your TV to the playlist or server URL you enter.
- **TMDB (Optional):** Only used if you enter your own TMDB API read token in Settings.
- **NASA Images API & Wikimedia Commons (Optional):** Used only if you open Photos or Ambient Mode; no personal data is sent.

## Contact

Source code & issues: https://github.com/melocalex/tv_project
