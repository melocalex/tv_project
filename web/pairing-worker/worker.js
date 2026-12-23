/**
 * LibreTV Phone Pairing Worker & Mobile Playlist Website
 * (Cloudflare Workers — free tier: 100k req/day).
 *
 * Zero accounts, zero tracking on the web page, zero permanent credential storage:
 *   - Phone POSTs playlist credentials to /api/pair/<CODE> (stored in KV with 300s TTL).
 *   - TV GETs /api/pair/<CODE> — payload is returned ONCE and deleted immediately.
 *   - GET / or /pair serves the trilingual (PT-BR / ES / EN) mobile playlist pairing site.
 *
 * Deploy (only after creating your own KV namespace):
 *   cd web/pairing-worker
 *   npx wrangler login
 *   npx wrangler kv namespace create PAIR_KV
 *   # paste the returned namespace id into wrangler.toml
 *   npx wrangler deploy
 */

const CODE_RE = /^[A-Z0-9]{6}$/;
const ALLOWED_EVENTS = new Set([
  "app_launch",
  "pair_success",
  "playback_start",
  "playback_error",
  "feature_use",
]);
const BUCKET_RE = /^[a-z0-9._-]{1,32}$/;
const MAX_PAIR_BYTES = 8192;
const MAX_EVENT_BYTES = 512;

const BASE_SECURITY_HEADERS = {
  "X-Content-Type-Options": "nosniff",
  "Referrer-Policy": "no-referrer",
  "X-Frame-Options": "DENY",
};

const HTML_SECURITY_HEADERS = {
  ...BASE_SECURITY_HEADERS,
  "Permissions-Policy": "camera=(), microphone=(), geolocation=()",
  "Content-Security-Policy":
    "default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; img-src 'self' data:; connect-src 'self'; base-uri 'none'; form-action 'self'",
};

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const cors = {
      ...BASE_SECURITY_HEADERS,
      "Access-Control-Allow-Origin": "*",
      "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
      "Access-Control-Allow-Headers": "Content-Type, Authorization",
    };

    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: cors });
    }

    if (url.pathname === "/favicon.svg" && (request.method === "GET" || request.method === "HEAD")) {
      return new Response(request.method === "HEAD" ? null : FAVICON_SVG, {
        headers: {
          ...BASE_SECURITY_HEADERS,
          "Content-Type": "image/svg+xml; charset=utf-8",
          "Cache-Control": "public, max-age=86400",
        },
      });
    }

    if (url.pathname === "/api/health" && (request.method === "GET" || request.method === "HEAD")) {
      return json({ ok: true, service: "libretv-pair" }, 200, cors);
    }

    if ((url.pathname === "/" || url.pathname === "/pair") && (request.method === "GET" || request.method === "HEAD")) {
      return new Response(request.method === "HEAD" ? null : HTML_PAGE, {
        headers: {
          ...HTML_SECURITY_HEADERS,
          "Content-Type": "text/html; charset=utf-8",
          "Cache-Control": "public, max-age=300",
        },
      });
    }

    // Anonymous aggregate analytics counter (no IP, no user ID, no URLs, no titles)
    if (url.pathname === "/api/event" && request.method === "POST") {
      const body = await readJsonLimited(request, MAX_EVENT_BYTES);
      if (body === null) {
        return json({ error: "Invalid JSON" }, 400, cors);
      }
      if (body === "too_large") {
        return json({ error: "Payload too large" }, 413, cors);
      }
      const ev = String(body.event || "").trim().toLowerCase();
      const rawBucket = String(body.bucket || "default").trim().toLowerCase();
      const bucket = BUCKET_RE.test(rawBucket) ? rawBucket : "other";
      if (!ALLOWED_EVENTS.has(ev)) {
        return json({ error: "Unknown event" }, 400, cors);
      }
      const day = new Date().toISOString().slice(0, 10);
      const statKey = `stat:${day}:${ev}:${bucket}`;
      const cur = parseInt((await env.PAIR_KV.get(statKey)) || "0", 10) || 0;
      await env.PAIR_KV.put(statKey, String(cur + 1), { expirationTtl: 60 * 60 * 24 * 90 });
      return new Response(null, { status: 204, headers: cors });
    }

    // Protected daily stats readout (set STATS_TOKEN via `npx wrangler secret put STATS_TOKEN`)
    if (url.pathname === "/api/stats" && request.method === "GET") {
      const token = env.STATS_TOKEN || "";
      const auth = request.headers.get("Authorization") || "";
      if (!token || auth !== `Bearer ${token}`) {
        return json({ error: "Unauthorized" }, 401, cors);
      }
      const days = Math.min(Math.max(parseInt(url.searchParams.get("days") || "7", 10) || 7, 1), 90);
      const out = {};
      const now = Date.now();
      for (let i = 0; i < days; i++) {
        const day = new Date(now - i * 86400000).toISOString().slice(0, 10);
        const list = await env.PAIR_KV.list({ prefix: `stat:${day}:` });
        if (list.keys.length > 0) {
          out[day] = {};
          for (const k of list.keys) {
            const val = parseInt((await env.PAIR_KV.get(k.name)) || "0", 10) || 0;
            out[day][k.name.slice(`stat:${day}:`.length)] = val;
          }
        }
      }
      return json({ days, stats: out }, 200, cors);
    }

    const m = url.pathname.match(/^\/api\/pair\/([A-Za-z0-9-]+)$/);
    if (m) {
      const code = m[1].replace(/-/g, "").toUpperCase();
      if (!CODE_RE.test(code)) {
        return json({ error: "Invalid code" }, 400, cors);
      }
      const key = `pair:${code}`;

      if (request.method === "POST") {
        const body = await readJsonLimited(request, MAX_PAIR_BYTES);
        if (body === null) {
          return json({ error: "Invalid JSON" }, 400, cors);
        }
        if (body === "too_large") {
          return json({ error: "Payload too large" }, 413, cors);
        }
        const mode = body.mode === "xtream" ? "xtream" : "m3u";
        const payload = {
          mode,
          name: String(body.name || "").trim().slice(0, 60),
          host: String(body.host || "").trim().replace(/\/+$/, "").slice(0, 240),
          user: String(body.user || "").trim().slice(0, 120),
          pass: String(body.pass || "").trim().slice(0, 120),
          url: String(body.url || "").trim().slice(0, 500),
          epgUrl: String(body.epgUrl || "").trim().slice(0, 500),
          tmdbToken: String(body.tmdbToken || "").trim().slice(0, 500),
        };
        if (mode === "xtream") {
          if (!payload.host || !payload.user || !payload.pass) {
            return json({ error: "Host, username, and password are required" }, 400, cors);
          }
          if (!isValidHttpUrl(payload.host)) {
            return json({ error: "Server URL must start with http:// or https://" }, 400, cors);
          }
        } else {
          if (!payload.url) {
            return json({ error: "M3U URL is required" }, 400, cors);
          }
          if (!isValidHttpUrl(payload.url)) {
            return json({ error: "Playlist URL must start with http:// or https://" }, 400, cors);
          }
        }
        if (payload.epgUrl && !isValidHttpUrl(payload.epgUrl)) {
          return json({ error: "EPG URL must start with http:// or https://" }, 400, cors);
        }

        await env.PAIR_KV.put(key, JSON.stringify(payload), { expirationTtl: 300 });
        return json({ ok: true, code, ttlSeconds: 300 }, 200, cors);
      }

      if (request.method === "GET") {
        const raw = await env.PAIR_KV.get(key);
        if (!raw) {
          return new Response(null, { status: 204, headers: cors });
        }
        // Delete immediately on first read so credentials never remain on any server.
        await env.PAIR_KV.delete(key);
        return new Response(raw, {
          status: 200,
          headers: {
            ...cors,
            "Content-Type": "application/json; charset=utf-8",
            "Cache-Control": "no-store",
          },
        });
      }
    }

    return new Response("Not found", { status: 404, headers: BASE_SECURITY_HEADERS });
  },
};

