/**
 * LibreTV Companion Worker — Pairing, QR PNG, Server Check & Phone Remote
 * (Cloudflare Workers — free tier: 100k req/day).
 *
 * Privacy model:
 *   - Pairing payloads live in PAIR_KV for up to 300s and delete on first TV read.
 *   - Remote commands & metadata-only search results live in PAIR_KV for 60s
 *     and delete on first read. Passwords and stream URLs are never stored by
 *     remote endpoints.
 *   - POST /api/check tests reachability/auth directly and stores nothing.
 *   - GET /api/qr?code=ABC123 renders a crisp 1-bit PNG QR code locally with zero
 *     third-party requests (Roku Poster supports PNG/JPG/WebP, not SVG).
 */

const CODE_RE = /^[A-Z0-9]{6}$/;
const ALLOWED_EVENTS = new Set([
  "app_launch",
  "pair_success",
  "playback_start",
  "playback_error",
  "feature_use",
]);
const ALLOWED_KEYS = new Set([
  "up",
  "down",
  "left",
  "right",
  "ok",
  "back",
  "play_pause",
  "replay",
  "mute",
]);
const ALLOWED_SECTIONS = new Set(["canais", "filmes", "series"]);
const BUCKET_RE = /^[a-z0-9._-]{1,32}$/;
const MAX_PAIR_BYTES = 8192;
const MAX_CHECK_BYTES = 4096;
const MAX_CMD_BYTES = 2048;
const MAX_RESULTS_BYTES = 24576;
const MAX_SESSION_BYTES = 1024;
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
    "default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; img-src 'self' data: https: http:; connect-src 'self'; base-uri 'none'; form-action 'self'",
};

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const cors = {
      ...BASE_SECURITY_HEADERS,
      "Access-Control-Allow-Origin": "*",
      "Access-Control-Allow-Methods": "GET, POST, HEAD, OPTIONS",
      "Access-Control-Allow-Headers": "Content-Type, Authorization",
    };
    const isRead = request.method === "GET" || request.method === "HEAD";

    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: cors });
    }

    if (url.pathname === "/favicon.svg" && isRead) {
      return new Response(request.method === "HEAD" ? null : FAVICON_SVG, {
        headers: {
          ...BASE_SECURITY_HEADERS,
          "Content-Type": "image/svg+xml; charset=utf-8",
          "Cache-Control": "public, max-age=86400",
        },
      });
    }

    if ((url.pathname === "/logo.jpg" || url.pathname === "/favicon.ico") && isRead) {
      const bin = Uint8Array.from(atob(LOGO_JPG_B64), (c) => c.charCodeAt(0));
      return new Response(request.method === "HEAD" ? null : bin, {
        headers: {
          ...BASE_SECURITY_HEADERS,
          "Content-Type": "image/jpeg",
          "Content-Length": String(bin.byteLength),
          "Cache-Control": "public, max-age=86400",
        },
      });
    }

    if (url.pathname === "/api/health" && isRead) {
      return json({ ok: true, service: "libretv-pair" }, 200, cors);
    }

    if ((url.pathname === "/" || url.pathname === "/pair") && isRead) {
      return new Response(request.method === "HEAD" ? null : HTML_PAGE, {
        headers: {
          ...HTML_SECURITY_HEADERS,
          "Content-Type": "text/html; charset=utf-8",
          "Cache-Control": "public, max-age=300",
        },
      });
    }

    // Crisp 1-bit PNG QR code for Roku Poster nodes (no third-party API calls).
    if (url.pathname === "/api/qr" && isRead) {
      const rawCode = String(url.searchParams.get("code") || "")
        .replace(/-/g, "")
        .toUpperCase();
      const target = CODE_RE.test(rawCode)
        ? `${url.origin}/?code=${rawCode}`
        : `${url.origin}/`;
      const png = renderQrPng(target, 6, 4);
      return new Response(request.method === "HEAD" ? null : png, {
        status: 200,
        headers: {
          ...cors,
          "Content-Type": "image/png",
          "Content-Length": String(png.byteLength),
          "Cache-Control": "public, max-age=86400",
        },
      });
    }

    // Stateless server connection check (never stores or logs credentials).
    if (url.pathname === "/api/check" && request.method === "POST") {
      const body = await readJsonLimited(request, MAX_CHECK_BYTES);
      if (body === null) return json({ error: "Invalid JSON" }, 400, cors);
      if (body === "too_large") return json({ error: "Payload too large" }, 413, cors);
      return handleServerCheck(body, cors);
    }

    // Anonymous aggregate analytics counter (no IP, no user ID, no URLs, no titles).
    if (url.pathname === "/api/event" && request.method === "POST") {
      const body = await readJsonLimited(request, MAX_EVENT_BYTES);
      if (body === null) return json({ error: "Invalid JSON" }, 400, cors);
      if (body === "too_large") return json({ error: "Payload too large" }, 413, cors);
      const ev = String(body.event || "").trim().toLowerCase();
      const rawBucket = String(body.bucket || "default").trim().toLowerCase();
      const bucket = BUCKET_RE.test(rawBucket) ? rawBucket : "other";
      if (!ALLOWED_EVENTS.has(ev)) return json({ error: "Unknown event" }, 400, cors);
      const day = new Date().toISOString().slice(0, 10);
      const statKey = `stat:${day}:${ev}:${bucket}`;
      const cur = parseInt((await env.PAIR_KV.get(statKey)) || "0", 10) || 0;
      await env.PAIR_KV.put(statKey, String(cur + 1), { expirationTtl: 60 * 60 * 24 * 90 });
      return new Response(null, { status: 204, headers: cors });
    }

    // Protected daily stats readout (set STATS_TOKEN via `npx wrangler secret put STATS_TOKEN`).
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

    // One-time playlist pairing payload (300s TTL, deleted on first TV read).
    const pairMatch = url.pathname.match(/^\/api\/pair\/([A-Za-z0-9-]+)$/);
    if (pairMatch) {
      const code = normalizeCode(pairMatch[1]);
      if (!code) return json({ error: "Invalid code" }, 400, cors);
      const key = `pair:${code}`;

      if (request.method === "POST") {
        const body = await readJsonLimited(request, MAX_PAIR_BYTES);
        if (body === null) return json({ error: "Invalid JSON" }, 400, cors);
        if (body === "too_large") return json({ error: "Payload too large" }, 413, cors);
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
          if (!payload.url) return json({ error: "M3U URL is required" }, 400, cors);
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
        if (!raw) return new Response(null, { status: 204, headers: cors });
        await env.PAIR_KV.delete(key);
        return rawJson(raw, cors);
      }
    }

    // Remote command queue (phone -> TV, 60s TTL, deleted on first TV read).
    const cmdMatch = url.pathname.match(/^\/api\/cmd\/([A-Za-z0-9-]+)$/);
    if (cmdMatch) {
      const code = normalizeCode(cmdMatch[1]);
      if (!code) return json({ error: "Invalid code" }, 400, cors);
      const key = `cmd:${code}`;

      if (request.method === "POST") {
        const body = await readJsonLimited(request, MAX_CMD_BYTES);
        if (body === null) return json({ error: "Invalid JSON" }, 400, cors);
        if (body === "too_large") return json({ error: "Payload too large" }, 413, cors);
        const action = String(body.action || "").trim().toLowerCase();
        let cmd;
        if (action === "search") {
          const query = String(body.query || "").trim().slice(0, 80);
          if (query.length < 2) return json({ error: "Query too short" }, 400, cors);
          cmd = { action: "search", query, ts: Date.now() };
        } else if (action === "play") {
          const section = String(body.section || "filmes").trim().toLowerCase();
          if (!ALLOWED_SECTIONS.has(section)) return json({ error: "Invalid section" }, 400, cors);
          cmd = {
            action: "play",
            section,
            streamId: String(body.streamId || "").trim().slice(0, 80),
            seriesId: String(body.seriesId || "").trim().slice(0, 80),
            sourceId: String(body.sourceId || "").trim().slice(0, 40),
            title: String(body.title || "").trim().slice(0, 120),
            ts: Date.now(),
          };
          if (!cmd.streamId && !cmd.seriesId && !cmd.title) {
            return json({ error: "Item identifier or title required" }, 400, cors);
          }
        } else if (action === "key") {
          const remoteKey = String(body.key || "").trim().toLowerCase();
          if (!ALLOWED_KEYS.has(remoteKey)) return json({ error: "Unknown key" }, 400, cors);
          cmd = { action: "key", key: remoteKey, ts: Date.now() };
        } else {
          return json({ error: "Unknown action" }, 400, cors);
        }
        await env.PAIR_KV.put(key, JSON.stringify(cmd), { expirationTtl: 60 });
        return json({ ok: true }, 200, cors);
      }

      if (request.method === "GET") {
        const raw = await env.PAIR_KV.get(key);
        if (!raw) return new Response(null, { status: 204, headers: cors });
        await env.PAIR_KV.delete(key);
        return rawJson(raw, cors);
      }
    }

    // Remote search results (TV -> phone, metadata only, 60s TTL, deleted on read).
    const resMatch = url.pathname.match(/^\/api\/results\/([A-Za-z0-9-]+)$/);
    if (resMatch) {
      const code = normalizeCode(resMatch[1]);
      if (!code) return json({ error: "Invalid code" }, 400, cors);
      const key = `res:${code}`;

      if (request.method === "POST") {
        const body = await readJsonLimited(request, MAX_RESULTS_BYTES);
        if (body === null) return json({ error: "Invalid JSON" }, 400, cors);
        if (body === "too_large") return json({ error: "Payload too large" }, 413, cors);
        const query = String(body.query || "").trim().slice(0, 80);
        const rawItems = Array.isArray(body.items) ? body.items.slice(0, 24) : [];
        // Never allow stream URLs or credentials to be echoed through the Worker.
        const items = rawItems
          .filter((it) => it && typeof it === "object")
          .map((it) => ({
            title: String(it.title || "").trim().slice(0, 120),
            section: ALLOWED_SECTIONS.has(String(it.section || "").toLowerCase())
              ? String(it.section).toLowerCase()
              : "filmes",
            sourceId: String(it.sourceId || "").trim().slice(0, 40),
            streamId: String(it.streamId || "").trim().slice(0, 80),
            seriesId: String(it.seriesId || "").trim().slice(0, 80),
            poster: isValidHttpUrl(String(it.poster || "")) ? String(it.poster).slice(0, 320) : "",
            year: String(it.year || "").trim().slice(0, 12),
            rating: String(it.rating || "").trim().slice(0, 12),
            group: String(it.group || "").trim().slice(0, 60),
          }))
          .filter((it) => it.title);
        await env.PAIR_KV.put(key, JSON.stringify({ query, items, ts: Date.now() }), {
          expirationTtl: 60,
        });
        return json({ ok: true, count: items.length }, 200, cors);
      }

      if (request.method === "GET") {
        const raw = await env.PAIR_KV.get(key);
        if (!raw) return new Response(null, { status: 204, headers: cors });
        await env.PAIR_KV.delete(key);
        return rawJson(raw, cors);
      }
    }

    // Lightweight TV remote session heartbeat (600s TTL, no secrets).
    const sessMatch = url.pathname.match(/^\/api\/session\/([A-Za-z0-9-]+)$/);
    if (sessMatch) {
      const code = normalizeCode(sessMatch[1]);
      if (!code) return json({ error: "Invalid code" }, 400, cors);
      const key = `sess:${code}`;

      if (request.method === "POST") {
        const body = await readJsonLimited(request, MAX_SESSION_BYTES);
        if (body === null) return json({ error: "Invalid JSON" }, 400, cors);
        if (body === "too_large") return json({ error: "Payload too large" }, 413, cors);
        const sess = {
          active: Boolean(body.active !== false),
          view: String(body.view || "").trim().slice(0, 32),
          canais: Math.max(0, parseInt(body.canais || 0, 10) || 0),
          filmes: Math.max(0, parseInt(body.filmes || 0, 10) || 0),
          series: Math.max(0, parseInt(body.series || 0, 10) || 0),
          ts: Date.now(),
        };
        if (!sess.active) {
          await env.PAIR_KV.delete(key);
          return json({ ok: true, active: false }, 200, cors);
        }
        await env.PAIR_KV.put(key, JSON.stringify(sess), { expirationTtl: 600 });
        return json({ ok: true, active: true }, 200, cors);
      }

      if (request.method === "GET") {
        const raw = await env.PAIR_KV.get(key);
        if (!raw) return new Response(null, { status: 204, headers: cors });
        return rawJson(raw, cors);
      }
    }

    return new Response("Not found", { status: 404, headers: BASE_SECURITY_HEADERS });
  },
};

