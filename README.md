<p align="center">
  <img src="docs/assets/opensofa_hero.png" alt="OpenSofa — Tux lounging on a sofa with a TV remote" width="760" />
</p>

<p align="center">
  <a href="README.md"><b>🇺🇸 English</b></a> &nbsp;·&nbsp;
  <a href="README.pt-BR.md">🇧🇷 Português (BR)</a> &nbsp;·&nbsp;
  <a href="README.es.md">🇪🇸 Español</a> &nbsp;·&nbsp;
  <a href="README.fr.md">🇫🇷 Français</a> &nbsp;·&nbsp;
  <a href="README.de.md">🇩🇪 Deutsch</a>
</p>

<h1 align="center">OpenSofa</h1>

<p align="center">
  A free, open-source M3U and Xtream Codes IPTV player for Roku TVs — no ads, no subscriptions.
</p>

<p align="center">
  <img src="docs/images/en-movies.png" alt="OpenSofa Movies poster grid on Roku (public-domain and Blender Open Movies)" width="100%" />
</p>

<p align="center">
  <a href="../../releases/latest"><b>Download</b></a> &nbsp;·&nbsp;
  <a href="#install-in-3-steps"><b>Install guide</b></a>
</p>

> **No channels included:** OpenSofa is a media player only. It does **not** include, host, sell, or link to any TV channels, movies, series, or subscriptions. Bring your own legal M3U/M3U8 playlist or Xtream Codes account.

## Five reasons to put it on your sofa

- **Free with no ads** — MIT open source, no paywalls, and anonymous analytics are off by default.
- **M3U and Xtream Codes** — Combine multiple playlists and servers in one Live TV, Movies, Series, and Music interface.
- **TV guide (EPG) & catch-up** — Automatic `#EXTM3U` guide links (4 MB safety limit), M3U/Xtream catch-up, and loaded-guide programme search.
- **Search & Continue Watching** — Find titles across your catalog, resume where you left off, and protect restricted categories behind a Parental PIN.
- **Phone pairing with QR code** — Send your playlist from your phone with a 6-digit code instead of typing long URLs with the TV remote.

<p align="center">
  <img src="docs/images/en-live.png" alt="OpenSofa Live TV list with channel badge and live EPG preview" width="49%" />
  <img src="docs/images/en-movie-detail.png" alt="OpenSofa Movie Details view with backdrop, rating, plot and actions" width="49%" />
</p>
<p align="center">
  <img src="docs/images/en-search.png" alt="OpenSofa Search results screen" width="49%" />
  <img src="docs/images/en-pairing.png" alt="OpenSofa Phone Pairing screen with 6-character code and QR code" width="49%" />
</p>

<sub>Screenshots were captured in the browser simulator using invented channel names and open-licensed / public-domain titles (Blender Open Movies) — zero real provider logos or playlists.</sub>

---

## Install in 3 steps

Sideloading uses Roku's official [Developer Mode setup](https://developer.roku.com/dev/docs/developer-setup) and takes about 10 minutes on your home Wi-Fi.

1. **Turn on Developer Mode on your Roku:** With the remote, press `Home` × 3, `Up` × 2, `Right`, `Left`, `Right`, `Left`, `Right`. Write down the IP address shown on screen, enable the Development Application Installer, accept the Developer Tools Agreement, and create a **case-sensitive** developer password (your TV will reboot).
2. **Download `OpenSofa.zip`:** Go to [**Releases → Latest**](../../releases/latest) and download `OpenSofa.zip`. **Do not unzip it.**
3. **Upload and install:** On a computer on the same Wi-Fi, open `http://<tv-ip>` in your browser, sign in with username `rokudev` and the password from step 1, upload `OpenSofa.zip`, and click **Install**.

Good to know before you install:
- **Safari on macOS** may unzip downloads automatically. Turn off *Safari → Settings → General → Open "safe" files after downloading*, or use Chrome/Firefox.
- **One sideloaded app at a time:** Roku keeps only one sideloaded app installed. Uploading OpenSofa replaces whatever sideloaded app is currently on your TV.
- **Same version reinstall:** If you reinstall a zip with the same version number, Roku may ask you to delete the installed app first from the web installer page.
- **No auto-updates:** Sideloaded apps do not update automatically — download newer zips from Releases when you want to upgrade.
- **Keep secrets private:** Never share your Roku developer password, TV IP address, or playlist link/credentials in a bug report or screenshot.

---

## FAQ

**Does it include channels?**  
No. OpenSofa ships empty and contains no playlists, TV channels, movies, or subscriptions.

**Is it in the Roku store?**  
Not yet. Version `1.0.0-beta.1` is a public beta distributed via Developer Mode sideloading while real-device testing and store policy questions are open.

**Will it work on my TV?**  
OpenSofa is designed for current Roku OS devices (targeting `rsg_version=1.3` and 720p UI for 512 MB models), though physical testing across 512 MB TVs, Streaming Stick+ (`3810X`), Premiere+ (`3921X`), and 4K Roku TVs is still pending.

**What data leaves my TV?**  
By default, your TV connects only to the IPTV/M3U server you configure (plus NASA/Wikimedia only if you open Photos/Ambient, or TMDB only if you add your own token). Anonymous aggregate analytics are **off by default** (opt-in in Settings). If you choose to use **Phone Pairing**, the playlist payload you submit is held temporarily in Cloudflare KV for up to **5 minutes** and deleted immediately on first read. See [`docs/PRIVACY_POLICY.md`](docs/PRIVACY_POLICY.md).

**How do I update or remove it?**  
To **update**, download the newest `OpenSofa.zip` from [Releases](../../releases/latest) and upload it at `http://<tv-ip>` (deleting the old build first if it has the same version number). To **remove** it, press `*` on the OpenSofa icon on your Roku Home screen and choose **Remove channel** (or click **Delete** in the `http://<tv-ip>` installer page).

---

## Known limits

OpenSofa `v1.0.0-beta.1` passes `bsc` static checks and 225 `brs-cli` unit tests and runs in the browser simulator, **but the following have not yet been verified on a real Roku device**:
- Live video decoding (including `.ts` streams, 4K playback, and 2-hour sessions)
- Memory behavior on 512 MB Roku TVs and `3810X` / `3921X` hardware
- `rsg_version=1.3` observer behavior and `roAppMemoryMonitor` warnings on real firmware
- Optional LAN HTTP file upload (`LOCAL_SETUP=true`, compiled out of default builds via `bs_const=LOCAL_SETUP=false`)
- Roku Static Analysis, App Behavior Analysis, and Streaming Store certification review
- End-to-end TLS check on the default Cloudflare Worker pairing URL

A few minor UI labels (such as `1 de 3`, `2 categorias`, `Com ... · Direção ...`, and search result counts) are still in Portuguese when the interface is set to English. They are tracked for a follow-up i18n pass.

---

## More documentation

- [**Full feature list**](docs/FEATURES.md)
- [**Developer & self-hosting guide**](docs/DEVELOPMENT.md)
- [**Local LAN setup (optional, sideload only)**](docs/LOCAL_SETUP.md)
- [**Privacy policy**](docs/PRIVACY_POLICY.md)
- [**Contributing guide**](CONTRIBUTING.md)
- [**Changelog**](CHANGELOG.md)
- [**10-minute tester guide**](docs/launch/tester-guide.md)
- [**MIT License**](LICENSE)

> *I miss my grandma. · Jesus Christ is the Lord.*