function isValidHttpUrl(value) {
  try {
    const parsed = new URL(value);
    return parsed.protocol === "http:" || parsed.protocol === "https:";
  } catch {
    return false;
  }
}

async function readJsonLimited(request, maxBytes) {
  const raw = await request.text();
  if (raw.length > maxBytes) return "too_large";
  try {
    const parsed = JSON.parse(raw);
    if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) return null;
    return parsed;
  } catch {
    return null;
  }
}

function json(data, status = 200, extra = {}) {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      ...extra,
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": "no-store",
    },
  });
}

const FAVICON_SVG = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">
  <rect width="64" height="64" rx="14" fill="#141416" stroke="#2c2c2e" stroke-width="2"/>
  <path d="M32 13c-8 0-13 6-14 16-1 8-4 14-5 19 0 2 1 3 3 3h32c2 0 3-1 3-3-1-5-4-11-5-19-1-10-6-16-14-16z" fill="#f2f2f7"/>
  <path d="M32 13c-8 0-13 6-14 16l3 2c1-9 5-14 11-14s10 5 11 14l3-2c-1-10-6-16-14-16z" fill="#141416"/>
  <circle cx="27" cy="24" r="2.2" fill="#141416"/>
  <circle cx="37" cy="24" r="2.2" fill="#141416"/>
  <path d="M29 28h6l-3 4z" fill="#f5b342"/>
  <path d="M28 36l11 6-11 6z" fill="#f5b342"/>