function normalizeCode(raw) {
  const clean = String(raw || "").replace(/-/g, "").toUpperCase();
  return CODE_RE.test(clean) ? clean : "";
}

function isValidHttpUrl(value) {
  try {
    const parsed = new URL(value);
    return parsed.protocol === "http:" || parsed.protocol === "https:";
  } catch {
    return false;
  }
}

function isBlockedHost(rawUrl) {
  let u;
  try {
    u = new URL(rawUrl);
  } catch {
    return true;
  }
  const h = u.hostname.toLowerCase().replace(/^\[|\]$/g, "");
  if (!h || h === "localhost" || h.endsWith(".local") || h.endsWith(".internal")) return true;
  if (h === "::1" || h.startsWith("fe80:") || h.startsWith("fc") || h.startsWith("fd")) return true;
  const ipv4 = h.match(/^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/);
  if (ipv4) {
    const a = parseInt(ipv4[1], 10);
    const b = parseInt(ipv4[2], 10);
    if (a === 0 || a === 10 || a === 127 || a >= 224) return true;
    if (a === 169 && b === 254) return true;
    if (a === 172 && b >= 16 && b <= 31) return true;
    if (a === 192 && b === 168) return true;
  }
  return false;
}

async function handleServerCheck(body, cors) {
  const mode = body.mode === "xtream" ? "xtream" : "m3u";
  const started = Date.now();
  const ac = new AbortController();
  const timer = setTimeout(() => ac.abort(), 6500);
  const reqHeaders = {
    "User-Agent": "Mozilla/5.0 (compatible; LibreTV-Check/1.0)",
    Accept: mode === "xtream" ? "application/json,text/plain,*/*" : "*/*",
  };

  try {
    if (mode === "xtream") {
      const host = String(body.host || "").trim().replace(/\/+$/, "");
      const user = String(body.user || "").trim();
      const pass = String(body.pass || "").trim();
      if (!isValidHttpUrl(host)) {
        return json({ ok: false, reachable: false, error: "invalid_url" }, 400, cors);
      }
      if (isBlockedHost(host)) {
        return json({ ok: false, reachable: false, error: "blocked_host" }, 400, cors);
      }
      if (!user || !pass) {
        return json({ ok: false, reachable: false, error: "missing_creds" }, 400, cors);
      }
      const apiUrl = `${host}/player_api.php?username=${encodeURIComponent(user)}&password=${encodeURIComponent(pass)}`;
      const res = await fetch(apiUrl, { headers: reqHeaders, signal: ac.signal, redirect: "follow" });
      const latencyMs = Date.now() - started;
      if (!res.ok) {
        return json({ ok: false, reachable: true, auth: false, status: res.status, latencyMs, error: "http_error" }, 200, cors);
      }
      const data = await res.json().catch(() => null);
      if (!data || !data.user_info) {
        return json({ ok: false, reachable: true, auth: false, status: res.status, latencyMs, error: "not_xtream" }, 200, cors);
      }
      const info = data.user_info;
      const authOk = String(info.auth) === "1" || info.auth === 1 || info.auth === true;
      const expRaw = parseInt(info.exp_date || "0", 10) || 0;
      const expDate = expRaw > 0 ? new Date(expRaw * 1000).toISOString().slice(0, 10) : "";
      return json(
        {
          ok: authOk,
          reachable: true,
          auth: authOk,
          status: res.status,
          latencyMs,
          serverStatus: String(info.status || "").slice(0, 32),
          expDate,
          activeCons: String(info.active_cons ?? "").slice(0, 12),
          maxCons: String(info.max_connections ?? "").slice(0, 12),
          error: authOk ? "" : "auth_failed",
        },
        200,
        cors
      );
    }

    const m3uUrl = String(body.url || "").trim();
    if (!isValidHttpUrl(m3uUrl)) {
      return json({ ok: false, reachable: false, error: "invalid_url" }, 400, cors);
    }
    if (isBlockedHost(m3uUrl)) {
      return json({ ok: false, reachable: false, error: "blocked_host" }, 400, cors);
    }
    const res = await fetch(m3uUrl, {
      headers: { ...reqHeaders, Range: "bytes=0-2047" },
      signal: ac.signal,
      redirect: "follow",
    });
    const latencyMs = Date.now() - started;
    if (!res.ok) {
      return json({ ok: false, reachable: true, isM3u: false, status: res.status, latencyMs, error: "http_error" }, 200, cors);
    }
    let sample = "";
    const reader = res.body ? res.body.getReader() : null;
    if (reader) {
      const dec = new TextDecoder();
      while (sample.length < 2048) {
        const chunk = await reader.read();
        if (chunk.done) break;
        sample += dec.decode(chunk.value, { stream: true });
      }
      await reader.cancel().catch(() => {});
    } else {
      sample = (await res.text()).slice(0, 2048);
    }
    const isM3u = sample.trimStart().toUpperCase().includes("#EXTM3U") || sample.includes("#EXTINF:");
    return json(
      {
        ok: isM3u,
        reachable: true,
        isM3u,
        status: res.status,
        latencyMs,
        error: isM3u ? "" : "not_m3u",
      },
      200,
      cors
    );
  } catch (err) {
    const timedOut = err && err.name === "AbortError";
    return json(
      {
        ok: false,
        reachable: false,
        latencyMs: Date.now() - started,
        error: timedOut ? "timeout" : "unreachable",
      },
      200,
      cors
    );
  } finally {
    clearTimeout(timer);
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

function rawJson(raw, extra = {}) {
  return new Response(raw, {
    status: 200,
    headers: {
      ...extra,
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": "no-store",
    },
  });
}

// ============================================================
// Minimal pure-JS QR Code (Byte mode, ECC L, v1..v6) -> PNG
// ============================================================
const QR_VERSIONS_L = [
  null,
  { size: 21, total: 26, data: 19, ec: 7, blocks: 1, align: [] },
  { size: 25, total: 44, data: 34, ec: 10, blocks: 1, align: [6, 18] },
  { size: 29, total: 70, data: 55, ec: 15, blocks: 1, align: [6, 22] },
  { size: 33, total: 100, data: 80, ec: 20, blocks: 1, align: [6, 26] },
  { size: 37, total: 134, data: 108, ec: 26, blocks: 1, align: [6, 30] },
  { size: 41, total: 172, data: 136, ec: 18, blocks: 2, align: [6, 34] },
];

const GF_EXP = new Uint8Array(512);
const GF_LOG = new Uint8Array(256);
(() => {
  let x = 1;
  for (let i = 0; i < 255; i++) {
    GF_EXP[i] = x;
    GF_LOG[x] = i;
    x <<= 1;
    if (x & 0x100) x ^= 0x11d;
  }
  for (let i = 255; i < 512; i++) GF_EXP[i] = GF_EXP[i - 255];
})();

function rsGenPoly(ecLen) {
  let poly = new Uint8Array([1]);
  for (let i = 0; i < ecLen; i++) {
    const next = new Uint8Array(poly.length + 1);
    const factor = GF_EXP[i];
    for (let j = 0; j < poly.length; j++) {
      next[j] ^= poly[j];
      if (poly[j] !== 0) next[j + 1] ^= GF_EXP[GF_LOG[poly[j]] + GF_LOG[factor]];
    }
    poly = next;
  }
  return poly;
}

function rsRemainder(data, ecLen) {
  const gen = rsGenPoly(ecLen);
  const rem = new Uint8Array(ecLen);
  for (let i = 0; i < data.length; i++) {
    const coef = data[i] ^ rem[0];
    rem.copyWithin(0, 1);
    rem[ecLen - 1] = 0;
    if (coef !== 0) {
      const logC = GF_LOG[coef];
      for (let j = 0; j < ecLen; j++) {
        if (gen[j + 1] !== 0) rem[j] ^= GF_EXP[GF_LOG[gen[j + 1]] + logC];
      }
    }
  }
  return rem;
}

function encodeQrMatrix(text) {
  const bytes = new TextEncoder().encode(text);
  let ver = 1;
  while (ver < QR_VERSIONS_L.length && bytes.length > QR_VERSIONS_L[ver].data - 2) ver++;
  if (ver >= QR_VERSIONS_L.length) ver = QR_VERSIONS_L.length - 1;
  const spec = QR_VERSIONS_L[ver];

  // Build data bit stream: Byte mode (0100), 8-bit length, payload, terminator, pad bytes.
  const bits = [];
  const pushBits = (val, len) => {
    for (let i = len - 1; i >= 0; i--) bits.push((val >>> i) & 1);
  };
  pushBits(4, 4);
  pushBits(bytes.length, 8);
  for (const b of bytes) pushBits(b, 8);
  const maxDataBits = spec.data * 8;
  for (let i = 0; i < 4 && bits.length < maxDataBits; i++) bits.push(0);
  while (bits.length % 8 !== 0) bits.push(0);
  const codewords = new Uint8Array(spec.data);
  for (let i = 0; i < bits.length / 8; i++) {
    let v = 0;
    for (let b = 0; b < 8; b++) v = (v << 1) | bits[i * 8 + b];
    codewords[i] = v;
  }
  const pads = [0xec, 0x11];
  for (let i = bits.length / 8, p = 0; i < spec.data; i++, p++) codewords[i] = pads[p & 1];

  // Split into RS blocks & interleave.
  const blockDataLen = spec.data / spec.blocks;
  const dataBlocks = [];
  const ecBlocks = [];
  for (let b = 0; b < spec.blocks; b++) {
    const slice = codewords.slice(b * blockDataLen, (b + 1) * blockDataLen);
    dataBlocks.push(slice);
    ecBlocks.push(rsRemainder(slice, spec.ec));
  }
  const finalBytes = [];
  for (let i = 0; i < blockDataLen; i++) {
    for (let b = 0; b < spec.blocks; b++) finalBytes.push(dataBlocks[b][i]);
  }
  for (let i = 0; i < spec.ec; i++) {
    for (let b = 0; b < spec.blocks; b++) finalBytes.push(ecBlocks[b][i]);
  }

  const n = spec.size;
  const grid = Array.from({ length: n }, () => new Int8Array(n)); // 0=empty, 1=white, 2=black
  const reserved = Array.from({ length: n }, () => new Uint8Array(n));

  const setMod = (x, y, dark, lock) => {
    if (x < 0 || y < 0 || x >= n || y >= n) return;
    grid[y][x] = dark ? 2 : 1;
    if (lock) reserved[y][x] = 1;
  };
  const drawFinder = (ox, oy) => {
    for (let dy = -1; dy <= 7; dy++) {
      for (let dx = -1; dx <= 7; dx++) {
        const x = ox + dx;
        const y = oy + dy;
        if (x < 0 || y < 0 || x >= n || y >= n) continue;
        const inOuter = dx >= 0 && dx <= 6 && dy >= 0 && dy <= 6;
        const isBorder = dx === 0 || dx === 6 || dy === 0 || dy === 6;
        const isCore = dx >= 2 && dx <= 4 && dy >= 2 && dy <= 4;
        setMod(x, y, inOuter && (isBorder || isCore), true);
      }
    }
  };
  drawFinder(0, 0);
  drawFinder(n - 7, 0);
  drawFinder(0, n - 7);

  // Timing patterns
  for (let i = 8; i < n - 8; i++) {
    setMod(i, 6, i % 2 === 0, true);
    setMod(6, i, i % 2 === 0, true);
  }
  // Alignment patterns
  const align = spec.align;
  for (let i = 0; i < align.length; i++) {
    for (let j = 0; j < align.length; j++) {
      if ((i === 0 && j === 0) || (i === 0 && j === align.length - 1) || (i === align.length - 1 && j === 0)) continue;
      const cx = align[i];
      const cy = align[j];
      for (let dy = -2; dy <= 2; dy++) {
        for (let dx = -2; dx <= 2; dx++) {
          const dist = Math.max(Math.abs(dx), Math.abs(dy));
          setMod(cx + dx, cy + dy, dist === 2 || dist === 0, true);
        }
      }
    }
  }
  // Dark module & reserve format info areas
  setMod(8, 4 * ver + 9, true, true);
  for (let i = 0; i < 9; i++) {
    if (!reserved[8][i]) reserved[8][i] = 1;
    if (!reserved[i][8]) reserved[i][8] = 1;
  }
  for (let i = n - 8; i < n; i++) {
    reserved[8][i] = 1;
    reserved[i][8] = 1;
  }

  // Place data bits in zig-zag columns (mask 0: (x + y) % 2 === 0).
  const allBits = [];
  for (const byte of finalBytes) {
    for (let b = 7; b >= 0; b--) allBits.push((byte >>> b) & 1);
  }
  let bitIdx = 0;
  let upward = true;
  for (let right = n - 1; right >= 1; right -= 2) {
    if (right === 6) right = 5;
    for (let step = 0; step < n; step++) {
      const y = upward ? n - 1 - step : step;
      for (let off = 0; off < 2; off++) {
        const x = right - off;
        if (reserved[y][x]) continue;
        const bit = bitIdx < allBits.length ? allBits[bitIdx++] : 0;
        const masked = (bit ^ ((x + y) % 2 === 0 ? 1 : 0)) === 1;
        setMod(x, y, masked, false);
      }
    }
    upward = !upward;
  }

  // Format bits for ECC Level L (01) + Mask 0 (000) -> 0x77C4 (already XOR'd with 0x5412).
  // Canonical ISO 18004 placement (fmt[14] = MSB, fmt[0] = LSB):
  const format = 0x77c4;
  const fmt = [];
  for (let i = 0; i < 15; i++) fmt.push(((format >>> i) & 1) === 1);
  // Copy 1 (around top-left finder):
  for (let i = 0; i <= 5; i++) setMod(8, i, fmt[14 - i], true);
  setMod(8, 7, fmt[8], true);
  setMod(8, 8, fmt[7], true);
  setMod(7, 8, fmt[6], true);
  for (let i = 0; i <= 5; i++) setMod(i, 8, fmt[i], true);
  // Copy 2 (bottom-left vertical leg = b14..b8, top-right horizontal leg = b7..b0):
  for (let i = 0; i <= 6; i++) setMod(8, n - 1 - i, fmt[14 - i], true);
  for (let i = 0; i <= 7; i++) setMod(n - 1 - i, 8, fmt[i], true);

  return grid;
}

const CRC_TABLE = new Uint32Array(256);
for (let i = 0; i < 256; i++) {
  let c = i;
  for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
  CRC_TABLE[i] = c >>> 0;
}

function crc32(buf) {
  let c = 0xffffffff;
  for (let i = 0; i < buf.length; i++) c = CRC_TABLE[(c ^ buf[i]) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}

function adler32(buf) {
  let a = 1;
  let b = 0;
  for (let i = 0; i < buf.length; i++) {
    a = (a + buf[i]) % 65521;
    b = (b + a) % 65521;
  }
  return ((b << 16) | a) >>> 0;
}

function pngChunk(type, data) {
  const typeBytes = new TextEncoder().encode(type);
  const out = new Uint8Array(12 + data.length);
  const view = new DataView(out.buffer);
  view.setUint32(0, data.length, false);
  out.set(typeBytes, 4);
  out.set(data, 8);
  view.setUint32(8 + data.length, crc32(out.subarray(4, 8 + data.length)), false);
  return out;
}

function zlibStore(raw) {
  const blocks = [];
  const maxBlock = 65535;
  for (let off = 0; off < raw.length; off += maxBlock) {
    const end = Math.min(off + maxBlock, raw.length);
    const len = end - off;
    const isLast = end === raw.length ? 1 : 0;
    const hdr = new Uint8Array(5 + len);
    hdr[0] = isLast;
    hdr[1] = len & 0xff;
    hdr[2] = (len >>> 8) & 0xff;
    const nlen = ~len & 0xffff;
    hdr[3] = nlen & 0xff;
    hdr[4] = (nlen >>> 8) & 0xff;
    hdr.set(raw.subarray(off, end), 5);
    blocks.push(hdr);
  }
  const totalLen = 2 + blocks.reduce((s, b) => s + b.length, 0) + 4;
  const out = new Uint8Array(totalLen);
  out[0] = 0x78;
  out[1] = 0x01;
  let pos = 2;
  for (const b of blocks) {
    out.set(b, pos);
    pos += b.length;
  }
  new DataView(out.buffer).setUint32(pos, adler32(raw), false);
  return out;
}

function renderQrPng(text, scale = 6, border = 4) {
  const grid = encodeQrMatrix(text);
  const n = grid.length;
  const imgSize = (n + border * 2) * scale;
  // 8-bit grayscale PNG (1 byte/pixel, filter=0) so every decoder (Roku OS,
  // brs-scenegraph, Safari, Chrome) renders exact crisp squares with zero stride skew.
  const raw = new Uint8Array(imgSize * (1 + imgSize));
  for (let py = 0; py < imgSize; py++) {
    const rowStart = py * (1 + imgSize);
    raw[rowStart] = 0;
    const gy = Math.floor(py / scale) - border;
    for (let px = 0; px < imgSize; px++) {
      const gx = Math.floor(px / scale) - border;
      const dark = gx >= 0 && gy >= 0 && gx < n && gy < n && grid[gy][gx] === 2;
      raw[rowStart + 1 + px] = dark ? 0x00 : 0xff;
    }
  }

  const ihdr = new Uint8Array(13);
  const dv = new DataView(ihdr.buffer);
  dv.setUint32(0, imgSize, false);
  dv.setUint32(4, imgSize, false);
  ihdr[8] = 8; // bit depth 8 (grayscale, universally supported)
  ihdr[9] = 0; // color type 0 (grayscale)
  ihdr[10] = 0;
  ihdr[11] = 0;
  ihdr[12] = 0;

  const sig = new Uint8Array([137, 80, 78, 71, 13, 10, 26, 10]);
  const c1 = pngChunk("IHDR", ihdr);
  const c2 = pngChunk("IDAT", zlibStore(raw));
  const c3 = pngChunk("IEND", new Uint8Array(0));
  const png = new Uint8Array(sig.length + c1.length + c2.length + c3.length);
  let p = 0;
  for (const part of [sig, c1, c2, c3]) {
    png.set(part, p);
    p += part.length;
  }
  return png;
}

const FAVICON_SVG = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">
  <defs>
    <linearGradient id="g" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#22d3ee"/>
      <stop offset="55%" stop-color="#3b82f6"/>
      <stop offset="100%" stop-color="#9333ea"/>
    </linearGradient>
  </defs>
  <rect width="64" height="64" rx="14" fill="#0b0d14" stroke="#252938" stroke-width="2"/>
  <path d="M32 13c-8 0-13 6-14 16-1 8-4 14-5 19 0 2 1 3 3 3h32c2 0 3-1 3-3-1-5-4-11-5-19-1-10-6-16-14-16z" fill="#f4f6fb"/>
  <path d="M32 13c-8 0-13 6-14 16l3 2c1-9 5-14 11-14s10 5 11 14l3-2c-1-10-6-16-14-16z" fill="#0b0d14"/>
  <circle cx="27" cy="24" r="2.2" fill="#0b0d14"/>
  <circle cx="37" cy="24" r="2.2" fill="#0b0d14"/>
  <path d="M29 28h6l-3 4z" fill="#f5b342"/>
  <path d="M27 36l12 6-12 6z" fill="url(#g)"/>
</svg>`;

const HTML_PAGE = `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover" />
<meta name="theme-color" content="#08090d" />
<meta name="description" content="LibreTV companion app: pair playlists, test servers, and cast movies to your Roku TV." />
<link rel="icon" type="image/jpeg" href="/logo.jpg" />
<title>LibreTV</title>
<style>
  :root {
    color-scheme: dark;
    --bg: #08090d;
    --surface: #11131a;
    --surface-2: #181b25;
    --border: #242938;
    --border-strong: #32394d;
    --text: #f3f5fa;
    --muted: #8f96a8;
    --accent: #38bdf8;
    --accent-2: #6366f1;
    --accent-ink: #06101a;
    --ok: #34d399;
    --warn: #fbbf24;
    --err: #f87171;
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
    padding: 16px 16px calc(24px + env(safe-area-inset-bottom));
  }
  .layout { width: 100%; max-width: 460px; display: block; }
  .aside { display: none; }
  @media (min-width: 880px) {
    body { align-items: center; padding: 36px 28px; }
    .layout {
      max-width: 920px;
      display: grid;
      grid-template-columns: 320px minmax(0, 1fr);
      gap: 32px;
      align-items: start;
    }
    .aside {
      display: block;
      padding: 22px;
      background: var(--surface);
      border: 1px solid var(--border);
      border-radius: 10px;
    }
    .topbar .brand { visibility: hidden; }
    .topbar { justify-content: flex-end; margin-bottom: 6px; }
    .aside-title { font-size: 15px; font-weight: 600; margin: 0 0 10px; color: var(--text); }
    .steps { list-style: none; padding: 0; margin: 0 0 18px; display: flex; flex-direction: column; gap: 12px; }
    .steps li { display: flex; gap: 10px; font-size: 13px; color: var(--muted); }
    .steps b {
      flex: 0 0 22px;
      height: 22px;
      border-radius: 6px;
      border: 1px solid var(--border-strong);
      color: var(--text);
      font-size: 12px;
      display: flex;
      align-items: center;
      justify-content: center;
    }
    .qr-preview {
      border-top: 1px solid var(--border);
      padding-top: 16px;
      display: flex;
      align-items: center;
      gap: 12px;
    }
    .qr-preview img { width: 76px; height: 76px; border-radius: 6px; background: #fff; padding: 3px; }
    .qr-preview span { font-size: 12px; color: var(--muted); line-height: 1.4; }
  }
  .topbar {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 12px;
    margin-bottom: 12px;
  }
  .brand { display: flex; align-items: center; gap: 10px; min-width: 0; }
  .brand img { width: 34px; height: 34px; flex: 0 0 34px; border-radius: 9px; display: block; object-fit: cover; }
  .brand-name { font-size: 19px; font-weight: 700; letter-spacing: -0.02em; margin: 0; line-height: 1.1; }
  .langs { display: flex; border: 1px solid var(--border); border-radius: 8px; overflow: hidden; }
  .langs button {
    background: transparent;
    color: var(--muted);
    border: 0;
    border-right: 1px solid var(--border);
    padding: 6px 9px;
    font-size: 12px;
    font-weight: 600;
    min-height: 34px;
    cursor: pointer;
  }
  .langs button:last-child { border-right: 0; }
  .langs button.on { background: var(--surface-2); color: var(--text); }
  .sub { margin: 0 0 12px; font-size: 13px; color: var(--muted); }
  .tv-chip {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 10px;
    padding: 9px 12px;
    margin-bottom: 12px;
    border: 1px solid var(--border-strong);
    border-radius: 8px;
    background: var(--surface);
    font-size: 13px;
  }
  .tv-chip strong { font-family: ui-monospace, SFMono-Regular, Menlo, monospace; color: var(--accent); letter-spacing: 0.08em; }
  .chip-live { color: var(--ok); font-size: 12px; font-weight: 600; margin-left: 6px; }
  .seg {
    display: grid;
    grid-template-columns: 1fr 1fr;
    gap: 6px;
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: 8px;
    padding: 4px;
    margin-bottom: 12px;
  }
  .seg button {
    min-height: 38px;
    border: 0;
    border-radius: 6px;
    background: transparent;
    color: var(--muted);
    font-size: 13px;
    font-weight: 600;
    cursor: pointer;
  }
  .seg button.on { background: var(--surface-2); color: var(--text); }
  .panel {
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: 10px;
    padding: 16px;
  }
  .field { margin-top: 12px; }
  .field:first-child { margin-top: 0; }
  .label-row {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 8px;
    margin-bottom: 5px;
  }
  label { display: block; font-size: 12.5px; font-weight: 500; color: #cbd2e1; margin-bottom: 5px; }
  .label-row label { margin-bottom: 0; }
  .field-err { margin: 4px 0 0; font-size: 12px; color: var(--err); min-height: 0; }
  .field-hint { margin: 4px 0 0; font-size: 11.5px; color: var(--muted); }
  input, select {
    width: 100%;
    min-height: 44px;
    padding: 10px 12px;
    border-radius: 8px;
    border: 1px solid var(--border-strong);
    background: var(--bg);
    color: var(--text);
    font-size: 16px;
    font-family: inherit;
  }
  input::placeholder { color: #565d70; }
  input:focus, select:focus { outline: none; border-color: var(--accent); }
  input.invalid { border-color: var(--err); }
  input.code {
    text-transform: uppercase;
    font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
    font-variant-numeric: tabular-nums;
    letter-spacing: 0.2em;
    font-size: 22px;
    font-weight: 700;
    text-align: center;
    color: var(--accent);
    min-height: 48px;
  }
  .proto-row { display: grid; grid-template-columns: 98px minmax(0, 1fr); gap: 6px; }
  .proto-row select { padding: 8px 8px; font-size: 14px; font-weight: 600; color: var(--accent); background: var(--surface-2); }
  .row-2 { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; }
  .input-wrap { position: relative; display: flex; align-items: center; }
  .input-wrap input { padding-right: 68px; }
  .inline-btn {
    position: absolute;
    right: 5px;
    background: var(--surface-2);
    color: var(--text);
    border: 1px solid var(--border);
    border-radius: 6px;
    font-size: 12px;
    font-weight: 600;
    padding: 0 9px;
    min-height: 32px;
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
    margin: 12px 0;
    gap: 18px;
  }
  .tabs button {
    background: none;
    border: 0;
    border-bottom: 2px solid transparent;
    padding: 8px 0;
    margin-bottom: -1px;
    color: var(--muted);
    font-size: 13.5px;
    font-weight: 600;
    min-height: 38px;
    cursor: pointer;
  }
  .tabs button.on { color: var(--text); border-bottom-color: var(--accent); }
  .detect-box {
    margin-top: 7px;
    padding: 9px 10px;
    background: var(--surface-2);
    border: 1px solid var(--border-strong);
    border-radius: 8px;
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 10px;
    font-size: 12px;
    color: #d6dce8;
  }
  .detect-box button {
    flex: 0 0 auto;
    background: var(--accent);
    color: var(--accent-ink);
    border: 0;
    border-radius: 6px;
    padding: 6px 10px;
    font-size: 12px;
    font-weight: 700;
    min-height: 32px;
    cursor: pointer;
  }
  details.opt {
    margin-top: 12px;
    border-top: 1px solid var(--border);
    padding-top: 8px;
  }
  details.opt summary {
    font-size: 12.5px;
    font-weight: 600;
    color: var(--muted);
    cursor: pointer;
    min-height: 34px;
    display: flex;
    align-items: center;
    list-style: none;
  }
  details.opt summary::-webkit-details-marker { display: none; }
  details.opt summary::before { content: "+"; width: 16px; color: var(--accent); font-weight: 700; }
  details.opt[open] summary::before { content: "−"; }
  details.opt[open] summary { color: var(--text); }
  .check-box {
    margin-top: 10px;
    padding: 9px 11px;
    border-radius: 8px;
    font-size: 12.5px;
    border: 1px solid var(--border);
    background: var(--bg);
  }
  .check-box.ok { border-color: rgba(52, 211, 153, 0.45); color: var(--ok); }
  .check-box.err { border-color: rgba(248, 113, 113, 0.45); color: var(--err); }
  .btn-row { display: grid; grid-template-columns: 1fr 1.3fr; gap: 8px; margin-top: 14px; }
  button.primary {
    width: 100%;
    min-height: 46px;
    padding: 10px 14px;
    border-radius: 8px;
    border: 0;
    background: var(--accent);
    color: var(--accent-ink);
    font-size: 15px;
    font-weight: 700;
    cursor: pointer;
  }
  button.primary:disabled, button.secondary:disabled { opacity: 0.55; cursor: not-allowed; }
  button.secondary {
    width: 100%;
    min-height: 46px;
    padding: 10px 12px;
    border-radius: 8px;
    border: 1px solid var(--border-strong);
    background: var(--surface-2);
    color: var(--text);
    font-size: 14px;
    font-weight: 600;
    cursor: pointer;
  }
  .msg { margin-top: 10px; font-size: 13px; min-height: 0; }
  .msg.err { color: var(--err); }
  .msg.ok { color: var(--ok); }
  .done-panel h2 { margin: 0 0 6px; font-size: 18px; color: var(--ok); }
  .done-panel p { margin: 0 0 12px; font-size: 13.5px; color: #d6dce8; }
  .done-code {
    display: flex;
    align-items: center;
    justify-content: space-between;
    padding: 11px 14px;
    border: 1px solid var(--border);
    border-radius: 8px;
    background: var(--bg);
    margin-bottom: 12px;
    font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
    font-variant-numeric: tabular-nums;
  }
  .done-code strong { font-size: 18px; letter-spacing: 0.14em; color: var(--accent); }
  .done-code span { font-size: 13.5px; color: var(--muted); }
  .stack { display: flex; flex-direction: column; gap: 8px; }
  /* Remote & Movie Picker */
  .search-row { display: grid; grid-template-columns: minmax(0, 1fr) 88px; gap: 8px; }
  .results { margin-top: 12px; display: flex; flex-direction: column; gap: 8px; max-height: 310px; overflow-y: auto; }
  .res-item {
    display: grid;
    grid-template-columns: 44px minmax(0, 1fr) auto;
    gap: 10px;
    align-items: center;
    padding: 8px;
    border: 1px solid var(--border);
    border-radius: 8px;
    background: var(--bg);
  }
  .res-item img, .res-ph {
    width: 44px;
    height: 62px;
    border-radius: 5px;
    object-fit: cover;
    background: var(--surface-2);
    border: 1px solid var(--border);
  }
  .res-title { font-size: 13.5px; font-weight: 600; color: var(--text); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
  .res-meta { font-size: 11.5px; color: var(--muted); margin-top: 2px; }
  .res-play {
    background: var(--accent);
    color: var(--accent-ink);
    border: 0;
    border-radius: 6px;
    padding: 8px 11px;
    font-size: 12.5px;
    font-weight: 700;
    min-height: 36px;
    cursor: pointer;
  }
  .dpad-wrap { margin-top: 14px; border-top: 1px solid var(--border); padding-top: 12px; }
  .dpad {
    display: grid;
    grid-template-columns: repeat(3, 1fr);
    gap: 6px;
    max-width: 240px;
    margin: 0 auto 10px;
  }
  .dpad button, .media-bar button {
    min-height: 42px;
    border-radius: 8px;
    border: 1px solid var(--border-strong);
    background: var(--surface-2);
    color: var(--text);
    font-size: 14px;
    font-weight: 600;
    cursor: pointer;
  }
  .dpad button.ok-btn { background: var(--accent); color: var(--accent-ink); border-color: var(--accent); }
  .media-bar { display: grid; grid-template-columns: repeat(4, 1fr); gap: 6px; }
  .media-bar button { font-size: 12.5px; }
  .privacy {
    margin-top: 12px;
    padding: 0 2px;
    font-size: 11.5px;
    color: var(--muted);
    line-height: 1.45;
  }
  .privacy p { margin: 0 0 4px; }
  .hidden { display: none !important; }
</style>
</head>
<body>
<div class="layout">
  <aside class="aside">
    <div class="brand" style="margin-bottom:14px">
      <img src="/logo.jpg" alt="LibreTV" width="34" height="34" />
      <span class="brand-name">LibreTV</span>
    </div>
    <p class="aside-title" id="tAsideTitle"></p>
    <ol class="steps">
      <li><b>1</b><span id="tStep1"></span></li>
      <li><b>2</b><span id="tStep2"></span></li>
      <li><b>3</b><span id="tStep3"></span></li>
    </ol>
    <div class="qr-preview">
      <img id="asideQr" alt="QR" src="/api/qr" />
      <span id="tAsideQr"></span>
    </div>
  </aside>

  <main class="shell">
    <header class="topbar">
      <div class="brand">
        <img src="/logo.jpg" alt="LibreTV" width="34" height="34" />
        <h1 class="brand-name">LibreTV</h1>
      </div>
      <div class="langs" role="group" aria-label="Language">
        <button type="button" id="l-pt">PT-BR</button>
        <button type="button" id="l-es">ES</button>
        <button type="button" id="l-en">EN</button>
      </div>
    </header>

    <p class="sub" id="tSub"></p>

    <div class="tv-chip hidden" id="codeChip">
      <div><span id="tChipLabel"></span> <strong id="chipCode"></strong><span class="chip-live hidden" id="chipLive">●</span></div>
      <button type="button" class="inline-link" id="btnEditCode"></button>
    </div>

    <div class="seg" role="tablist">
      <button type="button" role="tab" id="nav-pair" class="on" aria-selected="true"></button>
      <button type="button" role="tab" id="nav-remote" aria-selected="false"></button>
    </div>

    <section class="panel" id="formPanel">
      <form id="pairForm" novalidate>
        <div class="field" id="codeField">
          <div class="label-row">
            <label for="code" id="tCode"></label>
            <button type="button" class="inline-link" id="btnShareLink"></button>
          </div>
          <input id="code" class="code" maxlength="7" placeholder="ABC-123" inputmode="text" autocapitalize="characters" autocomplete="off" autocorrect="off" spellcheck="false" />
          <p class="field-err" id="errCode"></p>
        </div>

        <div class="tabs" role="tablist">
          <button type="button" role="tab" id="m-xtream" class="on" aria-selected="true">Xtream Codes</button>
          <button type="button" role="tab" id="m-m3u" aria-selected="false">M3U / M3U8</button>
        </div>

        <div id="f-xtream">
          <div class="field">
            <div class="label-row">
              <label for="host" id="tHost"></label>
              <button type="button" class="inline-link hidden" id="btnPasteHost"></button>
            </div>
            <div class="proto-row">
              <select id="hostProto" aria-label="Protocol">
                <option value="http://">http://</option>
                <option value="https://">https://</option>
              </select>
              <input id="host" placeholder="provider.example:8080" inputmode="url" autocapitalize="none" autocomplete="off" spellcheck="false" />
            </div>
            <p class="field-err" id="errHost"></p>
          </div>
          <div class="row-2 field">
            <div>
              <label for="user" id="tUser"></label>
              <input id="user" autocapitalize="none" autocomplete="off" autocorrect="off" spellcheck="false" />
              <p class="field-err" id="errUser"></p>
            </div>
            <div>
              <label for="pass" id="tPass"></label>
              <div class="input-wrap">
                <input id="pass" type="password" autocapitalize="none" autocomplete="off" autocorrect="off" spellcheck="false" />
                <button type="button" class="inline-btn" id="btnTogglePass"></button>
              </div>
              <p class="field-err" id="errPass"></p>
            </div>
          </div>
        </div>

        <div id="f-m3u" class="hidden">
          <div class="field">
            <div class="label-row">
              <label for="url" id="tUrl"></label>
              <button type="button" class="inline-link hidden" id="btnPasteUrl"></button>
            </div>
            <div class="proto-row">
              <select id="urlProto" aria-label="Protocol">
                <option value="https://">https://</option>
                <option value="http://">http://</option>
              </select>
              <input id="url" placeholder="example.com/playlist.m3u8" inputmode="url" autocapitalize="none" autocomplete="off" spellcheck="false" />
            </div>
            <p class="field-err" id="errUrl"></p>
            <div id="xtreamDetect" class="detect-box hidden">
              <span id="tDetectText"></span>
              <button type="button" id="btnConvertXtream"></button>
            </div>
          </div>
        </div>

        <details class="opt" id="optDetails">
          <summary id="tOptTitle"></summary>
          <div class="field">
            <label for="name" id="tName"></label>
            <input id="name" maxlength="60" autocomplete="off" />
          </div>
          <div class="field">
            <label for="epg" id="tEpg"></label>
            <input id="epg" type="url" placeholder="https://example.com/guide.xml" inputmode="url" autocapitalize="none" autocomplete="off" spellcheck="false" />
            <p class="field-hint" id="tEpgHint"></p>
            <p class="field-err" id="errEpg"></p>
          </div>
          <div class="field">
            <label for="tmdbToken" id="tTmdb"></label>
            <input id="tmdbToken" type="password" autocapitalize="none" autocomplete="off" autocorrect="off" spellcheck="false" />
            <p class="field-hint" id="tTmdbHint"></p>
          </div>
        </details>

        <div id="checkBox" class="check-box hidden" aria-live="polite"></div>

        <div class="btn-row">
          <button type="button" class="secondary" id="btnCheck"></button>
          <button type="submit" class="primary" id="btnSend"></button>
        </div>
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
      <div class="stack">
        <button type="button" class="primary" id="btnGoRemote"></button>
        <button type="button" class="secondary" id="btnSendAnother"></button>
        <button type="button" class="secondary" id="btnCopyAgain"></button>
      </div>
      <div class="msg" id="doneMsg"></div>
    </section>

    <section class="panel hidden" id="remotePanel">
      <div class="field" id="remoteCodeWrap">
        <label for="remoteCode" id="tRemoteCode"></label>
        <input id="remoteCode" class="code" maxlength="7" placeholder="ABC-123" inputmode="text" autocapitalize="characters" autocomplete="off" spellcheck="false" />
      </div>
      <p class="field-hint" id="remoteStatus" style="margin-bottom:10px"></p>

      <form id="searchForm" class="search-row" novalidate>
        <input id="searchQuery" autocomplete="off" />
        <button type="submit" class="primary" style="min-height:44px;font-size:14px" id="btnSearch"></button>
      </form>
      <div id="remoteResults" class="results"></div>
      <div class="msg" id="remoteMsg" aria-live="polite"></div>

      <div class="dpad-wrap">
        <div class="dpad">
          <div></div>
          <button type="button" data-k="up">▲</button>
          <div></div>
          <button type="button" data-k="left">◄</button>
          <button type="button" data-k="ok" class="ok-btn">OK</button>
          <button type="button" data-k="right">►</button>
          <div></div>
          <button type="button" data-k="down">▼</button>
          <div></div>
        </div>
        <div class="media-bar">
          <button type="button" data-k="back" id="kBack"></button>
          <button type="button" data-k="replay">−15s</button>
          <button type="button" data-k="play_pause">⏯</button>
          <button type="button" data-k="mute" id="kMute"></button>
        </div>
      </div>
    </section>

    <footer class="privacy">
      <p id="tNote"></p>
      <p id="tOpen"></p>
    </footer>
  </main>
</div>

<script>
const T = {
  pt: {
    asideTitle: "Como funciona",
    step1: "No LibreTV da TV, abra Configurações → Parear ou Controle pelo Celular.",
    step2: "Escaneie o QR Code na tela ou digite o código de 6 caracteres.",
    step3: "Teste seu servidor, envie a lista ou busque um filme para tocar direto na TV.",
    asideQr: "Aponte a câmera do celular para abrir esta página já conectada.",
    sub: "Envie sua lista, teste o servidor ou escolha um filme direto para a TV.",
    navPair: "Enviar Lista",
    navRemote: "Controle / Buscar",
    chipLabel: "TV:",
    edit: "Trocar",
    code: "Código da TV (6 caracteres)",
    shareLink: "Copiar link",
    linkCopied: "Link copiado!",
    host: "Servidor Xtream",
    user: "Usuário",
    pass: "Senha",
    show: "Ver",
    hide: "Ocultar",
    paste: "Colar",
    url: "Link da lista M3U / M3U8",
    detectText: "Link Xtream detectado. Usar modo Xtream para categorias e sinopses?",
    detectBtn: "Usar Xtream",
    optTitle: "Opções (nome, EPG XMLTV/JSON e TMDB)",
    name: "Nome da lista (opcional)",
    namePh: "Minha lista",
    epg: "Guia EPG — XMLTV (.xml) ou JSON (opcional)",
    epgHint: "Deixe em branco para usar o EPG nativo do servidor Xtream.",
    tmdb: "Token de leitura do TMDB (opcional)",
    tmdbHint: "Adiciona sinopses e imagens de episódios na TV.",
    check: "Testar servidor",
    checking: "Testando...",
    send: "Enviar para a TV",
    sending: "Enviando...",
    doneTitle: "Lista enviada para a TV",
    doneBody: "A TV lê os dados em segundos e apaga tudo do servidor na hora.",
    goRemote: "Buscar filme / abrir controle",
    sendAnother: "Enviar outra lista",
    copyLink: "Copiar link com este código",
    remoteCode: "Código da TV",
    searchPh: "Buscar filmes ou canais...",
    searchBtn: "Buscar",
    searching: "Buscando na TV...",
    noResults: "Nenhum título encontrado na TV.",
    playing: "Enviado para a TV: ",
    tvOnline: "TV conectada",
    tvHint: "Para buscar filmes aqui, deixe Controle pelo Celular aberto na TV (Configurações → Controle pelo Celular).",
    back: "Voltar",
    mute: "Mudo",
    play: "Tocar",
    checkOkXt: "Conectado ({ms} ms)",
    checkExp: " · validade {d}",
    checkCon: " · conexões {a}/{m}",
    checkOkM3u: "Lista M3U válida ({ms} ms)",
    checkBadAuth: "Servidor respondeu, mas usuário ou senha foram recusados.",
    checkBadM3u: "O link respondeu (HTTP {s}), mas não parece uma lista M3U.",
    checkHttp: "Servidor respondeu com erro HTTP {s}.",
    checkTimeout: "Tempo esgotado — o servidor não respondeu.",
    checkUnreach: "Não foi possível conectar a este endereço.",
    errCode: "Digite os 6 caracteres mostrados na TV.",
    errHost: "Informe o endereço do servidor (ex.: meuservidor.com:8080).",
    errUser: "Obrigatório.",
    errPass: "Obrigatório.",
    errUrl: "Informe o link da lista M3U.",
    errEpg: "O link de EPG deve começar com http:// ou https://.",
    errNet: "Não foi possível conectar ao servidor. Tente novamente.",
    errQuery: "Digite pelo menos 2 letras para buscar.",
    note: "Privacidade: os dados de pareamento expiram em 5 min e são apagados assim que a TV lê. Testes e buscas não salvam credenciais.",
    open: "LibreTV é gratuito, código aberto e não fornece conteúdo."
  },
  es: {
    asideTitle: "Cómo funciona",
    step1: "En LibreTV en la TV, abre Ajustes → Vincular o Control por Celular.",
    step2: "Escanea el código QR o escribe el código de 6 caracteres.",
    step3: "Prueba tu servidor, envía la lista o busca una película para verla en la TV.",
    asideQr: "Apunta la cámara del celular para abrir esta página ya conectada.",
    sub: "Envía tu lista, prueba el servidor o elige una película para la TV.",
    navPair: "Enviar Lista",
    navRemote: "Control / Buscar",
    chipLabel: "TV:",
    edit: "Cambiar",
    code: "Código de la TV (6 caracteres)",
    shareLink: "Copiar enlace",
    linkCopied: "¡Enlace copiado!",
    host: "Servidor Xtream",
    user: "Usuario",
    pass: "Contraseña",
    show: "Ver",
    hide: "Ocultar",
    paste: "Pegar",
    url: "Enlace de la lista M3U / M3U8",
    detectText: "Se detectó un enlace Xtream. ¿Usar modo Xtream para categorías y sinopsis?",
    detectBtn: "Usar Xtream",
    optTitle: "Opciones (nombre, EPG XMLTV/JSON y TMDB)",
    name: "Nombre de la lista (opcional)",
    namePh: "Mi lista",
    epg: "Guía EPG — XMLTV (.xml) o JSON (opcional)",
    epgHint: "Déjalo vacío para usar el EPG nativo de Xtream.",
    tmdb: "Token de lectura de TMDB (opcional)",
    tmdbHint: "Agrega sinopsis e imágenes de episodios en la TV.",
    check: "Probar servidor",
    checking: "Probando...",
    send: "Enviar a la TV",
    sending: "Enviando...",
    doneTitle: "Lista enviada a la TV",
    doneBody: "La TV lee los datos en segundos y los borra al instante.",
    goRemote: "Buscar película / abrir control",
    sendAnother: "Enviar otra lista",
    copyLink: "Copiar enlace con este código",
    remoteCode: "Código de la TV",
    searchPh: "Buscar películas o canales...",
    searchBtn: "Buscar",
    searching: "Buscando en la TV...",
    noResults: "No se encontraron títulos en la TV.",
    playing: "Enviado a la TV: ",
    tvOnline: "TV conectada",
    tvHint: "Para buscar aquí, abre Control por Celular en tu TV (Ajustes → Control por Celular).",
    back: "Atrás",
    mute: "Silencio",
    play: "Ver",
    checkOkXt: "Conectado ({ms} ms)",
    checkExp: " · vence {d}",
    checkCon: " · conexiones {a}/{m}",
    checkOkM3u: "Lista M3U válida ({ms} ms)",
    checkBadAuth: "El servidor respondió, pero rechazó usuario o contraseña.",
    checkBadM3u: "El enlace respondió (HTTP {s}), pero no parece una lista M3U.",
    checkHttp: "El servidor devolvió error HTTP {s}.",
    checkTimeout: "Tiempo agotado: el servidor no respondió.",
    checkUnreach: "No se pudo conectar a esta dirección.",
    errCode: "Ingresa los 6 caracteres mostrados en la TV.",
    errHost: "Ingresa la dirección del servidor (ej.: miservidor.com:8080).",
    errUser: "Requerido.",
    errPass: "Requerido.",
    errUrl: "Ingresa el enlace de la lista M3U.",
    errEpg: "El enlace de EPG debe empezar con http:// o https://.",
    errNet: "No se pudo conectar al servidor. Inténtalo de nuevo.",
    errQuery: "Escribe al menos 2 letras para buscar.",
    note: "Privacidad: los datos expiran en 5 min y se borran al instante cuando la TV los lee. Pruebas y búsquedas no guardan credenciales.",
    open: "LibreTV es gratis, de código abierto y no proporciona contenido."
  },
  en: {
    asideTitle: "How it works",
    step1: "In LibreTV on your TV, open Settings → Pair or Phone Remote.",
    step2: "Scan the QR code on screen or enter the 6-character code.",
    step3: "Test your server, send your playlist, or search a movie to play on TV.",
    asideQr: "Scan with your phone camera to open this page pre-paired.",
    sub: "Send your playlist, test your server, or pick a movie to play on TV.",
    navPair: "Send Playlist",
    navRemote: "Remote / Search",
    chipLabel: "TV:",
    edit: "Change",
    code: "TV Code (6 characters)",
    shareLink: "Copy link",
    linkCopied: "Link copied!",
    host: "Xtream Server",
    user: "Username",
    pass: "Password",
    show: "Show",
    hide: "Hide",
    paste: "Paste",
    url: "M3U / M3U8 Playlist URL",
    detectText: "Xtream link detected. Switch to Xtream mode for categories and metadata?",
    detectBtn: "Use Xtream",
    optTitle: "Options (name, XMLTV/JSON EPG & TMDB)",
    name: "Playlist name (optional)",
    namePh: "My Playlist",
    epg: "EPG Guide — XMLTV (.xml) or JSON (optional)",
    epgHint: "Leave blank to use your Xtream server's built-in EPG.",
    tmdb: "TMDB read access token (optional)",
    tmdbHint: "Adds synopses and episode stills on the TV.",
    check: "Test server",
    checking: "Testing...",
    send: "Send to TV",
    sending: "Sending...",
    doneTitle: "Playlist sent to TV",
    doneBody: "Your TV reads these details in seconds and deletes them immediately.",
    goRemote: "Pick a movie / open remote",
    sendAnother: "Send another playlist",
    copyLink: "Copy link with this code",
    remoteCode: "TV Code",
    searchPh: "Search movies or channels...",
    searchBtn: "Search",
    searching: "Searching on TV...",
    noResults: "No matching titles found on TV.",
    playing: "Sent to TV: ",
    tvOnline: "TV connected",
    tvHint: "To search your library here, open Phone Remote on your TV (Settings → Phone Remote).",
    back: "Back",
    mute: "Mute",
    play: "Play",
    checkOkXt: "Connected ({ms} ms)",
    checkExp: " · expires {d}",
    checkCon: " · connections {a}/{m}",
    checkOkM3u: "Valid M3U playlist ({ms} ms)",
    checkBadAuth: "Server reachable, but username or password was rejected.",
    checkBadM3u: "Link responded (HTTP {s}), but does not look like an M3U playlist.",
    checkHttp: "Server returned HTTP {s}.",
    checkTimeout: "Timed out — server did not respond.",
    checkUnreach: "Could not reach this address.",
    errCode: "Enter the 6 characters shown on your TV.",
    errHost: "Enter a server address (e.g. provider.example:8080).",
    errUser: "Required.",
    errPass: "Required.",
    errUrl: "Enter an M3U playlist link.",
    errEpg: "EPG URL must start with http:// or https://.",
    errNet: "Could not reach the server. Please try again.",
    errQuery: "Type at least 2 characters to search.",
    note: "Privacy: pairing details expire in 5 min and delete on first TV read. Checks and searches never save credentials.",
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
let nav = "pair";
let detectedXtream = null;
let lastSentCode = "";
let countdownTimer = null;
let sending = false;
let checking = false;
let sessionTimer = null;
let qrPaired = false;

function formatCode(raw) {
  const clean = String(raw || "").replace(/[^A-Za-z0-9]/g, "").toUpperCase().slice(0, 6);
  return clean.length > 3 ? clean.slice(0, 3) + "-" + clean.slice(3) : clean;
}
function cleanCode(raw) {
  return String(raw || "").replace(/[^A-Za-z0-9]/g, "").toUpperCase();
}
function activeCode() {
  const c = cleanCode($("code").value || $("remoteCode").value || lastSentCode);
  return c.length === 6 ? c : "";
}
function splitProto(raw, selectEl) {
  const trimmed = String(raw || "").trim();
  const low = trimmed.toLowerCase();
  if (low.startsWith("https://")) {
    selectEl.value = "https://";
    return trimmed.slice(8);
  }
  if (low.startsWith("http://")) {
    selectEl.value = "http://";
    return trimmed.slice(7);
  }
  return trimmed;
}
function fullUrl(inputEl, selectEl) {
  const val = splitProto(inputEl.value, selectEl);
  if (!val) return "";
  return selectEl.value + val;
}
function isHttpUrl(val) {
  try {
    const u = new URL(val);
    return (u.protocol === "http:" || u.protocol === "https:") && Boolean(u.hostname);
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
      return { proto: u.protocol + "//", host: u.host, user, pass };
    }
  } catch {}
  return null;
}
function setMsg(id, text, kind) {
  const el = $(id);
  el.textContent = text || "";
  el.className = "msg" + (kind ? " " + kind : "");
}
function clearErrors() {
  ["errCode", "errHost", "errUser", "errPass", "errUrl", "errEpg"].forEach((id) => ($(id).textContent = ""));
  ["code", "host", "user", "pass", "url", "epg"].forEach((id) => $(id).classList.remove("invalid"));
  setMsg("msg", "", "");
}
function setFieldErr(fieldId, errId, text) {
  $(fieldId).classList.add("invalid");
  $(errId).textContent = text;
}
function syncCodeChip() {
  const c = cleanCode($("code").value);
  if (qrPaired && c.length === 6) {
    $("codeChip").classList.remove("hidden");
    $("chipCode").textContent = formatCode(c);
    $("codeField").classList.add("hidden");
    $("remoteCodeWrap").classList.add("hidden");
    $("remoteCode").value = formatCode(c);
    $("asideQr").src = "/api/qr?code=" + c;
  } else {
    $("codeChip").classList.add("hidden");
    $("codeField").classList.remove("hidden");
    $("remoteCodeWrap").classList.remove("hidden");
    if (c.length === 6) $("asideQr").src = "/api/qr?code=" + c;
  }
}
function setLang(l) {
  lang = l;
  document.documentElement.lang = l === "pt" ? "pt-BR" : l;
  ["pt", "es", "en"].forEach((k) => $("l-" + k).classList.toggle("on", k === l));
  const d = T[l];
  $("tAsideTitle").textContent = d.asideTitle;
  $("tStep1").textContent = d.step1;
  $("tStep2").textContent = d.step2;
  $("tStep3").textContent = d.step3;
  $("tAsideQr").textContent = d.asideQr;
  $("tSub").textContent = d.sub;
  $("nav-pair").textContent = d.navPair;
  $("nav-remote").textContent = d.navRemote;
  $("tChipLabel").textContent = d.chipLabel;
  $("btnEditCode").textContent = d.edit;
  $("tCode").textContent = d.code;
  $("btnShareLink").textContent = d.shareLink;
  $("tHost").textContent = d.host;
  $("tUser").textContent = d.user;
  $("tPass").textContent = d.pass;
  $("btnTogglePass").textContent = $("pass").type === "password" ? d.show : d.hide;
  $("btnPasteHost").textContent = d.paste;
  $("btnPasteUrl").textContent = d.paste;
  $("tUrl").textContent = d.url;
  $("tDetectText").textContent = d.detectText;
  $("btnConvertXtream").textContent = d.detectBtn;
  $("tOptTitle").textContent = d.optTitle;
  $("tName").textContent = d.name;
  $("name").placeholder = d.namePh;
  $("tEpg").textContent = d.epg;
  $("tEpgHint").textContent = d.epgHint;
  $("tTmdb").textContent = d.tmdb;
  $("tTmdbHint").textContent = d.tmdbHint;
  $("btnCheck").textContent = checking ? d.checking : d.check;
  $("btnSend").textContent = sending ? d.sending : d.send;
  $("tDoneTitle").textContent = d.doneTitle;
  $("tDoneBody").textContent = d.doneBody;
  $("btnGoRemote").textContent = d.goRemote;
  $("btnSendAnother").textContent = d.sendAnother;
  $("btnCopyAgain").textContent = d.copyLink;
  $("tRemoteCode").textContent = d.remoteCode;
  $("searchQuery").placeholder = d.searchPh;
  $("btnSearch").textContent = d.searchBtn;
  $("kBack").textContent = d.back;
  $("kMute").textContent = d.mute;
  $("tNote").textContent = d.note;
  $("tOpen").textContent = d.open;
  if (!$("remoteStatus").dataset.online) $("remoteStatus").textContent = d.tvHint;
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
  $("checkBox").classList.add("hidden");
  clearErrors();
}
function setNav(n) {
  nav = n;
  const isPair = n === "pair";
  $("nav-pair").classList.toggle("on", isPair);
  $("nav-pair").setAttribute("aria-selected", String(isPair));
  $("nav-remote").classList.toggle("on", !isPair);
  $("nav-remote").setAttribute("aria-selected", String(!isPair));
  $("formPanel").classList.toggle("hidden", !isPair || !$("donePanel").classList.contains("hidden"));
  $("remotePanel").classList.toggle("hidden", isPair);
  if (!isPair) {
    $("donePanel").classList.add("hidden");
    const c = activeCode();
    if (c) $("remoteCode").value = formatCode(c);
    pollSession();
  }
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
async function pollSession() {
  const c = activeCode();
  const d = T[lang];
  if (!c) {
    $("chipLive").classList.add("hidden");
    $("remoteStatus").dataset.online = "";
    $("remoteStatus").textContent = d.tvHint;
    return;
  }
  try {
    const r = await fetch("/api/session/" + c);
    if (r.status === 200) {
      const s = await r.json();
      $("chipLive").classList.remove("hidden");
      $("remoteStatus").dataset.online = "1";
      const parts = [d.tvOnline];
      if (s.filmes > 0) parts.push(s.filmes + " VOD");
      if (s.series > 0) parts.push(s.series + " Series");
      if (s.canais > 0) parts.push(s.canais + " Live");
      $("remoteStatus").textContent = parts.join(" · ");
      return;
    }
  } catch {}
  $("chipLive").classList.add("hidden");
  $("remoteStatus").dataset.online = "";
  $("remoteStatus").textContent = d.tvHint;
}
function renderCheckError(data) {
  const d = T[lang];
  const e = data && data.error;
  if (e === "auth_failed") return d.checkBadAuth;
  if (e === "not_m3u") return d.checkBadM3u.replace("{s}", String(data.status || "?"));
  if (e === "http_error") return d.checkHttp.replace("{s}", String(data.status || "?"));
  if (e === "timeout") return d.checkTimeout;
  if (e === "invalid_url" || e === "blocked_host") return mode === "xtream" ? d.errHost : d.errUrl;
  return d.checkUnreach;
}
async function runCheck() {
  if (checking) return;
  clearErrors();
  const d = T[lang];
  let payload;
  if (mode === "xtream") {
    const host = fullUrl($("host"), $("hostProto")).replace(/\\/+$/, "");
    const user = $("user").value.trim();
    const pass = $("pass").value.trim();
    if (!isHttpUrl(host)) { setFieldErr("host", "errHost", d.errHost); return; }
    if (!user) { setFieldErr("user", "errUser", d.errUser); return; }
    if (!pass) { setFieldErr("pass", "errPass", d.errPass); return; }
    payload = { mode, host, user, pass };
  } else {
    const m3uUrl = fullUrl($("url"), $("urlProto"));
    if (!isHttpUrl(m3uUrl)) { setFieldErr("url", "errUrl", d.errUrl); return; }
    payload = { mode, url: m3uUrl };
  }
  checking = true;
  $("btnCheck").disabled = true;
  $("btnCheck").textContent = d.checking;
  const box = $("checkBox");
  box.classList.add("hidden");
  try {
    const r = await fetch("/api/check", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(payload),
    });
    const j = await r.json().catch(() => ({}));
    box.classList.remove("hidden", "ok", "err");
    if (j.ok) {
      box.classList.add("ok");
      let txt = mode === "xtream"
        ? d.checkOkXt.replace("{ms}", String(j.latencyMs || 0))
        : d.checkOkM3u.replace("{ms}", String(j.latencyMs || 0));
      if (j.expDate) txt += d.checkExp.replace("{d}", j.expDate);
      if (j.maxCons) txt += d.checkCon.replace("{a}", j.activeCons || "0").replace("{m}", j.maxCons);
      box.textContent = "✓ " + txt;
    } else {
      box.classList.add("err");
      box.textContent = "✗ " + renderCheckError(j);
    }
  } catch {
    box.classList.remove("hidden", "ok");
    box.classList.add("err");
    box.textContent = "✗ " + d.checkUnreach;
  } finally {
    checking = false;
    $("btnCheck").disabled = false;
    $("btnCheck").textContent = T[lang].check;
  }
}
async function sendCmd(cmd) {
  const c = activeCode();
  if (!c) { setMsg("remoteMsg", T[lang].errCode, "err"); return false; }
  const r = await fetch("/api/cmd/" + c, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(cmd),
  });
  return r.ok;
}
function renderResults(items) {
  const box = $("remoteResults");
  box.innerHTML = "";
  const d = T[lang];
  if (!items || items.length === 0) {
    setMsg("remoteMsg", d.noResults, "");
    return;
  }
  setMsg("remoteMsg", "", "");
  for (const it of items) {
    const row = document.createElement("div");
    row.className = "res-item";
    if (it.poster) {
      const img = document.createElement("img");
      img.src = it.poster;
      img.alt = "";
      img.referrerPolicy = "no-referrer";
      img.loading = "lazy";
      row.appendChild(img);
    } else {
      const ph = document.createElement("div");
      ph.className = "res-ph";
      row.appendChild(ph);
    }
    const info = document.createElement("div");
    info.style.minWidth = "0";
    const title = document.createElement("div");
    title.className = "res-title";
    title.textContent = it.title;
    const meta = document.createElement("div");
    meta.className = "res-meta";
    const parts = [it.section === "canais" ? "Live" : it.section === "series" ? "Series" : "Movie"];
    if (it.year) parts.push(it.year);
    if (it.rating) parts.push("★ " + it.rating);
    if (it.group) parts.push(it.group);
    meta.textContent = parts.join(" · ");
    info.appendChild(title);
    info.appendChild(meta);
    row.appendChild(info);

    const btn = document.createElement("button");
    btn.type = "button";
    btn.className = "res-play";
    btn.textContent = d.play;
    btn.addEventListener("click", async () => {
      const ok = await sendCmd({
        action: "play",
        section: it.section,
        sourceId: it.sourceId,
        streamId: it.streamId,
        seriesId: it.seriesId,
        title: it.title,
      });
      if (ok) setMsg("remoteMsg", d.playing + it.title, "ok");
    });
    row.appendChild(btn);
    box.appendChild(row);
  }
}

["pt", "es", "en"].forEach((k) => $("l-" + k).addEventListener("click", () => setLang(k)));
$("m-xtream").addEventListener("click", () => setMode("xtream"));
$("m-m3u").addEventListener("click", () => setMode("m3u"));
$("nav-pair").addEventListener("click", () => setNav("pair"));
$("nav-remote").addEventListener("click", () => setNav("remote"));
$("btnCheck").addEventListener("click", runCheck);
$("btnEditCode").addEventListener("click", () => { qrPaired = false; syncCodeChip(); $("code").focus(); });

$("code").addEventListener("input", () => {
  $("code").value = formatCode($("code").value);
  $("errCode").textContent = "";
  $("code").classList.remove("invalid");
  $("remoteCode").value = $("code").value;
  if (cleanCode($("code").value).length === 6) $("asideQr").src = "/api/qr?code=" + cleanCode($("code").value);
});
$("remoteCode").addEventListener("input", () => {
  $("remoteCode").value = formatCode($("remoteCode").value);
  $("code").value = $("remoteCode").value;
  if (cleanCode($("remoteCode").value).length === 6) pollSession();
});
$("host").addEventListener("input", () => {
  const stripped = splitProto($("host").value, $("hostProto"));
  if (stripped !== $("host").value) $("host").value = stripped;
  $("errHost").textContent = "";
  $("host").classList.remove("invalid");
  $("checkBox").classList.add("hidden");
});
$("url").addEventListener("input", () => {
  const stripped = splitProto($("url").value, $("urlProto"));
  if (stripped !== $("url").value) $("url").value = stripped;
  $("errUrl").textContent = "";
  $("url").classList.remove("invalid");
  $("checkBox").classList.add("hidden");
  const full = fullUrl($("url"), $("urlProto"));
  detectedXtream = detectXtreamFromM3U(full);
  $("xtreamDetect").classList.toggle("hidden", !detectedXtream);
});
$("btnConvertXtream").addEventListener("click", () => {
  if (!detectedXtream) return;
  $("hostProto").value = detectedXtream.proto;
  $("host").value = detectedXtream.host;
  $("user").value = detectedXtream.user;
  $("pass").value = detectedXtream.pass;
  $("xtreamDetect").classList.add("hidden");
  setMode("xtream");
});
$("btnTogglePass").addEventListener("click", () => {
  const show = $("pass").type === "password";
  $("pass").type = show ? "text" : "password";
  $("btnTogglePass").textContent = show ? T[lang].hide : T[lang].show;
});
$("btnShareLink").addEventListener("click", () => copyPairLink($("code").value, "msg"));
$("btnCopyAgain").addEventListener("click", () => copyPairLink(lastSentCode, "doneMsg"));
$("btnGoRemote").addEventListener("click", () => setNav("remote"));
$("btnSendAnother").addEventListener("click", () => {
  if (countdownTimer) clearInterval(countdownTimer);
  $("donePanel").classList.add("hidden");
  $("formPanel").classList.remove("hidden");
  if (!qrPaired) $("code").value = "";
  setMsg("msg", "", "");
  setMsg("doneMsg", "", "");
});

if (navigator.clipboard && typeof navigator.clipboard.readText === "function") {
  $("btnPasteHost").classList.remove("hidden");
  $("btnPasteUrl").classList.remove("hidden");
  $("btnPasteHost").addEventListener("click", async () => {
    try {
      $("host").value = (await navigator.clipboard.readText()).trim();
      $("host").dispatchEvent(new Event("input"));
    } catch {}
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
  clearErrors();
  const d = T[lang];

  const c = cleanCode($("code").value);
  if (c.length !== 6) {
    setFieldErr("code", "errCode", d.errCode);
    if (!qrPaired) $("code").focus();
    return;
  }
  const epgVal = $("epg").value.trim();
  if (epgVal && !isHttpUrl(epgVal)) {
    $("optDetails").open = true;
    setFieldErr("epg", "errEpg", d.errEpg);
    return;
  }

  let payload;
  if (mode === "xtream") {
    const host = fullUrl($("host"), $("hostProto")).replace(/\\/+$/, "");
    const user = $("user").value.trim();
    const pass = $("pass").value.trim();
    if (!isHttpUrl(host)) { setFieldErr("host", "errHost", d.errHost); $("host").focus(); return; }
    if (!user) { setFieldErr("user", "errUser", d.errUser); $("user").focus(); return; }
    if (!pass) { setFieldErr("pass", "errPass", d.errPass); $("pass").focus(); return; }
    payload = { mode, name: $("name").value.trim(), host, user, pass, epgUrl: epgVal, tmdbToken: $("tmdbToken").value.trim() };
  } else {
    const m3uUrl = fullUrl($("url"), $("urlProto"));
    if (!isHttpUrl(m3uUrl)) { setFieldErr("url", "errUrl", d.errUrl); $("url").focus(); return; }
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
    if (!r.ok) { setMsg("msg", j.error || d.errNet, "err"); return; }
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

$("searchForm").addEventListener("submit", async (ev) => {
  ev.preventDefault();
  const d = T[lang];
  const q = $("searchQuery").value.trim();
  const c = activeCode();
  if (!c) { setMsg("remoteMsg", d.errCode, "err"); return; }
  if (q.length < 2) { setMsg("remoteMsg", d.errQuery, "err"); return; }
  $("remoteResults").innerHTML = "";
  setMsg("remoteMsg", d.searching, "");
  const ok = await sendCmd({ action: "search", query: q });
  if (!ok) { setMsg("remoteMsg", d.errNet, "err"); return; }
  for (let i = 0; i < 12; i++) {
    await new Promise((res) => setTimeout(res, 1000));
    try {
      const r = await fetch("/api/results/" + c);
      if (r.status === 200) {
        const data = await r.json();
        renderResults(data.items || []);
        return;
      }
    } catch {}
  }
  setMsg("remoteMsg", d.tvHint, "");
});

document.querySelectorAll("[data-k]").forEach((btn) => {
  btn.addEventListener("click", () => sendCmd({ action: "key", key: btn.dataset.k }));
});

const qs = new URLSearchParams(location.search);
const qsCode = qs.get("code");
if (qsCode && cleanCode(qsCode).length === 6) {
  $("code").value = formatCode(qsCode);
  $("remoteCode").value = formatCode(qsCode);
  qrPaired = true;
}
setMode("xtream");
setLang(lang);
syncCodeChip();
if (qs.get("tab") === "remote") setNav("remote");
if (qrPaired) pollSession();
sessionTimer = setInterval(() => { if (nav === "remote" && activeCode()) pollSession(); }, 15000);
</script>
</body>
</html>`;

const LOGO_JPG_B64 = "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";
