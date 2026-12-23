# Local Phone Setup (LAN HTTP)

OpenSofa includes an **optional, compile-gated** local setup server so users can configure an M3U URL, Xtream account, or upload a single `.m3u`/`.m3u8` file directly from a phone on the same Wi-Fi network without sending credentials through the Cloudflare Worker.

## Feature Flag (Store Builds)

In `manifest`:

```ini
bs_const=LOCAL_SETUP=false
```

- **Store builds** keep `LOCAL_SETUP=false` so the HTTP server is compiled out until Roku answers our certification question about **rule 2.2** (see `AGENTS.md`: *"Does phone pairing for playlist credentials break rule 2.2?"*).
- **Sideloaded / developer builds:** change `bs_const=LOCAL_SETUP=true` in `manifest` before running `./scripts/package.sh` or `./scripts/install.sh`.

## How It Works

1. When you open **Settings → Local phone setup**, the TV starts a lightweight `roStreamSocket` HTTP server on TCP port **8090** (`LocalSetupTask`) **only while the screen is open**.
2. The TV displays its local address (`http://<tv-ip>:8090/`) and a random **6-digit setup code** as plain text. No address or code is ever sent to an external service (no external QR code generation).
3. Open that address in your phone's browser and enter the 6-digit code.
4. You can submit:
   - An **M3U/M3U8 URL** (optional name & EPG URL),
   - **Xtream Codes** details (host, username, password, optional name), or
   - A single **`.m3u` or `.m3u8` file** (up to 100 MB), streamed to disk in chunks under an app-chosen path (`cachefs:/local-upload-<id>.m3u`).
5. Leaving the setup screen immediately closes the listening socket.

## Security Limits

- **Plain HTTP only:** Roku's `roStreamSocket` does not terminate TLS for inbound connections. Traffic on port 8090 is **unencrypted** on your LAN. **Use it only on a trusted home network.**
- **6-digit code required:** Every change or file upload requires the active code via `X-Setup-Code`, verified **before** accepting file data.
- **Rate limit:** After **5 wrong code attempts**, the server closes immediately.
- **Expiration:** The code expires after **5 minutes (300 seconds)** and the server stops.
- **Size limits:** Forms are capped at **16 KB**; uploaded files are capped at **100 MB**. Requests without a valid `Content-Length` header are rejected (`411 Length Required`).
- **Safe filenames:** Client filenames are never used on disk. Partial uploads are deleted on error, cancellation, or size mismatch.
- **No persistence across OS eviction:** Uploaded files live in `cachefs:/`, which Roku OS may clear at any time to reclaim space. If the file disappears, OpenSofa asks you to upload it again.
- **Not verified on real Roku hardware yet:** `roStreamSocket` inbound accept, chunked `roByteArray` file appends, and large 100 MB uploads must be tested on physical devices before enabling by default.

## Open Certification Question

- **Roku Rule 2.2:** *"No sign-up, sign-in or activation through external web pages or other devices."*
  Wait for Roku's written answer on whether local-network playlist setup (as well as remote Cloudflare Worker pairing) is permitted for a BYOC player. Keep `LOCAL_SETUP=false` in store submissions until confirmed.