</svg>`;

const HTML_PAGE = `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover" />
<meta name="theme-color" content="#000000" />
<meta name="description" content="Send your M3U playlist or Xtream Codes account to LibreTV on Roku." />
<link rel="icon" type="image/svg+xml" href="/favicon.svg" />
<title>LibreTV</title>
<style>
  :root {
    color-scheme: dark;
    --bg: #000000;
    --surface: #141416;
    --surface-2: #1c1c1e;
    --border: #2c2c2e;
    --border-strong: #3a3a3c;
    --text: #f2f2f7;
    --muted: #98989f;
    --accent: #f5b342;
    --accent-ink: #111111;
    --ok: #30d158;
    --err: #f0605d;
  }
  * { box-sizing: border-box; }
  html, body { margin: 0; padding: 0; background: var(--bg); color: var(--text); }
  body {
    font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", "Helvetica Neue", sans-serif;
    font-size: 15px;
    line-height: 1.45;
    min-height: 100svh;
    display: flex;
    justify-content: center;
    padding: 20px 16px calc(28px + env(safe-area-inset-bottom));
  }
  .shell { width: 100%; max-width: 460px; }
  .topbar {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 12px;
    margin-bottom: 18px;
  }
  .brand { display: flex; align-items: center; gap: 10px; min-width: 0; }
  .brand svg { width: 32px; height: 32px; flex: 0 0 32px; }
  .brand-name { font-size: 19px; font-weight: 700; letter-spacing: -0.02em; margin: 0; line-height: 1.1; }
  .langs { display: flex; border: 1px solid var(--border); border-radius: 8px; overflow: hidden; }
  .langs button {
    background: transparent;
    color: var(--muted);
    border: 0;
    border-right: 1px solid var(--border);
    padding: 7px 9px;
    font-size: 12px;
    font-weight: 600;
    min-height: 36px;
    cursor: pointer;
    transition: background-color 140ms ease, color 140ms ease;
  }
  .langs button:last-child { border-right: 0; }
  .langs button.on { background: var(--surface-2); color: var(--text); }
  .intro { margin: 0 0 18px; color: var(--muted); font-size: 14px; }
  .panel {
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: 10px;
    padding: 18px;
  }
  .field { margin-top: 14px; }
  .field:first-child { margin-top: 0; }
  .label-row {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 8px;
    margin-bottom: 6px;
  }
  label { display: block; font-size: 13px; font-weight: 500; color: #d1d1d6; margin-bottom: 6px; }
  .label-row label { margin-bottom: 0; }
  .field-hint { margin: 5px 0 0; font-size: 12px; color: var(--muted); }
  input {
    width: 100%;
    min-height: 46px;
    padding: 11px 12px;
    border-radius: 8px;
    border: 1px solid var(--border-strong);
    background: var(--bg);
    color: var(--text);
    font-size: 16px;
    font-family: inherit;
    transition: border-color 140ms ease;
  }
  input::placeholder { color: #636366; }
  input:focus { outline: none; border-color: var(--accent); }
  input.code {
    text-transform: uppercase;
    font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
    font-variant-numeric: tabular-nums;
    letter-spacing: 0.2em;
    font-size: 24px;
    font-weight: 700;
    text-align: center;
    color: var(--accent);
    min-height: 54px;
  }
  input.invalid { border-color: var(--err); }
  .input-wrap { position: relative; display: flex; align-items: center; }
  .input-wrap input { padding-right: 70px; }
  .inline-btn {
    position: absolute;
    right: 6px;
    background: var(--surface-2);
    color: var(--text);
    border: 1px solid var(--border);
    border-radius: 6px;
    font-size: 12px;
    font-weight: 600;
    padding: 0 10px;
    min-height: 34px;
    cursor: pointer;
  }
  .inline-link {
    background: none;
    border: 0;
    padding: 0;
    color: var(--accent);
    font-size: 12px;
    font-weight: 600;
    cursor: pointer;
  }
  .tabs {
    display: flex;
    border-bottom: 1px solid var(--border);
    margin: 18px 0 14px;
    gap: 18px;
  }
  .tabs button {
    background: none;
    border: 0;
    border-bottom: 2px solid transparent;
    padding: 10px 0;
    margin-bottom: -1px;
    color: var(--muted);
    font-size: 14px;
    font-weight: 600;
    min-height: 44px;
    cursor: pointer;
    transition: color 140ms ease, border-color 140ms ease;
  }
  .tabs button.on { color: var(--text); border-bottom-color: var(--accent); }
  .detect-box {
    margin-top: 8px;
    padding: 10px 12px;
    background: var(--surface-2);
    border: 1px solid var(--border-strong);
    border-radius: 8px;
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 10px;
    font-size: 12px;
    color: #d1d1d6;
  }
  .detect-box button {
    flex: 0 0 auto;
    background: var(--accent);
    color: var(--accent-ink);
    border: 0;
    border-radius: 6px;
    padding: 7px 10px;
    font-size: 12px;
    font-weight: 700;
    min-height: 34px;
    cursor: pointer;
  }
  details.opt {
    margin-top: 16px;
    border-top: 1px solid var(--border);
    padding-top: 12px;
  }
  details.opt summary {
    font-size: 13px;
    font-weight: 600;
    color: var(--muted);
    cursor: pointer;
    min-height: 36px;
    display: flex;
    align-items: center;
    list-style: none;
  }
  details.opt summary::-webkit-details-marker { display: none; }
  details.opt summary::before { content: "+"; width: 18px; color: var(--accent); font-weight: 700; }
  details.opt[open] summary::before { content: "−"; }
  details.opt[open] summary { color: var(--text); }
  button.primary {
    margin-top: 18px;
    width: 100%;
    min-height: 48px;
    padding: 12px 16px;
    border-radius: 8px;
    border: 0;
    background: var(--accent);
    color: var(--accent-ink);
    font-size: 16px;
    font-weight: 700;
    cursor: pointer;
    transition: opacity 140ms ease;
  }
  button.primary:disabled { opacity: 0.55; cursor: not-allowed; }
  button.secondary {
    width: 100%;
    min-height: 44px;
    padding: 10px 14px;
    border-radius: 8px;
    border: 1px solid var(--border-strong);
    background: var(--surface-2);
    color: var(--text);
    font-size: 14px;
    font-weight: 600;
    cursor: pointer;
  }
  .msg { margin-top: 12px; font-size: 13px; min-height: 18px; }
  .msg.err { color: var(--err); }
  .msg.ok { color: var(--ok); }
  .done-panel h2 { margin: 0 0 6px; font-size: 18px; color: var(--ok); }
  .done-panel p { margin: 0 0 14px; font-size: 14px; color: #d1d1d6; }
  .done-code {
    display: flex;
    align-items: center;
    justify-content: space-between;
    padding: 12px 14px;
    border: 1px solid var(--border);
    border-radius: 8px;
    background: var(--bg);
    margin-bottom: 14px;
    font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
    font-variant-numeric: tabular-nums;
  }
  .done-code strong { font-size: 18px; letter-spacing: 0.12em; color: var(--accent); }
  .done-code span { font-size: 14px; color: var(--muted); }
  .done-actions { display: flex; flex-direction: column; gap: 10px; }
  .privacy {
    margin-top: 16px;
    padding: 0 2px;
    font-size: 12px;
    color: var(--muted);
    line-height: 1.5;
  }
  .privacy p { margin: 0 0 6px; }
  .hidden { display: none !important; }
</style>
</head>
<body>
<main class="shell">
  <header class="topbar">
    <div class="brand">
      <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" aria-hidden="true">
        <rect width="64" height="64" rx="14" fill="#141416" stroke="#2c2c2e" stroke-width="2"/>
        <path d="M32 13c-8 0-13 6-14 16-1 8-4 14-5 19 0 2 1 3 3 3h32c2 0 3-1 3-3-1-5-4-11-5-19-1-10-6-16-14-16z" fill="#f2f2f7"/>
        <path d="M32 13c-8 0-13 6-14 16l3 2c1-9 5-14 11-14s10 5 11 14l3-2c-1-10-6-16-14-16z" fill="#141416"/>
        <circle cx="27" cy="24" r="2.2" fill="#141416"/>
        <circle cx="37" cy="24" r="2.2" fill="#141416"/>
        <path d="M29 28h6l-3 4z" fill="#f5b342"/>
        <path d="M28 36l11 6-11 6z" fill="#f5b342"/>
      </svg>
      <h1 class="brand-name">LibreTV</h1>
    </div>
    <div class="langs" role="group" aria-label="Language">
      <button type="button" id="l-pt">PT-BR</button>
      <button type="button" id="l-es">ES</button>
      <button type="button" id="l-en">EN</button>
    </div>
  </header>

  <p class="intro" id="tSub"></p>

  <section class="panel" id="formPanel">
    <form id="pairForm" novalidate>
      <div class="field">
        <div class="label-row">
          <label for="code" id="tCode"></label>
          <button type="button" class="inline-link" id="btnShareLink"></button>
        </div>
        <input id="code" class="code" maxlength="7" placeholder="ABC-123" inputmode="text" autocapitalize="characters" autocomplete="off" autocorrect="off" spellcheck="false" />
        <p class="field-hint" id="tCodeHint"></p>
      </div>

      <div class="tabs" role="tablist">
        <button type="button" role="tab" id="m-xtream" class="on" aria-selected="true">Xtream Codes</button>
        <button type="button" role="tab" id="m-m3u" aria-selected="false">M3U / M3U8</button>
      </div>

      <div class="field">
        <label for="name" id="tName"></label>
        <input id="name" maxlength="60" autocomplete="off" />
      </div>

      <div id="f-xtream">
        <div class="field">
          <div class="label-row">
            <label for="host" id="tHost"></label>
            <button type="button" class="inline-link hidden" id="btnPasteHost"></button>
          </div>
          <input id="host" type="url" placeholder="http://provider.example:8080" inputmode="url" autocapitalize="none" autocomplete="off" spellcheck="false" />
        </div>
        <div class="field">
          <label for="user" id="tUser"></label>
          <input id="user" autocapitalize="none" autocomplete="off" autocorrect="off" spellcheck="false" />
        </div>
        <div class="field">
          <label for="pass" id="tPass"></label>
          <div class="input-wrap">
            <input id="pass" type="password" autocapitalize="none" autocomplete="off" autocorrect="off" spellcheck="false" />
            <button type="button" class="inline-btn" id="btnTogglePass"></button>
          </div>
        </div>
      </div>

      <div id="f-m3u" class="hidden">
        <div class="field">
          <div class="label-row">
            <label for="url" id="tUrl"></label>
            <button type="button" class="inline-link hidden" id="btnPasteUrl"></button>
          </div>
          <input id="url" type="url" placeholder="https://example.com/playlist.m3u8" inputmode="url" autocapitalize="none" autocomplete="off" spellcheck="false" />
          <div id="xtreamDetect" class="detect-box hidden">
            <span id="tDetectText"></span>
            <button type="button" id="btnConvertXtream"></button>
          </div>
        </div>
        <div class="field">
          <label for="epgM3u" id="tEpgM3u"></label>
          <input id="epgM3u" type="url" placeholder="https://example.com/guide.xml" inputmode="url" autocapitalize="none" autocomplete="off" spellcheck="false" />
          <p class="field-hint" id="tEpgHint"></p>
        </div>
      </div>

      <details class="opt" id="optDetails">
        <summary id="tOptTitle"></summary>
        <div class="field" id="epgXtreamWrap">
          <label for="epgXtream" id="tEpgXtream"></label>
          <input id="epgXtream" type="url" placeholder="https://example.com/guide.xml" inputmode="url" autocapitalize="none" autocomplete="off" spellcheck="false" />
          <p class="field-hint" id="tEpgXtreamHint"></p>
        </div>
        <div class="field">
          <label for="tmdbToken" id="tTmdb"></label>
          <input id="tmdbToken" type="password" autocapitalize="none" autocomplete="off" autocorrect="off" spellcheck="false" />
          <p class="field-hint" id="tTmdbHint"></p>
        </div>
      </details>

      <button type="submit" class="primary" id="btnSend"></button>
      <div class="msg" id="msg" role="alert" aria-live="polite"></div>
    </form>
  </section>

  <section class="panel done-panel hidden" id="donePanel" aria-live="polite">
    <h2 id="tDoneTitle"></h2>
    <p id="tDoneBody"></p>
    <div class="done-code">
      <strong id="doneCode"></strong>
      <span id="doneTimer">05:00</span>
    </div>
    <div class="done-actions">
      <button type="button" class="secondary" id="btnSendAnother"></button>
      <button type="button" class="secondary" id="btnCopyAgain"></button>
    </div>
    <div class="msg" id="doneMsg"></div>
  </section>

  <footer class="privacy">
    <p id="tNote"></p>
    <p id="tOpen"></p>
  </footer>
</main>

<script>
const T = {
  pt: {
    sub: "Envie sua lista M3U ou conta Xtream Codes direto para a TV sem digitar no controle.",
    code: "Código da TV (6 caracteres)",
    codeHint: "Em LibreTV: Configurações → Parear pelo Celular.",
    shareLink: "Copiar link",
    linkCopied: "Link copiado!",
    name: "Nome da lista (opcional)",
    namePh: "Minha lista",
    host: "Endereço do servidor Xtream",
    user: "Usuário",
    pass: "Senha",
    show: "Mostrar",
    hide: "Ocultar",
    paste: "Colar",
    url: "Link da lista M3U / M3U8",
    detectText: "Link Xtream detectado. Usar modo Xtream para ter categorias, sinopses e catch-up?",
    detectBtn: "Usar Xtream",
    epgM3u: "Guia EPG — XMLTV (.xml) ou JSON (opcional)",
    epgXtream: "Guia EPG externo (opcional)",
    epgHint: "Aceita arquivo XMLTV (.xml) ou índice JSON fatiado.",
    epgXtreamHint: "Deixe em branco para usar o EPG nativo do servidor Xtream.",
    optTitle: "Opções avançadas (EPG e TMDB)",
    tmdb: "Token de leitura do TMDB (opcional)",
    tmdbHint: "Adiciona sinopses e imagens de episódios direto na TV.",
    send: "Enviar para a TV",
    sending: "Enviando...",
    doneTitle: "Enviado para a TV",
    doneBody: "Mantenha a tela de pareamento aberta na TV. Ela lê os dados em segundos e apaga tudo do servidor na hora.",
    sendAnother: "Enviar outra lista",
    copyLink: "Copiar link com este código",
    errCode: "Digite os 6 caracteres mostrados na TV.",
    errHost: "Informe um endereço válido começando com http:// ou https://.",
    errCreds: "Preencha usuário e senha da conta Xtream.",
    errUrl: "Informe um link M3U válido começando com http:// ou https://.",
    errEpg: "O link de EPG deve começar com http:// ou https://.",
    errNet: "Não foi possível conectar ao servidor. Tente novamente.",
    note: "Privacidade: os dados ficam salvos temporariamente por até 5 minutos e são apagados imediatamente assim que a TV faz a leitura.",
    open: "LibreTV é gratuito, código aberto e não fornece conteúdo."
  },
  es: {
    sub: "Envía tu lista M3U o cuenta Xtream Codes directo al televisor sin escribir con el control.",
    code: "Código de la TV (6 caracteres)",
    codeHint: "En LibreTV: Ajustes → Vincular con Celular.",
    shareLink: "Copiar enlace",
    linkCopied: "¡Enlace copiado!",
    name: "Nombre de la lista (opcional)",
    namePh: "Mi lista",
    host: "Dirección del servidor Xtream",
    user: "Usuario",
    pass: "Contraseña",
    show: "Mostrar",
    hide: "Ocultar",
    paste: "Pegar",
    url: "Enlace de la lista M3U / M3U8",
    detectText: "Se detectó un enlace Xtream. ¿Usar modo Xtream para categorías, sinopsis y catch-up?",
    detectBtn: "Usar Xtream",
    epgM3u: "Guía EPG — XMLTV (.xml) o JSON (opcional)",
    epgXtream: "Guía EPG externa (opcional)",
    epgHint: "Admite archivo XMLTV (.xml) o índice JSON.",
    epgXtreamHint: "Déjalo vacío para usar el EPG nativo del servidor Xtream.",
    optTitle: "Opciones avanzadas (EPG y TMDB)",
    tmdb: "Token de lectura de TMDB (opcional)",
    tmdbHint: "Agrega sinopsis e imágenes de episodios en la TV.",
    send: "Enviar a la TV",
    sending: "Enviando...",
    doneTitle: "Enviado a la TV",
    doneBody: "Mantén abierta la pantalla de vinculación en tu TV. Leerá los datos en segundos y los borrará al instante.",
    sendAnother: "Enviar otra lista",
    copyLink: "Copiar enlace con este código",
    errCode: "Ingresa los 6 caracteres mostrados en la TV.",
    errHost: "Ingresa una dirección válida que empiece con http:// o https://.",
    errCreds: "Completa el usuario y la contraseña de Xtream.",
    errUrl: "Ingresa un enlace M3U válido que empiece con http:// o https://.",
    errEpg: "El enlace de EPG debe empezar con http:// o https://.",
    errNet: "No se pudo conectar al servidor. Inténtalo de nuevo.",
    note: "Privacidad: los datos se guardan temporalmente hasta 5 minutos y se borran al instante cuando la TV los lee.",
    open: "LibreTV es gratis, de código abierto y no proporciona contenido."
  },
  en: {
    sub: "Send your M3U playlist or Xtream Codes account straight to your TV — no remote typing.",
    code: "TV Code (6 characters)",
    codeHint: "In LibreTV: Settings → Pair from Phone.",
    shareLink: "Copy link",
    linkCopied: "Link copied!",
    name: "Playlist name (optional)",
    namePh: "My Playlist",
    host: "Xtream server URL",
    user: "Username",
    pass: "Password",
    show: "Show",
    hide: "Hide",
    paste: "Paste",
    url: "M3U / M3U8 playlist URL",
    detectText: "Xtream link detected. Switch to Xtream mode for categories, metadata, and catch-up?",
    detectBtn: "Use Xtream",
    epgM3u: "EPG Guide — XMLTV (.xml) or JSON (optional)",
    epgXtream: "External EPG Guide (optional)",
    epgHint: "Supports raw XMLTV (.xml) or sliced JSON index.",
    epgXtreamHint: "Leave blank to use your Xtream server's built-in EPG.",
    optTitle: "Advanced options (EPG & TMDB)",
    tmdb: "TMDB read access token (optional)",
    tmdbHint: "Adds movie/series synopses and episode stills on the TV.",
    send: "Send to TV",
    sending: "Sending...",
    doneTitle: "Sent to TV",
    doneBody: "Keep the pairing screen open on your TV. It reads these details in seconds and deletes them immediately.",
    sendAnother: "Send another playlist",
    copyLink: "Copy link with this code",
    errCode: "Enter the 6 characters shown on your TV.",
    errHost: "Enter a valid URL starting with http:// or https://.",
    errCreds: "Enter both username and password for your Xtream account.",
    errUrl: "Enter a valid M3U URL starting with http:// or https://.",
    errEpg: "EPG URL must start with http:// or https://.",
    errNet: "Could not reach the server. Please try again.",
    note: "Privacy: your details expire in 5 minutes and are deleted immediately once read by your TV.",
    open: "LibreTV is free, open source, and provides no content."
  }
};

const $ = (id) => document.getElementById(id);
let lang = (navigator.language || "en").toLowerCase().startsWith("pt")
  ? "pt"
  : (navigator.language || "en").toLowerCase().startsWith("es")
    ? "es"
    : "en";
let mode = "xtream";
let detectedXtream = null;
let lastSentCode = "";
let countdownTimer = null;
let sending = false;

function formatCode(raw) {
  const clean = String(raw || "").replace(/[^A-Za-z0-9]/g, "").toUpperCase().slice(0, 6);
  return clean.length > 3 ? clean.slice(0, 3) + "-" + clean.slice(3) : clean;
}

function cleanCode(raw) {
  return String(raw || "").replace(/[^A-Za-z0-9]/g, "").toUpperCase();
}

function isHttpUrl(val) {
  try {
    const u = new URL(val);
    return u.protocol === "http:" || u.protocol === "https:";
  } catch {
    return false;
  }
}

function detectXtreamFromM3U(val) {
  try {
    const u = new URL(val);
    const user = u.searchParams.get("username");
    const pass = u.searchParams.get("password");
    if ((u.protocol === "http:" || u.protocol === "https:") && user && pass) {
      return { host: u.origin, user, pass };
    }
  } catch {}
  return null;
}

function setMsg(id, text, kind) {
  const el = $(id);
  el.textContent = text || "";
  el.className = "msg" + (kind ? " " + kind : "");
}

function setLang(l) {
  lang = l;
  document.documentElement.lang = l === "pt" ? "pt-BR" : l;
  ["pt", "es", "en"].forEach((k) => $("l-" + k).classList.toggle("on", k === l));
  const d = T[l];
  $("tSub").textContent = d.sub;
  $("tCode").textContent = d.code;
  $("tCodeHint").textContent = d.codeHint;
  $("btnShareLink").textContent = d.shareLink;
  $("tName").textContent = d.name;
  $("name").placeholder = d.namePh;
  $("tHost").textContent = d.host;
  $("tUser").textContent = d.user;
  $("tPass").textContent = d.pass;
  $("btnTogglePass").textContent = $("pass").type === "password" ? d.show : d.hide;
  $("btnPasteHost").textContent = d.paste;
  $("btnPasteUrl").textContent = d.paste;
  $("tUrl").textContent = d.url;
  $("tDetectText").textContent = d.detectText;
  $("btnConvertXtream").textContent = d.detectBtn;
  $("tEpgM3u").textContent = d.epgM3u;
  $("tEpgXtream").textContent = d.epgXtream;
  $("tEpgHint").textContent = d.epgHint;
  $("tEpgXtreamHint").textContent = d.epgXtreamHint;
  $("tOptTitle").textContent = d.optTitle;
  $("tTmdb").textContent = d.tmdb;
  $("tTmdbHint").textContent = d.tmdbHint;
  $("btnSend").textContent = sending ? d.sending : d.send;
  $("tDoneTitle").textContent = d.doneTitle;
  $("tDoneBody").textContent = d.doneBody;
  $("btnSendAnother").textContent = d.sendAnother;
  $("btnCopyAgain").textContent = d.copyLink;
  $("tNote").textContent = d.note;
  $("tOpen").textContent = d.open;
}

function setMode(m) {
  mode = m;
  const isXt = m === "xtream";
  $("m-xtream").classList.toggle("on", isXt);
  $("m-xtream").setAttribute("aria-selected", String(isXt));
  $("m-m3u").classList.toggle("on", !isXt);
  $("m-m3u").setAttribute("aria-selected", String(!isXt));
  $("f-xtream").classList.toggle("hidden", !isXt);
  $("f-m3u").classList.toggle("hidden", isXt);
  $("epgXtreamWrap").classList.toggle("hidden", !isXt);
  setMsg("msg", "", "");
  clearInvalid();
}

function clearInvalid() {
  ["code", "host", "user", "pass", "url", "epgM3u", "epgXtream"].forEach((id) => {
    $(id).classList.remove("invalid");
  });
}

function startCountdown(seconds) {
  if (countdownTimer) clearInterval(countdownTimer);
  let left = seconds;
  const draw = () => {
    const m = String(Math.floor(left / 60)).padStart(2, "0");
    const s = String(left % 60).padStart(2, "0");
    $("doneTimer").textContent = m + ":" + s;
  };
  draw();
  countdownTimer = setInterval(() => {
    left = Math.max(0, left - 1);
    draw();
    if (left === 0) {
      clearInterval(countdownTimer);
      countdownTimer = null;
    }
  }, 1000);
}

async function copyPairLink(codeStr, targetMsgId) {
  const c = cleanCode(codeStr);
  const link = c.length === 6 ? location.origin + "/?code=" + c : location.origin + "/";
  try {
    await navigator.clipboard.writeText(link);
    setMsg(targetMsgId, T[lang].linkCopied, "ok");
  } catch {
    setMsg(targetMsgId, link, "");
  }
}

["pt", "es", "en"].forEach((k) => {
  $("l-" + k).addEventListener("click", () => setLang(k));
});
$("m-xtream").addEventListener("click", () => setMode("xtream"));
$("m-m3u").addEventListener("click", () => setMode("m3u"));

$("code").addEventListener("input", () => {
  $("code").value = formatCode($("code").value);
  $("code").classList.remove("invalid");
});

$("btnTogglePass").addEventListener("click", () => {
  const show = $("pass").type === "password";
  $("pass").type = show ? "text" : "password";
  $("btnTogglePass").textContent = show ? T[lang].hide : T[lang].show;
});

$("url").addEventListener("input", () => {
  $("url").classList.remove("invalid");
  detectedXtream = detectXtreamFromM3U($("url").value.trim());
  $("xtreamDetect").classList.toggle("hidden", !detectedXtream);
});

$("btnConvertXtream").addEventListener("click", () => {
  if (!detectedXtream) return;
  $("host").value = detectedXtream.host;
  $("user").value = detectedXtream.user;
  $("pass").value = detectedXtream.pass;
  $("xtreamDetect").classList.add("hidden");
  setMode("xtream");
});

$("btnShareLink").addEventListener("click", () => copyPairLink($("code").value, "msg"));
$("btnCopyAgain").addEventListener("click", () => copyPairLink(lastSentCode, "doneMsg"));

$("btnSendAnother").addEventListener("click", () => {
  if (countdownTimer) clearInterval(countdownTimer);
  $("donePanel").classList.add("hidden");
  $("formPanel").classList.remove("hidden");
  $("code").value = "";
  setMsg("msg", "", "");
  setMsg("doneMsg", "", "");
  $("code").focus();
});

if (navigator.clipboard && typeof navigator.clipboard.readText === "function") {
  $("btnPasteHost").classList.remove("hidden");
  $("btnPasteUrl").classList.remove("hidden");
  $("btnPasteHost").addEventListener("click", async () => {
    try { $("host").value = (await navigator.clipboard.readText()).trim(); } catch {}
  });
  $("btnPasteUrl").addEventListener("click", async () => {
    try {
      $("url").value = (await navigator.clipboard.readText()).trim();
      $("url").dispatchEvent(new Event("input"));
    } catch {}
  });
}

$("pairForm").addEventListener("submit", async (ev) => {
  ev.preventDefault();
  if (sending) return;
  clearInvalid();
  setMsg("msg", "", "");
  const d = T[lang];

  const c = cleanCode($("code").value);
  if (c.length !== 6) {
    $("code").classList.add("invalid");
    setMsg("msg", d.errCode, "err");
    $("code").focus();
    return;
  }

  const epgVal = (mode === "xtream" ? $("epgXtream").value : $("epgM3u").value).trim();
  if (epgVal && !isHttpUrl(epgVal)) {
    $(mode === "xtream" ? "epgXtream" : "epgM3u").classList.add("invalid");
    if (mode === "xtream") $("optDetails").open = true;
    setMsg("msg", d.errEpg, "err");
    return;
  }

  let payload;
  if (mode === "xtream") {
    const host = $("host").value.trim().replace(/\\/+$/, "");
    const user = $("user").value.trim();
    const pass = $("pass").value.trim();
    if (!isHttpUrl(host)) {
      $("host").classList.add("invalid");
      setMsg("msg", d.errHost, "err");
      $("host").focus();
      return;
    }
    if (!user || !pass) {
      if (!user) $("user").classList.add("invalid");
      if (!pass) $("pass").classList.add("invalid");
      setMsg("msg", d.errCreds, "err");
      return;
    }
    payload = { mode, name: $("name").value.trim(), host, user, pass, epgUrl: epgVal, tmdbToken: $("tmdbToken").value.trim() };
  } else {
    const m3uUrl = $("url").value.trim();
    if (!isHttpUrl(m3uUrl)) {
      $("url").classList.add("invalid");
      setMsg("msg", d.errUrl, "err");
      $("url").focus();
      return;
    }
    payload = { mode, name: $("name").value.trim(), url: m3uUrl, epgUrl: epgVal, tmdbToken: $("tmdbToken").value.trim() };
  }

  sending = true;
  $("btnSend").disabled = true;
  $("btnSend").textContent = d.sending;
  try {
    const r = await fetch("/api/pair/" + c, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(payload),
    });
    const j = await r.json().catch(() => ({}));
    if (!r.ok) {
      setMsg("msg", j.error || d.errNet, "err");
      return;
    }
    lastSentCode = c;
    $("doneCode").textContent = formatCode(c);
    $("formPanel").classList.add("hidden");
    $("donePanel").classList.remove("hidden");
    setMsg("doneMsg", "", "");
    startCountdown(j.ttlSeconds || 300);
  } catch {
    setMsg("msg", d.errNet, "err");
  } finally {
    sending = false;
    $("btnSend").disabled = false;
    $("btnSend").textContent = T[lang].send;
  }
});

const qsCode = new URLSearchParams(location.search).get("code");
if (qsCode) $("code").value = formatCode(qsCode);
setMode("xtream");
setLang(lang);
</script>
</body>
</html>`;
