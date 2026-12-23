/**
 * OpenSofa Companion Worker — Pairing, QR PNG, Server Check & Phone Remote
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
  "pause",
  "resume",
  "replay",
  "fwd",
  "ch_up",
  "ch_down",
  "mute",
]);
const ALLOWED_SECTIONS = new Set(["canais", "filmes", "series"]);
const ALLOWED_BROWSE = new Set(["canais", "filmes", "series", "musica", "favorites", "recents", "continue"]);
const BUCKET_RE = /^[a-z0-9._-]{1,32}$/;
const TOKEN_RE = /^[A-Za-z0-9_-]{12,64}$/;
const MAX_PAIR_BYTES = 8192;
const MAX_CHECK_BYTES = 4096;
const MAX_CMD_BYTES = 2048;
const MAX_RESULTS_BYTES = 40960;
const MAX_SESSION_BYTES = 2048;
const MAX_EVENT_BYTES = 512;

const BASE_SECURITY_HEADERS = {
  "X-Content-Type-Options": "nosniff",
  "Referrer-Policy": "no-referrer",
  "X-Frame-Options": "DENY",
};

const HTML_SECURITY_HEADERS = {
  ...BASE_SECURITY_HEADERS,
  "Permissions-Policy": "camera=(self), microphone=(), geolocation=()",
  "Content-Security-Policy":
    "default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; img-src 'self' data: https: http:; connect-src 'self'; base-uri 'none'; form-action 'self'",
};

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const cors = {
      ...BASE_SECURITY_HEADERS,
      "Access-Control-Allow-Origin": "*",
      "Access-Control-Allow-Methods": "GET, POST, DELETE, HEAD, OPTIONS",
      "Access-Control-Allow-Headers": "Content-Type, Authorization, X-Companion-Token",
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

    // Per-IP request limits (see [[ratelimits]] in wrangler.toml). /api/check makes
    // this Worker contact other servers, so it gets its own, much lower limit.
    if (url.pathname.startsWith("/api/") && !(await withinLimit(env, url.pathname, request))) {
      return json({ error: "Too many requests" }, 429, { ...cors, "Retry-After": "60" });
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

    // Crisp 8-bit PNG QR code for Roku Poster nodes (no third-party API calls).
    // Optional `t` token is placed in the URL fragment (#t=...) so it never hits HTTP logs/Referers.
    if (url.pathname === "/api/qr" && isRead) {
      const rawCode = String(url.searchParams.get("code") || "")
        .replace(/-/g, "")
        .toUpperCase();
      const rawTok = String(url.searchParams.get("t") || "").trim();
      const tab = url.searchParams.get("tab") === "remote" ? "&tab=remote" : "";
      let target = `${url.origin}/`;
      if (CODE_RE.test(rawCode)) {
        target = `${url.origin}/?code=${rawCode}${tab}`;
        if (TOKEN_RE.test(rawTok)) target += `#t=${rawTok}`;
      }
      const png = renderQrPng(target, 5, 4);
      return new Response(request.method === "HEAD" ? null : png, {
        status: 200,
        headers: {
          ...cors,
          "Content-Type": "image/png",
          "Content-Length": String(png.byteLength),
          "Cache-Control": TOKEN_RE.test(rawTok) ? "no-store" : "public, max-age=86400",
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

        const companionToken = randomToken();
        const tokenHash = await sha256Hex(companionToken);
        payload.companionToken = companionToken;
        await env.PAIR_KV.put(key, JSON.stringify(payload), { expirationTtl: 300 });
        // Pre-seed authenticated session so only this pairing browser holds the token.
        await env.PAIR_KV.put(
          `sess:${code}`,
          JSON.stringify({ active: false, pending: true, tokenHash, ts: Date.now() }),
          { expirationTtl: 300 }
        );
        return json({ ok: true, code, ttlSeconds: 300, companionToken }, 200, cors);
      }

      if (request.method === "GET") {
        const raw = await env.PAIR_KV.get(key);
        if (!raw) return new Response(null, { status: 204, headers: cors });
        await env.PAIR_KV.delete(key);
        return rawJson(raw, cors);
      }
    }

    // Authenticated remote command queue (phone -> TV, 60s TTL, deleted on first TV read).
    const cmdMatch = url.pathname.match(/^\/api\/cmd\/([A-Za-z0-9-]+)$/);
    if (cmdMatch) {
      const code = normalizeCode(cmdMatch[1]);
      if (!code) return json({ error: "Invalid code" }, 400, cors);
      const auth = await verifySessionAuth(env, code, request);
      if (!auth.ok) return json({ error: auth.error }, auth.status, cors);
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
        } else if (action === "browse") {
          const section = String(body.section || "filmes").trim().toLowerCase();
          if (!ALLOWED_BROWSE.has(section)) return json({ error: "Invalid section" }, 400, cors);
          const hasIdx = body.categoryIdx !== undefined && body.categoryIdx !== null && body.categoryIdx !== "";
          const parsedIdx = hasIdx ? parseInt(body.categoryIdx, 10) : -1;
          cmd = {
            action: "browse",
            section,
            categoryIdx: Number.isNaN(parsedIdx) ? -1 : Math.max(-1, parsedIdx),
            ts: Date.now(),
          };
        } else if (action === "series_detail") {
          const seriesId = String(body.seriesId || "").trim().slice(0, 80);
          if (!seriesId) return json({ error: "Series ID required" }, 400, cors);
          cmd = {
            action: "series_detail",
            sourceId: String(body.sourceId || "").trim().slice(0, 40),
            seriesId,
            title: String(body.title || "").trim().slice(0, 120),
            ts: Date.now(),
          };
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
        } else if (action === "select_profile") {
          cmd = { action: "select_profile", profileId: String(body.profileId || "").trim().slice(0, 40), ts: Date.now() };
        } else if (action === "create_profile") {
          const name = String(body.name || "").trim().slice(0, 32);
          if (!name) return json({ error: "Profile name required" }, 400, cors);
          cmd = { action: "create_profile", name, ts: Date.now() };
        } else if (action === "delete_profile") {
          const profileId = String(body.profileId || "").trim().slice(0, 40);
          if (!profileId) return json({ error: "Cannot delete primary profile" }, 400, cors);
          cmd = { action: "delete_profile", profileId, ts: Date.now() };
        } else if (action === "disconnect") {
          cmd = { action: "disconnect", ts: Date.now() };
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

    // Authenticated remote results (TV -> phone, metadata only, 60s TTL, deleted on read).
    const resMatch = url.pathname.match(/^\/api\/results\/([A-Za-z0-9-]+)$/);
    if (resMatch) {
      const code = normalizeCode(resMatch[1]);
      if (!code) return json({ error: "Invalid code" }, 400, cors);
      const auth = await verifySessionAuth(env, code, request);
      if (!auth.ok) return json({ error: auth.error }, auth.status, cors);
      const key = `res:${code}`;

      if (request.method === "POST") {
        const body = await readJsonLimited(request, MAX_RESULTS_BYTES);
        if (body === null) return json({ error: "Invalid JSON" }, 400, cors);
        if (body === "too_large") return json({ error: "Payload too large" }, 413, cors);
        const kind = ["items", "categories", "series"].includes(body.kind) ? body.kind : "items";
        const sanitizeItem = (it) => ({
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
          plot: String(it.plot || "").trim().slice(0, 360),
          group: String(it.group || "").trim().slice(0, 60),
          nowText: String(it.nowText || "").trim().slice(0, 120),
          season: String(it.season || "").trim().slice(0, 12),
          episode: String(it.episode || "").trim().slice(0, 12),
          duration: String(it.duration || "").trim().slice(0, 24),
        });
        const items = (Array.isArray(body.items) ? body.items.slice(0, 36) : [])
          .filter((it) => it && typeof it === "object")
          .map(sanitizeItem)
          .filter((it) => it.title);
        const categories = (Array.isArray(body.categories) ? body.categories.slice(0, 80) : [])
          .filter((c) => c && typeof c === "object")
          .map((c) => ({
            idx: Math.max(0, parseInt(c.idx || 0, 10) || 0),
            title: String(c.title || "").trim().slice(0, 80),
            count: Math.max(0, parseInt(c.count || 0, 10) || 0),
          }))
          .filter((c) => c.title);
        const out = {
          kind,
          query: String(body.query || "").trim().slice(0, 80),
          section: String(body.section || "").trim().slice(0, 24),
          title: String(body.title || "").trim().slice(0, 120),
          plot: String(body.plot || "").trim().slice(0, 420),
          poster: isValidHttpUrl(String(body.poster || "")) ? String(body.poster).slice(0, 320) : "",
          items,
          categories,
          ts: Date.now(),
        };
        await env.PAIR_KV.put(key, JSON.stringify(out), { expirationTtl: 60 });
        return json({ ok: true, count: items.length || categories.length }, 200, cors);
      }

      if (request.method === "GET") {
        const raw = await env.PAIR_KV.get(key);
        if (!raw) return new Response(null, { status: 204, headers: cors });
        await env.PAIR_KV.delete(key);
        return rawJson(raw, cors);
      }
    }

    // Authenticated TV companion session heartbeat (900s TTL, no secrets stored in plaintext).
    const sessMatch = url.pathname.match(/^\/api\/session\/([A-Za-z0-9-]+)$/);
    if (sessMatch) {
      const code = normalizeCode(sessMatch[1]);
      if (!code) return json({ error: "Invalid code" }, 400, cors);
      const key = `sess:${code}`;

      if (request.method === "DELETE") {
        const auth = await verifySessionAuth(env, code, request);
        if (!auth.ok) return json({ error: auth.error }, auth.status, cors);
        await env.PAIR_KV.delete(key);
        await env.PAIR_KV.delete(`cmd:${code}`);
        await env.PAIR_KV.delete(`res:${code}`);
        return json({ ok: true, active: false }, 200, cors);
      }

      if (request.method === "POST") {
        const token = String(request.headers.get("X-Companion-Token") || "").trim();
        if (!TOKEN_RE.test(token)) return json({ error: "missing_token" }, 401, cors);
        const tokenHash = await sha256Hex(token);
        const existingRaw = await env.PAIR_KV.get(key);
        if (existingRaw) {
          const existing = JSON.parse(existingRaw);
          if (existing.tokenHash && !safeEqual(existing.tokenHash, tokenHash)) {
            return json({ error: "unauthorized" }, 401, cors);
          }
        }
        const body = await readJsonLimited(request, MAX_SESSION_BYTES);
        if (body === null) return json({ error: "Invalid JSON" }, 400, cors);
        if (body === "too_large") return json({ error: "Payload too large" }, 413, cors);
        if (body.active === false) {
          await env.PAIR_KV.delete(key);
          await env.PAIR_KV.delete(`cmd:${code}`);
          await env.PAIR_KV.delete(`res:${code}`);
          return json({ ok: true, active: false }, 200, cors);
        }
        const profiles = (Array.isArray(body.profiles) ? body.profiles.slice(0, 4) : [])
          .filter((p) => p && typeof p === "object")
          .map((p) => ({
            id: String(p.id ?? "").slice(0, 40),
            name: String(p.name || "Principal").trim().slice(0, 32),
          }));
        const np = body.nowPlaying && typeof body.nowPlaying === "object"
          ? {
              title: String(body.nowPlaying.title || "").trim().slice(0, 120),
              section: String(body.nowPlaying.section || "").trim().slice(0, 24),
              state: String(body.nowPlaying.state || "").trim().slice(0, 24),
              pos: Math.max(0, parseInt(body.nowPlaying.pos || 0, 10) || 0),
              dur: Math.max(0, parseInt(body.nowPlaying.dur || 0, 10) || 0),
              poster: isValidHttpUrl(String(body.nowPlaying.poster || ""))
                ? String(body.nowPlaying.poster).slice(0, 320)
                : "",
            }
          : null;
        const sess = {
          active: true,
          pending: false,
          tokenHash,
          deviceName: String(body.deviceName || "Roku TV").trim().slice(0, 60),
          view: String(body.view || "").trim().slice(0, 32),
          activeProfileId: String(body.activeProfileId ?? "").slice(0, 40),
          profiles,
          canais: Math.max(0, parseInt(body.canais || 0, 10) || 0),
          filmes: Math.max(0, parseInt(body.filmes || 0, 10) || 0),
          series: Math.max(0, parseInt(body.series || 0, 10) || 0),
          nowPlaying: np && np.title ? np : null,
          ts: Date.now(),
        };
        await env.PAIR_KV.put(key, JSON.stringify(sess), { expirationTtl: 900 });
        return json({ ok: true, active: true }, 200, cors);
      }

      if (request.method === "GET") {
        const raw = await env.PAIR_KV.get(key);
        if (!raw) return new Response(null, { status: 204, headers: cors });
        const sess = JSON.parse(raw);
        const token = String(request.headers.get("X-Companion-Token") || "").trim();
        if (!TOKEN_RE.test(token)) {
          return json({ ok: false, error: "unauthorized" }, 401, cors);
        }
        const tokenHash = await sha256Hex(token);
        if (!sess.tokenHash || !safeEqual(sess.tokenHash, tokenHash)) {
          return json({ ok: false, error: "unauthorized" }, 401, cors);
        }
        const { tokenHash: _omit, ...safe } = sess;
        return json(safe, 200, cors);
      }
    }

    return new Response("Not found", { status: 404, headers: BASE_SECURITY_HEADERS });
  },
};

function normalizeCode(raw) {
  const clean = String(raw || "").replace(/-/g, "").toUpperCase();
  return CODE_RE.test(clean) ? clean : "";
}

function randomToken() {
  const alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789_-";
  const bytes = new Uint8Array(24);
  crypto.getRandomValues(bytes);
  let out = "";
  for (let i = 0; i < bytes.length; i++) out += alphabet[bytes[i] % alphabet.length];
  return out;
}

async function sha256Hex(input) {
  const buf = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(input));
  return Array.from(new Uint8Array(buf))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function safeEqual(a, b) {
  if (typeof a !== "string" || typeof b !== "string" || a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

async function verifySessionAuth(env, code, request) {
  const raw = await env.PAIR_KV.get(`sess:${code}`);
  if (!raw) return { ok: false, status: 404, error: "session_expired" };
  let sess;
  try {
    sess = JSON.parse(raw);
  } catch {
    return { ok: false, status: 404, error: "session_expired" };
  }
  const token = String(request.headers.get("X-Companion-Token") || "").trim();
  if (!TOKEN_RE.test(token)) return { ok: false, status: 401, error: "unauthorized" };
  const tokenHash = await sha256Hex(token);
  if (!sess.tokenHash || !safeEqual(sess.tokenHash, tokenHash)) {
    return { ok: false, status: 401, error: "unauthorized" };
  }
  return { ok: true, session: sess };
}

function isValidHttpUrl(value) {
  try {
    const parsed = new URL(value);
    return parsed.protocol === "http:" || parsed.protocol === "https:";
  } catch {
    return false;
  }
}

async function withinLimit(env, pathname, request) {
  const limiter = pathname === "/api/check" ? env.CHECK_LIMIT : env.API_LIMIT;
  if (!limiter) return true;
  const { success } = await limiter.limit({ key: clientKey(request.headers.get("CF-Connecting-IP") || "unknown") });
  return success;
}

// One IPv6 customer usually owns a whole /64, so the limit counts the /64.
function clientKey(ip) {
  if (!ip.includes(":")) return ip;
  const [head, tail] = ip.toLowerCase().split("::");
  const left = head ? head.split(":") : [];
  const right = tail ? tail.split(":") : [];
  const gap = tail === undefined ? 0 : Math.max(0, 8 - left.length - right.length);
  const groups = [...left, ...Array(gap).fill("0"), ...right].map((g) => g.replace(/^0+(?=.)/, ""));
  return groups.slice(0, 4).join(":") + "::/64";
}

// Follows redirects by hand so every hop goes through isBlockedHost, not only the first URL.
async function fetchChecked(rawUrl, init) {
  let target = rawUrl;
  for (let hop = 0; hop < 5; hop++) {
    if (!isValidHttpUrl(target) || isBlockedHost(target)) throw new Error("blocked_host");
    const res = await fetch(target, { ...init, redirect: "manual" });
    const location = res.headers.get("Location");
    if (res.status < 300 || res.status > 399 || !location) return res;
    target = new URL(location, target).toString();
  }
  throw new Error("too_many_redirects");
}

function isBlockedHost(rawUrl) {
  let u;
  try {
    u = new URL(rawUrl);
  } catch {
    return true;
  }
  const h = u.hostname.toLowerCase().replace(/^\[|\]$/g, "").replace(/\.+$/, "");
  if (!h || h === "localhost" || h.endsWith(".local") || h.endsWith(".internal")) return true;
  // IPv6 literal: only global unicast (2000::/3). This drops loopback, link-local,
  // unique-local, multicast, IPv4-mapped and NAT64 addresses.
  if (h.includes(":")) return !/^[23][0-9a-f]{3}:/.test(h) || h.startsWith("2002:");
  const ipv4 = h.match(/^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/);
  if (ipv4) {
    const a = parseInt(ipv4[1], 10);
    const b = parseInt(ipv4[2], 10);
    if (a === 0 || a === 10 || a === 127 || a >= 224) return true;
    if (a === 100 && b >= 64 && b <= 127) return true;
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
      const res = await fetchChecked(apiUrl, { headers: reqHeaders, signal: ac.signal });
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
    const res = await fetchChecked(m3uUrl, {
      headers: { ...reqHeaders, Range: "bytes=0-2047" },
      signal: ac.signal,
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
<meta name="theme-color" content="#08090e" />
<meta name="description" content="OpenSofa mobile companion: pair IPTV playlists, switch profiles, browse movies & live TV, and control your Roku TV." />
<link rel="icon" type="image/jpeg" href="/logo.jpg" />
<title>OpenSofa</title>
<style>
  :root {
    color-scheme: dark;
    --bg: #08090e;
    --surface: #11131b;
    --surface-2: #171a25;
    --line: #202433;
    --line-2: #2e3447;
    --text: #f3f5fa;
    --muted: #8a92a6;
    --faint: #5e667b;
    --accent: #38bdf8;
    --accent-soft: rgba(56, 189, 248, 0.13);
    --accent-ink: #04131c;
    --ok: #34d399;
    --ok-soft: rgba(52, 211, 153, 0.12);
    --warn: #fbbf24;
    --warn-soft: rgba(251, 191, 36, 0.12);
    --err: #f87171;
    --err-soft: rgba(248, 113, 113, 0.12);
    --r: 14px;
    --nav-h: 64px;
  }
  * { box-sizing: border-box; -webkit-tap-highlight-color: transparent; }
  html, body {
    margin: 0; padding: 0;
    background: var(--bg); color: var(--text);
    font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", "Helvetica Neue", system-ui, sans-serif;
    font-size: 15px; line-height: 1.42;
    -webkit-font-smoothing: antialiased;
  }
  body { min-height: 100svh; display: flex; justify-content: center; }
  button, input, select { font-family: inherit; color: inherit; }
  button:focus-visible, input:focus-visible, select:focus-visible, summary:focus-visible {
    outline: 2px solid var(--accent); outline-offset: 2px;
  }
  .hidden { display: none !important; }

  .shell {
    width: 100%; max-width: 480px; min-height: 100svh;
    display: flex; flex-direction: column;
    padding: 10px 16px calc(var(--nav-h) + 26px + env(safe-area-inset-bottom));
  }
  .aside { display: none; }

  /* Header */
  .topbar {
    display: flex; align-items: center; justify-content: space-between;
    gap: 10px; min-height: 44px; margin-bottom: 10px;
  }
  .brand { display: inline-flex; align-items: center; gap: 8px; }
  .brand img { width: 26px; height: 26px; border-radius: 7px; object-fit: cover; display: block; }
  .brand h1, .brand .bname { font-size: 16.5px; font-weight: 700; letter-spacing: -0.02em; margin: 0; }
  .lang-btn {
    display: inline-flex; align-items: center; gap: 6px;
    border: 1px solid var(--line); border-radius: 10px;
    background: var(--surface); color: var(--text);
    font-size: 12.5px; font-weight: 600;
    padding: 6px 10px; min-height: 36px; cursor: pointer;
  }
  .lang-btn:hover { background: var(--surface-2); }
  .flag-svg { width: 20px; height: 14px; border-radius: 3px; flex: 0 0 20px; display: block; box-shadow: 0 0 0 1px rgba(255,255,255,0.08); }
  .lang-list { display: flex; flex-direction: column; gap: 6px; margin-bottom: 12px; }
  .lang-opt {
    width: 100%; display: flex; align-items: center; justify-content: space-between; gap: 12px;
    padding: 12px 14px; border-radius: 12px; border: 1.5px solid var(--line);
    background: var(--bg); color: var(--text); cursor: pointer; text-align: left;
  }
  .lang-opt.on { border-color: var(--accent); background: var(--accent-soft); }
  .lang-opt-left { display: flex; align-items: center; gap: 12px; }
  .lang-opt strong { font-size: 14.5px; display: block; }
  .lang-opt small { font-size: 11.5px; color: var(--muted); }
  .lang-check { color: var(--accent); font-weight: 700; font-size: 16px; }

  .link-btn {
    background: none; border: 0; padding: 4px 2px; color: var(--accent);
    font-size: 13px; font-weight: 600; cursor: pointer; white-space: nowrap;
  }
  .link-btn.muted { color: var(--muted); font-weight: 500; }
  .link-btn.danger { color: var(--err); }

  /* Connected header bar */
  .conn-bar {
    display: flex; align-items: center; justify-content: space-between; gap: 10px;
    padding: 10px 12px; margin-bottom: 14px;
    background: var(--surface); border: 1px solid var(--line); border-radius: 12px;
  }
  .conn-left { display: flex; align-items: center; gap: 9px; min-width: 0; }
  .dot { width: 8px; height: 8px; border-radius: 50%; flex: 0 0 8px; background: var(--faint); }
  .dot.ok { background: var(--ok); }
  .dot.warn { background: var(--warn); }
  .conn-name { font-size: 13.5px; font-weight: 600; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
  .conn-sub { font-size: 11.5px; color: var(--muted); display: block; }

  /* Stepper */
  .stepper { display: grid; grid-template-columns: repeat(3, 1fr); gap: 6px; margin-bottom: 16px; }
  .step-btn {
    border: 0; background: transparent; padding: 0; text-align: left;
    display: flex; flex-direction: column; gap: 5px; color: var(--faint); cursor: pointer;
  }
  .step-btn:disabled { cursor: default; }
  .step-bar { height: 3px; width: 100%; border-radius: 2px; background: var(--line); }
  .step-btn.active .step-bar { background: var(--accent); }
  .step-btn.done .step-bar { background: var(--accent); opacity: 0.45; }
  .step-btn span:last-child { font-size: 11.5px; font-weight: 600; }
  .step-btn.active span:last-child { color: var(--text); }
  .step-btn.done span:last-child { color: var(--muted); }

  .h-title { font-size: 21px; font-weight: 700; letter-spacing: -0.025em; margin: 0 0 4px; }
  .h-desc { font-size: 13.5px; color: var(--muted); margin: 0 0 16px; }

  /* Saved profile card */
  .saved-card {
    padding: 13px 14px; margin-bottom: 14px;
    border-radius: var(--r); background: var(--surface); border: 1px solid var(--line-2);
  }
  .saved-top { display: flex; align-items: center; justify-content: space-between; gap: 8px; margin-bottom: 4px; }
  .saved-badge { font-size: 11.5px; font-weight: 600; color: var(--ok); }
  .saved-meta { font-size: 13px; color: var(--text); font-weight: 500; word-break: break-all; margin-bottom: 10px; }
  .saved-actions { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; }

  /* Segmented 6-slot TV code */
  .code-wrap { position: relative; margin-bottom: 8px; }
  .code-input {
    position: absolute; inset: 0; width: 100%; height: 100%;
    opacity: 0; cursor: text; font-size: 16px; caret-color: transparent;
  }
  .slots { display: grid; grid-template-columns: repeat(3, 1fr) 10px repeat(3, 1fr); gap: 6px; align-items: center; }
  .slots i { text-align: center; color: var(--faint); font-style: normal; font-weight: 700; }
  .slot {
    height: 54px; border-radius: 12px; border: 1.5px solid var(--line-2);
    background: var(--surface); display: flex; align-items: center; justify-content: center;
    font-family: ui-monospace, SFMono-Regular, Menlo, monospace; font-size: 22px; font-weight: 700;
  }
  .slot.filled { border-color: rgba(56, 189, 248, 0.55); color: var(--accent); }
  .code-wrap.focused .slot.cur { border-color: var(--accent); background: var(--surface-2); box-shadow: 0 0 0 3px var(--accent-soft); }
  .code-wrap.invalid .slot { border-color: var(--err); }
  .inline-row { display: flex; align-items: center; justify-content: space-between; gap: 8px; min-height: 32px; }
  .hint { font-size: 12px; color: var(--muted); margin: 4px 0 0; }
  .err { font-size: 12px; color: var(--err); margin: 3px 0 0; }
  .err:empty { display: none; }

  .btn-scan {
    width: 100%; min-height: 46px; margin-top: 10px;
    border-radius: 12px; border: 1px solid var(--line-2); background: var(--surface);
    color: var(--text); font-size: 14px; font-weight: 600; cursor: pointer;
    display: flex; align-items: center; justify-content: center; gap: 8px;
  }

  /* Type cards */
  .type-list { display: flex; flex-direction: column; gap: 10px; }
  .type-card {
    width: 100%; text-align: left; padding: 15px 16px; border-radius: var(--r);
    border: 1.5px solid var(--line); background: var(--surface); cursor: pointer;
    display: flex; align-items: center; justify-content: space-between; gap: 12px;
  }
  .type-card.on { border-color: var(--accent); background: var(--accent-soft); }
  .type-card strong { display: block; font-size: 15px; margin-bottom: 2px; }
  .type-card small { display: block; font-size: 12.5px; color: var(--muted); }
  .radio {
    width: 20px; height: 20px; border-radius: 50%; border: 2px solid var(--line-2);
    flex: 0 0 20px; display: flex; align-items: center; justify-content: center;
  }
  .type-card.on .radio { border-color: var(--accent); background: var(--accent); }
  .type-card.on .radio::after { content: ""; width: 7px; height: 7px; border-radius: 50%; background: var(--accent-ink); }

  /* Grouped form card */
  .group { background: var(--surface); border: 1px solid var(--line); border-radius: var(--r); overflow: hidden; }
  .row { padding: 10px 14px; border-bottom: 1px solid var(--line); }
  .row:last-child { border-bottom: 0; }
  .row.invalid { background: var(--err-soft); }
  .row-top { display: flex; align-items: center; justify-content: space-between; gap: 8px; }
  .row label { display: block; font-size: 11.5px; font-weight: 600; color: var(--muted); }
  .row input, .row select {
    width: 100%; min-height: 36px; padding: 3px 0; border: 0; background: transparent;
    color: var(--text); font-size: 16px;
  }
  .row input:focus, .row select:focus { outline: none; }
  .row input::placeholder { color: var(--faint); }
  .proto-wrap { display: flex; align-items: center; gap: 8px; }
  .proto-wrap select { width: auto; font-size: 14px; font-weight: 600; color: var(--accent); padding-right: 4px; cursor: pointer; }
  .pw-wrap { display: flex; align-items: center; gap: 8px; }
  .pw-wrap input { flex: 1; min-width: 0; }

  /* Server test strip */
  .test-strip {
    display: flex; align-items: center; justify-content: space-between; gap: 10px;
    margin-top: 10px; padding: 10px 14px; border-radius: 12px;
    background: var(--surface); border: 1px solid var(--line); font-size: 13px;
  }
  .test-strip.ok { border-color: rgba(52, 211, 153, 0.35); background: var(--ok-soft); color: var(--ok); }
  .test-strip.err { border-color: rgba(248, 113, 113, 0.35); background: var(--err-soft); color: var(--err); }
  .test-msg { flex: 1; min-width: 0; color: var(--muted); }
  .test-strip.ok .test-msg { color: var(--ok); }
  .test-strip.err .test-msg { color: var(--err); }

  /* Opt-in Remember checkbox */
  .remember-box {
    margin-top: 12px; padding: 12px 14px; border-radius: var(--r);
    background: var(--surface); border: 1px solid var(--line);
  }
  .toggle-row { display: flex; align-items: center; justify-content: space-between; gap: 12px; cursor: pointer; }
  .toggle-row strong { display: block; font-size: 13.5px; }
  .toggle-row small { display: block; font-size: 11.5px; color: var(--muted); margin-top: 2px; line-height: 1.4; }
  .switch {
    width: 42px; height: 25px; border-radius: 999px; background: var(--line-2);
    position: relative; flex: 0 0 42px; appearance: none; border: 0; cursor: pointer;
    transition: background-color 140ms ease;
  }
  .switch::after {
    content: ""; position: absolute; top: 3px; left: 3px; width: 19px; height: 19px;
    border-radius: 50%; background: #fff; transition: transform 140ms ease;
  }
  .switch:checked { background: var(--accent); }
  .switch:checked::after { transform: translateX(17px); }

  /* Collapsed advanced */
  details.adv {
    margin-top: 10px; background: var(--surface); border: 1px solid var(--line);
    border-radius: var(--r); overflow: hidden;
  }
  details.adv summary {
    padding: 12px 14px; font-size: 13px; font-weight: 600; color: var(--muted);
    cursor: pointer; list-style: none; display: flex; align-items: center; justify-content: space-between;
  }
  details.adv summary::-webkit-details-marker { display: none; }
  details.adv summary::after { content: "+"; color: var(--accent); font-size: 16px; }
  details.adv[open] summary { color: var(--text); border-bottom: 1px solid var(--line); }
  details.adv[open] summary::after { content: "−"; }

  .toast {
    margin-top: 10px; padding: 9px 12px; border-radius: 10px;
    background: var(--accent-soft); border: 1px solid rgba(56, 189, 248, 0.3);
    font-size: 12.5px; color: #d6f1ff;
    display: flex; align-items: center; justify-content: space-between; gap: 8px;
  }
  .alert { margin-top: 10px; padding: 10px 12px; border-radius: 10px; font-size: 13px; }
  .alert:empty { display: none; }
  .alert.err { background: var(--err-soft); color: var(--err); border: 1px solid rgba(248, 113, 113, 0.3); }
  .alert.ok { background: var(--ok-soft); color: var(--ok); border: 1px solid rgba(52, 211, 153, 0.3); }
  .alert.info { background: var(--surface); color: var(--muted); border: 1px solid var(--line); }

  /* Buttons */
  .btn-primary {
    width: 100%; min-height: 48px; padding: 11px 16px; border-radius: 12px; border: 0;
    background: var(--accent); color: var(--accent-ink); font-size: 15px; font-weight: 700;
    cursor: pointer; display: inline-flex; align-items: center; justify-content: center; gap: 8px;
  }
  .btn-primary:disabled { opacity: 0.5; cursor: not-allowed; }
  .btn-secondary {
    width: 100%; min-height: 42px; padding: 9px 12px; border-radius: 11px;
    border: 1px solid var(--line-2); background: var(--surface-2);
    color: var(--text); font-size: 13.5px; font-weight: 600; cursor: pointer;
  }
  .btn-back {
    min-height: 48px; padding: 0 16px; border-radius: 12px;
    border: 1px solid var(--line-2); background: var(--surface); color: var(--text);
    font-size: 14px; font-weight: 600; cursor: pointer;
  }
  .spinner {
    width: 15px; height: 15px; border: 2px solid rgba(4, 19, 28, 0.25);
    border-top-color: var(--accent-ink); border-radius: 50%; animation: spin 0.7s linear infinite;
  }
  .spinner.light { border-color: rgba(243, 245, 250, 0.2); border-top-color: var(--accent); }
  @keyframes spin { to { transform: rotate(360deg); } }

  /* State card (waiting / expired / disconnected) */
  .state-card {
    background: var(--surface); border: 1px solid var(--line); border-radius: var(--r);
    padding: 20px 18px; text-align: center;
  }
  .state-icon {
    width: 44px; height: 44px; border-radius: 50%; margin: 0 auto 12px;
    display: flex; align-items: center; justify-content: center; font-size: 19px; font-weight: 700;
  }
  .state-icon.ok { background: var(--ok-soft); color: var(--ok); }
  .state-icon.warn { background: var(--warn-soft); color: var(--warn); }
  .state-card h2 { margin: 0 0 6px; font-size: 18px; }
  .state-card p { margin: 0 0 14px; font-size: 13.5px; color: var(--muted); }
  .timer-box {
    display: flex; align-items: center; justify-content: space-between;
    padding: 11px 14px; border-radius: 10px; background: var(--bg); border: 1px solid var(--line);
    margin-bottom: 14px; font-family: ui-monospace, Menlo, monospace; font-variant-numeric: tabular-nums;
  }
  .timer-box strong { color: var(--accent); letter-spacing: 0.12em; font-size: 17px; }
  .timer-box.expired span { color: var(--warn); }
  .stack { display: flex; flex-direction: column; gap: 8px; }

  /* Companion: section titles, profiles, now playing, posters, skeletons */
  .sec-head {
    display: flex; align-items: center; justify-content: space-between; gap: 8px;
    margin: 16px 0 9px;
  }
  .sec-head h3 { margin: 0; font-size: 14px; font-weight: 650; letter-spacing: -0.01em; }
  .now-card {
    display: grid; grid-template-columns: 56px minmax(0, 1fr); gap: 12px;
    padding: 12px; border-radius: var(--r);
    background: var(--surface); border: 1px solid var(--line); margin-bottom: 14px;
  }
  .now-card img, .now-ph {
    width: 56px; height: 80px; border-radius: 8px; object-fit: cover; background: var(--surface-2);
  }
  .now-title { font-size: 14.5px; font-weight: 650; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
  .now-meta { font-size: 12px; color: var(--muted); margin-top: 2px; }
  .progress { height: 3px; border-radius: 2px; background: var(--line); margin: 8px 0; overflow: hidden; }
  .progress i { display: block; height: 100%; background: var(--accent); }
  .now-ctrl { display: flex; gap: 6px; }
  .now-ctrl button {
    flex: 1; min-height: 34px; border-radius: 8px; border: 1px solid var(--line-2);
    background: var(--surface-2); font-size: 12px; font-weight: 600; cursor: pointer;
  }

  .profiles-row { display: flex; gap: 10px; overflow-x: auto; padding-bottom: 4px; }
  .prof {
    flex: 0 0 auto; width: 72px; border: 0; background: transparent; padding: 0;
    cursor: pointer; text-align: center;
  }
  .avatar {
    width: 52px; height: 52px; border-radius: 50%; margin: 0 auto 6px;
    display: flex; align-items: center; justify-content: center;
    font-size: 18px; font-weight: 700; color: #fff; border: 2px solid transparent;
  }
  .prof.on .avatar { border-color: var(--accent); }
  .prof span { display: block; font-size: 12px; color: var(--muted); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
  .prof.on span { color: var(--text); font-weight: 600; }
  .prof-add .avatar { background: var(--surface-2); border: 1px dashed var(--line-2); color: var(--accent); font-size: 22px; }

  .pills { display: flex; gap: 6px; overflow-x: auto; padding-bottom: 4px; margin-bottom: 12px; }
  .pill {
    flex: 0 0 auto; border: 1px solid var(--line); background: var(--surface);
    color: var(--muted); border-radius: 999px; padding: 7px 14px; font-size: 13px;
    font-weight: 600; cursor: pointer; min-height: 36px;
  }
  .pill.on { background: var(--accent); color: var(--accent-ink); border-color: var(--accent); }

  .cat-list { display: flex; flex-direction: column; gap: 6px; }
  .cat-row {
    width: 100%; text-align: left; display: flex; align-items: center; justify-content: space-between;
    padding: 13px 14px; border-radius: 12px; border: 1px solid var(--line);
    background: var(--surface); cursor: pointer; font-size: 14px; font-weight: 500;
  }
  .cat-row span:last-child { font-size: 12px; color: var(--muted); }

  .poster-grid { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 10px; }
  @media (min-width: 560px) { .poster-grid { grid-template-columns: repeat(3, minmax(0, 1fr)); } }
  .card {
    border: 0; background: transparent; padding: 0; text-align: left; cursor: pointer;
    display: flex; flex-direction: column; gap: 5px; min-width: 0;
  }
  .card-img {
    width: 100%; aspect-ratio: 2 / 3; border-radius: 10px; object-fit: cover;
    background: var(--surface-2); border: 1px solid var(--line); display: block;
  }
  .card-img.live { aspect-ratio: 16 / 10; object-fit: contain; padding: 8px; }
  .card-title { font-size: 12.5px; font-weight: 600; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
  .card-sub { font-size: 11px; color: var(--muted); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }

  .skel {
    border-radius: 10px;
    background: linear-gradient(90deg, var(--surface) 25%, var(--surface-2) 50%, var(--surface) 75%);
    background-size: 200% 100%; animation: sh 1.2s ease-in-out infinite;
  }
  @keyframes sh { from { background-position: 200% 0; } to { background-position: -200% 0; } }

  /* Search & remote */
  .search-bar { display: grid; grid-template-columns: minmax(0, 1fr) auto; gap: 8px; margin-bottom: 12px; }
  .search-bar input {
    min-height: 46px; padding: 10px 14px; border-radius: 12px;
    border: 1px solid var(--line-2); background: var(--surface); font-size: 16px;
  }
  .search-bar button {
    min-height: 46px; padding: 0 16px; border-radius: 12px; border: 0;
    background: var(--accent); color: var(--accent-ink); font-size: 14px; font-weight: 700; cursor: pointer;
  }
  .remote-pad {
    background: var(--surface); border: 1px solid var(--line); border-radius: var(--r);
    padding: 18px 14px; margin-bottom: 12px;
  }
  .dpad {
    display: grid; grid-template-columns: repeat(3, 1fr); gap: 8px;
    max-width: 240px; margin: 0 auto 14px;
  }
  .dpad button, .media-bar button {
    min-height: 48px; border-radius: 12px; border: 1px solid var(--line);
    background: var(--surface-2); color: var(--text); font-size: 15px; font-weight: 600; cursor: pointer;
  }
  .dpad button.ok-btn { background: var(--accent); color: var(--accent-ink); border-color: var(--accent); }
  .media-bar { display: grid; grid-template-columns: repeat(4, 1fr); gap: 8px; }
  .media-bar button { font-size: 12.5px; min-height: 44px; }

  /* Detail / Modal sheet */
  .modal {
    position: fixed; inset: 0; z-index: 60; background: rgba(4, 5, 10, 0.88);
    display: flex; align-items: flex-end; justify-content: center; padding: 14px;
  }
  @media (min-width: 600px) { .modal { align-items: center; } }
  .sheet {
    width: 100%; max-width: 440px; max-height: 86svh; overflow-y: auto;
    background: var(--surface); border: 1px solid var(--line-2); border-radius: 18px;
    padding: 18px;
  }
  .sheet-head { display: flex; gap: 14px; align-items: flex-start; margin-bottom: 12px; }
  .sheet-head img { width: 84px; height: 126px; border-radius: 10px; object-fit: cover; flex: 0 0 84px; background: var(--surface-2); }
  .sheet-title { font-size: 17px; font-weight: 700; margin: 0 0 4px; }
  .sheet-meta { font-size: 12.5px; color: var(--muted); }
  .sheet-plot { font-size: 13.5px; color: #cfd5e3; margin: 0 0 14px; line-height: 1.5; }
  .ep-list { display: flex; flex-direction: column; gap: 6px; margin-bottom: 12px; max-height: 260px; overflow-y: auto; }
  .ep-row {
    width: 100%; text-align: left; padding: 10px 12px; border-radius: 10px;
    border: 1px solid var(--line); background: var(--bg); cursor: pointer;
    display: flex; align-items: center; justify-content: space-between; gap: 8px;
  }
  .ep-row strong { font-size: 13px; display: block; }
  .ep-row small { font-size: 11.5px; color: var(--muted); }
  .modal video { width: 100%; aspect-ratio: 1 / 1; object-fit: cover; border-radius: 12px; background: #000; margin-bottom: 12px; }

  .trust { margin-top: 16px; font-size: 11.5px; color: var(--faint); line-height: 1.48; }

  /* Sticky bottom CTA / Companion navigation bar */
  .bottom-dock {
    position: fixed; left: 0; right: 0; bottom: 0; z-index: 30;
    background: rgba(8, 9, 14, 0.94);
    backdrop-filter: blur(14px); -webkit-backdrop-filter: blur(14px);
    border-top: 1px solid var(--line);
    padding: 8px 14px calc(8px + env(safe-area-inset-bottom));
    display: flex; justify-content: center;
  }
  .dock-inner { width: 100%; max-width: 480px; }
  .cta-row { display: grid; grid-template-columns: auto minmax(0, 1fr); gap: 8px; }
  .cta-row.single { grid-template-columns: 1fr; }
  .app-nav { display: grid; grid-template-columns: repeat(4, 1fr); gap: 4px; }
  .app-nav button {
    border: 0; background: transparent; color: var(--muted);
    padding: 6px 4px; min-height: 46px; border-radius: 10px;
    display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 2px;
    font-size: 11px; font-weight: 600; cursor: pointer;
  }
  .app-nav button span { font-size: 16px; line-height: 1; }
  .app-nav button.on { color: var(--accent); background: var(--accent-soft); }

  /* Desktop 2-column composition (>= 900px) */
  @media (min-width: 900px) {
    :root { --nav-h: 0px; }
    body { align-items: center; padding: 36px 28px; }
    .shell {
      max-width: 920px; min-height: 0;
      display: grid; grid-template-columns: 300px minmax(0, 1fr);
      gap: 42px; align-items: start; padding: 0;
    }
    .aside { display: flex; flex-direction: column; gap: 18px; padding-top: 8px; }
    .aside-steps { list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; gap: 13px; }
    .aside-steps li { display: flex; gap: 10px; align-items: flex-start; font-size: 13px; color: var(--muted); }
    .aside-steps li.active { color: var(--text); }
    .aside-steps b {
      flex: 0 0 22px; height: 22px; border-radius: 50%; border: 1px solid var(--line-2);
      display: flex; align-items: center; justify-content: center; font-size: 11.5px;
    }
    .aside-steps li.active b, .aside-steps li.done b { border-color: var(--accent); color: var(--accent); }
    .aside-qr { display: flex; gap: 12px; align-items: center; padding-top: 14px; border-top: 1px solid var(--line); }
    .aside-qr img { width: 68px; height: 68px; border-radius: 8px; background: #fff; padding: 3px; }
    .aside-qr span { font-size: 12px; color: var(--muted); }
    .aside-trust { font-size: 12px; color: var(--faint); line-height: 1.5; }
    .main-col {
      background: var(--surface); border: 1px solid var(--line);
      border-radius: 18px; padding: 20px 24px 22px;
    }
    .topbar .brand { visibility: hidden; width: 0; overflow: hidden; }
    .bottom-dock {
      position: static; background: transparent; backdrop-filter: none; -webkit-backdrop-filter: none;
      border-top: 0; padding: 14px 0 0;
    }
    .dock-inner { max-width: none; }
    .trust { display: none; }
    .group, details.adv, .remember-box, .type-card, .slot, .test-strip, .saved-card, .conn-bar, .now-card, .remote-pad, .cat-row, .pill, .ep-row { background: var(--bg); }
  }
</style>
</head>
<body>
<div class="shell">
  <!-- Desktop sidebar -->
  <aside class="aside">
    <div class="brand">
      <img src="/logo.jpg" alt="OpenSofa" width="26" height="26" />
      <span class="bname">OpenSofa</span>
    </div>
    <ol class="aside-steps" id="asideSteps">
      <li data-step="1"><b>1</b><span id="tAside1"></span></li>
      <li data-step="2"><b>2</b><span id="tAside2"></span></li>
      <li data-step="3"><b>3</b><span id="tAside3"></span></li>
    </ol>
    <div class="aside-qr">
      <img id="asideQr" src="/api/qr" alt="QR" />
      <span id="tAsideQr"></span>
    </div>
    <div class="aside-trust" id="tAsideTrust"></div>
  </aside>

  <div class="main-col">
    <header class="topbar">
      <div class="brand">
        <img src="/logo.jpg" alt="OpenSofa" width="26" height="26" />
        <h1>OpenSofa</h1>
      </div>
      <button type="button" class="lang-btn" id="btnLang" aria-haspopup="dialog" aria-label="Change language">
        <span id="curFlag"></span>
        <span id="curLangCode">EN</span>
        <span style="color:var(--muted);font-size:10px" aria-hidden="true">▾</span>
      </button>
    </header>

    <!-- PAIRING FLOW -->
    <main id="pairView">
      <div class="conn-bar hidden" id="pairChip">
        <div class="conn-left">
          <span class="dot ok"></span>
          <span class="conn-name"><span id="tPairChip"></span> <strong id="pairChipCode" style="color:var(--accent);font-family:ui-monospace,Menlo,monospace"></strong></span>
        </div>
        <button type="button" class="link-btn" id="btnEditPairCode"></button>
      </div>

      <!-- Saved local connection card -->
      <div class="saved-card hidden" id="savedCard">
        <div class="saved-top">
          <span class="saved-badge" id="tSavedBadge"></span>
          <button type="button" class="link-btn danger" id="btnForget" style="font-size:12px;padding:0"></button>
        </div>
        <div class="saved-meta" id="savedMeta"></div>
        <div class="saved-actions">
          <button type="button" class="btn-secondary" id="btnUseSaved"></button>
          <button type="button" class="btn-secondary" id="btnEditSaved"></button>
        </div>
      </div>

      <nav class="stepper" id="stepper" aria-label="Steps">
        <button type="button" class="step-btn" id="st1"><span class="step-bar"></span><span id="tSt1"></span></button>
        <button type="button" class="step-btn" id="st2"><span class="step-bar"></span><span id="tSt2"></span></button>
        <button type="button" class="step-btn" id="st3"><span class="step-bar"></span><span id="tSt3"></span></button>
      </nav>

      <!-- Step 1: Code -->
      <section id="step1">
        <h2 class="h-title" id="tS1Title"></h2>
        <p class="h-desc" id="tS1Desc"></p>
        <div class="code-wrap" id="codeWrap">
          <input id="code" class="code-input" type="text" maxlength="7" inputmode="text" autocapitalize="characters" autocomplete="one-time-code" autocorrect="off" spellcheck="false" aria-label="TV pairing code" />
          <div class="slots" aria-hidden="true">
            <div class="slot"></div><div class="slot"></div><div class="slot"></div>
            <i>–</i>
            <div class="slot"></div><div class="slot"></div><div class="slot"></div>
          </div>
        </div>
        <p class="err" id="errCode" role="alert"></p>
        <div class="inline-row">
          <span class="hint" id="tS1Hint" style="margin:0"></span>
          <button type="button" class="link-btn hidden" id="btnPasteCode"></button>
        </div>
        <button type="button" class="btn-scan hidden" id="btnScanQr"><span aria-hidden="true">▦</span><span id="tScanQr"></span></button>
      </section>

      <!-- Step 2: Playlist Type -->
      <section id="step2" class="hidden">
        <h2 class="h-title" id="tS2Title"></h2>
        <p class="h-desc" id="tS2Desc"></p>
        <div class="type-list" role="radiogroup" aria-labelledby="tS2Title">
          <button type="button" class="type-card on" id="typeXtream" role="radio" aria-checked="true">
            <span><strong>Xtream Codes</strong><small id="tXtDesc"></small></span>
            <span class="radio"></span>
          </button>
          <button type="button" class="type-card" id="typeM3u" role="radio" aria-checked="false">
            <span><strong>M3U / M3U8</strong><small id="tM3uDesc"></small></span>
            <span class="radio"></span>
          </button>
        </div>
      </section>

      <!-- Step 3: Credentials -->
      <section id="step3" class="hidden">
        <h2 class="h-title" id="tS3Title"></h2>
        <p class="h-desc" id="tS3Desc"></p>
        <form id="pairForm" autocomplete="on" novalidate>
          <div class="group" id="xtreamFields">
            <div class="row" id="rowHost">
              <div class="row-top">
                <label for="host" id="tHost"></label>
                <button type="button" class="link-btn hidden" id="btnPasteHost" style="font-size:12px;padding:0"></button>
              </div>
              <div class="proto-wrap">
                <select id="hostProto" aria-label="Protocol">
                  <option value="http://">http://</option>
                  <option value="https://">https://</option>
                </select>
                <input id="host" name="server" type="text" placeholder="provider.example:8080" inputmode="url" autocapitalize="none" autocomplete="url" autocorrect="off" spellcheck="false" />
              </div>
              <p class="err" id="errHost" role="alert"></p>
            </div>
            <div class="row" id="rowUser">
              <label for="user" id="tUser"></label>
              <input id="user" name="username" type="text" autocapitalize="none" autocomplete="username" autocorrect="off" spellcheck="false" />
              <p class="err" id="errUser" role="alert"></p>
            </div>
            <div class="row" id="rowPass">
              <label for="pass" id="tPass"></label>
              <div class="pw-wrap">
                <input id="pass" name="password" type="password" autocapitalize="none" autocomplete="current-password" autocorrect="off" spellcheck="false" />
                <button type="button" class="link-btn muted" id="btnTogglePass"></button>
              </div>
              <p class="err" id="errPass" role="alert"></p>
            </div>
          </div>

          <div class="group hidden" id="m3uFields">
            <div class="row" id="rowUrl">
              <div class="row-top">
                <label for="url" id="tUrl"></label>
                <button type="button" class="link-btn hidden" id="btnPasteUrl" style="font-size:12px;padding:0"></button>
              </div>
              <div class="proto-wrap">
                <select id="urlProto" aria-label="Protocol">
                  <option value="https://">https://</option>
                  <option value="http://">http://</option>
                </select>
                <input id="url" name="playlist_url" type="text" placeholder="example.com/playlist.m3u8" inputmode="url" autocapitalize="none" autocomplete="url" autocorrect="off" spellcheck="false" />
              </div>
              <p class="err" id="errUrl" role="alert"></p>
            </div>
          </div>

          <div class="toast hidden" id="smartToast">
            <span id="tSmart"></span>
            <button type="button" class="link-btn" id="btnSmartUndo"></button>
          </div>

          <div class="test-strip" id="testStrip" aria-live="polite">
            <span class="test-msg" id="testMsg"></span>
            <button type="button" class="link-btn" id="btnCheck"></button>
          </div>

          <details class="adv" id="advDetails">
            <summary id="tAdv"></summary>
            <div class="row">
              <label for="name" id="tName"></label>
              <input id="name" name="playlist_name" type="text" maxlength="60" autocomplete="off" />
            </div>
            <div class="row" id="rowEpg">
              <label for="epg" id="tEpg"></label>
              <input id="epg" name="epg_url" type="url" placeholder="https://example.com/guide.xml" inputmode="url" autocapitalize="none" autocomplete="off" spellcheck="false" />
              <p class="hint" id="tEpgHint"></p>
              <p class="err" id="errEpg" role="alert"></p>
            </div>
            <div class="row">
              <label for="tmdbToken" id="tTmdb"></label>
              <input id="tmdbToken" name="tmdb_token" type="password" autocapitalize="none" autocomplete="off" autocorrect="off" spellcheck="false" />
              <p class="hint" id="tTmdbHint"></p>
            </div>
          </details>

          <div class="remember-box">
            <label class="toggle-row" for="chkRemember">
              <span>
                <strong id="tRemember"></strong>
                <small id="tRememberNote"></small>
              </span>
              <input id="chkRemember" type="checkbox" class="switch" />
            </label>
          </div>

          <div class="alert" id="sendAlert" role="alert" aria-live="polite"></div>
        </form>
      </section>

      <!-- Sent / Waiting for TV / Expired -->
      <section id="waitingView" class="hidden" aria-live="polite">
        <div class="state-card">
          <div class="state-icon ok" id="waitIcon">✓</div>
          <h2 id="tWaitTitle"></h2>
          <p id="tWaitBody"></p>
          <div class="timer-box" id="timerBox">
            <strong id="waitCode"></strong>
            <span id="waitTimer">05:00</span>
          </div>
          <div class="stack">
            <button type="button" class="btn-primary" id="btnWaitOpenDash"></button>
            <button type="button" class="btn-secondary" id="btnWaitRetry"></button>
            <button type="button" class="btn-secondary" id="btnWaitCopy"></button>
          </div>
          <div class="alert" id="waitAlert"></div>
        </div>
      </section>

      <div class="trust" id="tTrust"></div>
    </main>

    <!-- CONNECTED TV COMPANION DASHBOARD -->
    <main id="dashView" class="hidden">
      <div class="conn-bar">
        <div class="conn-left">
          <span class="dot ok" id="dashDot"></span>
          <div style="min-width:0">
            <div class="conn-name" id="dashTvName">Roku TV</div>
            <span class="conn-sub" id="dashStatus"></span>
          </div>
        </div>
        <button type="button" class="link-btn" id="btnDashSettings"></button>
      </div>

      <div class="alert" id="dashAlert" aria-live="polite"></div>

      <!-- Home tab: Now Playing + Profiles + Quick Lists -->
      <section id="tabHome">
        <div class="now-card hidden" id="nowCard">
          <img id="nowPoster" alt="" referrerpolicy="no-referrer" />
          <div style="min-width:0">
            <div class="now-title" id="nowTitle"></div>
            <div class="now-meta" id="nowMeta"></div>
            <div class="progress"><i id="nowProg" style="width:0%"></i></div>
            <div class="now-ctrl">
              <button type="button" data-k="replay">−15s</button>
              <button type="button" data-k="play_pause">⏯</button>
              <button type="button" data-k="fwd">+15s</button>
            </div>
          </div>
        </div>

        <div class="sec-head">
          <h3 id="tProfiles"></h3>
          <button type="button" class="link-btn" id="btnReconnect" style="font-size:12px"></button>
        </div>
        <div class="profiles-row" id="profilesRow"></div>

        <div class="sec-head"><h3 id="tQuickLists"></h3></div>
        <div class="pills">
          <button type="button" class="pill on" data-q="continue" id="qContinue"></button>
          <button type="button" class="pill" data-q="favorites" id="qFavorites"></button>
          <button type="button" class="pill" data-q="recents" id="qRecents"></button>
        </div>
        <div class="poster-grid" id="homeGrid"></div>
      </section>

      <!-- Browse tab: Movies / Series / Live TV -->
      <section id="tabBrowse" class="hidden">
        <div class="pills">
          <button type="button" class="pill on" data-sec="filmes" id="bFilmes"></button>
          <button type="button" class="pill" data-sec="series" id="bSeries"></button>
          <button type="button" class="pill" data-sec="canais" id="bCanais"></button>
          <button type="button" class="pill" data-sec="musica" id="bMusica"></button>
        </div>
        <div class="inline-row hidden" id="catCrumbWrap" style="margin-bottom:8px">
          <button type="button" class="link-btn" id="btnCatBack"></button>
          <span class="hint" id="catCrumb" style="margin:0"></span>
        </div>
        <div class="pills hidden" id="browseTools" style="margin-bottom:10px">
          <button type="button" class="pill on" data-sort="az" id="sAz"></button>
          <button type="button" class="pill" data-sort="year" id="sYear"></button>
          <button type="button" class="pill" data-sort="rating" id="sRating"></button>
          <button type="button" class="pill" data-sort="rand" id="sRand"></button>
          <button type="button" class="pill" id="btnPlayRandom" style="border-color:var(--accent);color:var(--accent)"></button>
        </div>
        <div class="cat-list" id="catList"></div>
        <div class="poster-grid hidden" id="browseGrid"></div>
      </section>

      <!-- Search tab -->
      <section id="tabSearch" class="hidden">
        <form id="searchForm" class="search-bar" novalidate>
          <input id="searchQuery" type="search" autocomplete="off" />
          <button type="submit" id="btnSearch"></button>
        </form>
        <div class="poster-grid" id="searchGrid"></div>
      </section>

      <!-- Remote tab -->
      <section id="tabRemote" class="hidden">
        <div class="remote-pad">
          <div class="dpad">
            <div></div>
            <button type="button" data-k="up" aria-label="Up">▲</button>
            <div></div>
            <button type="button" data-k="left" aria-label="Left">◄</button>
            <button type="button" data-k="ok" class="ok-btn">OK</button>
            <button type="button" data-k="right" aria-label="Right">►</button>
            <div></div>
            <button type="button" data-k="down" aria-label="Down">▼</button>
            <div></div>
          </div>
          <div class="media-bar">
            <button type="button" data-k="back" id="kBack"></button>
            <button type="button" data-k="replay">−15s</button>
            <button type="button" data-k="play_pause">⏯</button>
            <button type="button" data-k="fwd">+15s</button>
          </div>
          <div class="media-bar" style="margin-top:8px;grid-template-columns:1fr 1fr">
            <button type="button" data-k="ch_up" id="kChUp"></button>
            <button type="button" data-k="ch_down" id="kChDown"></button>
          </div>
        </div>
        <div class="stack">
          <button type="button" class="btn-secondary" id="btnNewPlaylist"></button>
          <button type="button" class="btn-secondary" id="btnDisconnect" style="color:var(--err)"></button>
        </div>
      </section>
    </main>

    <!-- Bottom dock (sticky CTA in Pairing OR 4-tab bar in Companion) -->
    <div class="bottom-dock" id="bottomDock">
      <div class="dock-inner">
        <div class="cta-row single" id="ctaRow">
          <button type="button" class="btn-back hidden" id="btnBack"></button>
          <button type="button" class="btn-primary" id="btnNext"></button>
        </div>
        <nav class="app-nav hidden" id="appNav" aria-label="Companion navigation">
          <button type="button" class="on" data-tab="Home"><span>⌂</span><b id="nHome"></b></button>
          <button type="button" data-tab="Browse"><span>▤</span><b id="nBrowse"></b></button>
          <button type="button" data-tab="Search"><span>⌕</span><b id="nSearch"></b></button>
          <button type="button" data-tab="Remote"><span>⊞</span><b id="nRemote"></b></button>
        </nav>
      </div>
    </div>
  </div>
</div>

<!-- Detail / Series Episodes sheet -->
<div class="modal hidden" id="detailModal" role="dialog" aria-modal="true">
  <div class="sheet">
    <div class="sheet-head">
      <img id="dtPoster" alt="" referrerpolicy="no-referrer" />
      <div style="min-width:0">
        <h3 class="sheet-title" id="dtTitle"></h3>
        <div class="sheet-meta" id="dtMeta"></div>
      </div>
    </div>
    <p class="sheet-plot" id="dtPlot"></p>
    <div class="ep-list hidden" id="dtEps"></div>
    <div class="stack">
      <button type="button" class="btn-primary" id="dtPlayBtn"></button>
      <button type="button" class="btn-secondary" id="dtCloseBtn"></button>
    </div>
  </div>
</div>

<!-- Language Picker Sheet (with crisp SVG flags for all platforms) -->
<div class="modal hidden" id="langModal" role="dialog" aria-modal="true" aria-labelledby="tLangTitle">
  <div class="sheet">
    <h3 class="sheet-title" id="tLangTitle" style="margin-bottom:12px">Language</h3>
    <div class="lang-list" id="langList"></div>
    <button type="button" class="btn-secondary" id="btnCloseLang"></button>
  </div>
</div>

<!-- Camera QR Scanner -->
<div class="modal hidden" id="qrModal" role="dialog" aria-modal="true">
  <div class="sheet" style="text-align:center">
    <p id="tQrModal" style="margin:0 0 12px;font-weight:600"></p>
    <video id="qrVideo" playsinline muted></video>
    <button type="button" class="btn-secondary" id="btnCloseQr"></button>
  </div>
</div>

<script>
const CONN_KEY = "libretv_conn_profile_v1";
const PREF_KEY = "libretv_ui_prefs_v1";
const AV_COLORS = ["#38bdf8", "#818cf8", "#34d399", "#fbbf24"];

const T = {
  pt: {
    aside1: "Digite ou escaneie o código da TV", aside2: "Escolha Xtream ou M3U", aside3: "Teste e envie para a TV", langTitle: "Idioma",
    asideQr: "Escaneie para abrir já conectado.",
    trust: "Credenciais trafegam via HTTPS, códigos expiram em 5 min e são apagados na 1ª leitura. O salvamento local usa localStorage do navegador (não criptografado).",
    pairChip: "TV:", edit: "Trocar",
    savedBadge: "Conexão salva neste navegador", forget: "Esquecer conexão",
    useSaved: "Usar salva", editSaved: "Editar",
    st1: "Código", st2: "Tipo", st3: "Enviar",
    s1Title: "Código da TV", s1Desc: "Em OpenSofa: Configurações → Parear pelo Celular.", s1Hint: "6 letras ou números",
    paste: "Colar", scanQr: "Escanear QR Code da TV", qrModal: "Aponte para o QR Code na TV", close: "Fechar",
    s2Title: "Tipo de lista", s2Desc: "Selecione o formato do seu provedor.",
    xtDesc: "Categorias, capas, séries e catch-up", m3uDesc: "Link único .m3u ou .m3u8",
    s3Title: "Dados da lista", s3Desc: "Cole um link Xtream completo se preferir.",
    host: "Servidor", user: "Usuário", pass: "Senha", show: "Ver", hide: "Ocultar", url: "Link M3U",
    smart: "Link Xtream detectado e preenchido.", smartUndo: "Usar M3U",
    testPrompt: "Opcional: testar conexão antes de enviar", testBtn: "Testar servidor", testing: "Testando...",
    adv: "Opções avançadas (nome, EPG, TMDB)", name: "Nome da lista (opcional)", namePh: "Minha lista",
    epg: "EPG — XMLTV ou JSON (opcional)", epgHint: "Vazio = EPG nativo do Xtream.",
    tmdb: "Token TMDB temporário (não salvo localmente)", tmdbHint: "Enviado só uma vez para a TV.",
    remember: "Lembrar minha conexão",
    rememberNote: "Opt-in: salva protocolo, servidor, usuário, senha e EPG no localStorage (não criptografado, só neste navegador). Códigos e sessões nunca são salvos.",
    next: "Continuar", back: "Voltar", send: "Enviar para a TV", sending: "Enviando...",
    waitTitle: "Enviado para a TV", waitBody: "Aguardando a TV ler os dados e iniciar a sessão autenticada.",
    expTitle: "Código expirado", expBody: "O código venceu após 5 minutos. Abra Parear pelo Celular na TV para gerar outro.",
    openDash: "Abrir painel da TV", retryNew: "Digitar novo código", sendAnother: "Editar / reenviar", copyLink: "Copiar link", copied: "Link copiado!",
    dashSettings: "Conexão", reconnect: "Atualizar", connected: "Conectado", waitingTv: "Aguardando TV...",
    profiles: "Perfis na TV", newProf: "Novo perfil", profPrompt: "Nome do novo perfil (máx. 4):",
    quickLists: "Sua biblioteca", qCont: "Continuar", qFav: "Favoritos", qRec: "Recentes",
    bFilmes: "Filmes", bSeries: "Séries", bCanais: "Ao Vivo", bMusica: "Música", categories: "Categorias",
    sortAz: "A–Z", sortYear: "Ano", sortRating: "Nota", sortRand: "Aleatório", playRandom: "▶ Sortear",
    searchPh: "Buscar filmes, séries...", searchBtn: "Buscar",
    kChUp: "Canal −", kChDown: "Canal +", newPlaylist: "Enviar outra lista", disconnect: "Desconectar",
    playOnTv: "Tocar na TV", loading: "Carregando da TV...", empty: "Nada encontrado aqui.",
    sentPlay: "Reproduzindo na TV: ", sessExpired: "Sessão expirada ou desconectada. Reconecte na TV.",
    nHome: "Início", nBrowse: "Explorar", nSearch: "Buscar", nRemote: "Controle",
    errCode: "Digite os 6 caracteres mostrados na TV.", errHost: "Informe um servidor válido.",
    errUser: "Informe o usuário.", errPass: "Informe a senha.", errUrl: "Informe o link M3U.",
    errEpg: "EPG deve começar com http:// ou https://.", errNet: "Falha de conexão. Tente novamente.",
    okXt: "Conectado ({ms} ms)", okExp: " · até {d}", okCon: " · {a}/{m}", okM3u: "M3U válido ({ms} ms)",
    badAuth: "Usuário ou senha recusados.", badM3u: "Respondeu (HTTP {s}), não parece M3U.",
    badHttp: "Erro HTTP {s}.", badTimeout: "Tempo esgotado.", badReach: "Servidor inacessível.", badLimit: "Muitos testes seguidos. Aguarde um minuto."
  },
  es: {
    aside1: "Escribe o escanea el código de la TV", aside2: "Elige Xtream o M3U", aside3: "Prueba y envía a la TV", langTitle: "Idioma",
    asideQr: "Escanea para abrir conectado.",
    trust: "Credenciales viajan por HTTPS, los códigos expiran en 5 min y se borran al leerse. El guardado local usa localStorage (no cifrado).",
    pairChip: "TV:", edit: "Cambiar",
    savedBadge: "Conexión guardada en este navegador", forget: "Olvidar conexión",
    useSaved: "Usar guardada", editSaved: "Editar",
    st1: "Código", st2: "Tipo", st3: "Enviar",
    s1Title: "Código de la TV", s1Desc: "En OpenSofa: Ajustes → Vincular con Celular.", s1Hint: "6 letras o números",
    paste: "Pegar", scanQr: "Escanear QR de la TV", qrModal: "Apunta al QR en la TV", close: "Cerrar",
    s2Title: "Tipo de lista", s2Desc: "Elige el formato de tu proveedor.",
    xtDesc: "Categorías, portadas, series y catch-up", m3uDesc: "Enlace único .m3u o .m3u8",
    s3Title: "Datos de la lista", s3Desc: "Pega un enlace Xtream completo si prefieres.",
    host: "Servidor", user: "Usuario", pass: "Contraseña", show: "Ver", hide: "Ocultar", url: "Enlace M3U",
    smart: "Enlace Xtream detectado y rellenado.", smartUndo: "Usar M3U",
    testPrompt: "Opcional: probar conexión antes de enviar", testBtn: "Probar servidor", testing: "Probando...",
    adv: "Opciones avanzadas (nombre, EPG, TMDB)", name: "Nombre (opcional)", namePh: "Mi lista",
    epg: "EPG — XMLTV o JSON (opcional)", epgHint: "Vacío = EPG nativo de Xtream.",
    tmdb: "Token TMDB temporal (no se guarda)", tmdbHint: "Enviado solo una vez a la TV.",
    remember: "Recordar mi conexión",
    rememberNote: "Opt-in: guarda protocolo, servidor, usuario, contraseña y EPG en localStorage (sin cifrado, solo en este navegador). Códigos y sesiones nunca se guardan.",
    next: "Continuar", back: "Atrás", send: "Enviar a la TV", sending: "Enviando...",
    waitTitle: "Enviado a la TV", waitBody: "Esperando que la TV lea los datos e inicie la sesión autenticada.",
    expTitle: "Código expirado", expBody: "El código venció tras 5 minutos. Genera otro en tu TV.",
    openDash: "Abrir panel de TV", retryNew: "Nuevo código", sendAnother: "Editar / reenviar", copyLink: "Copiar enlace", copied: "¡Copiado!",
    dashSettings: "Conexión", reconnect: "Actualizar", connected: "Conectado", waitingTv: "Esperando TV...",
    profiles: "Perfiles en la TV", newProf: "Nuevo perfil", profPrompt: "Nombre del nuevo perfil (máx. 4):",
    quickLists: "Tu biblioteca", qCont: "Seguir viendo", qFav: "Favoritos", qRec: "Recientes",
    bFilmes: "Películas", bSeries: "Series", bCanais: "En Vivo", bMusica: "Música", categories: "Categorías",
    sortAz: "A–Z", sortYear: "Año", sortRating: "Nota", sortRand: "Al azar", playRandom: "▶ Azar",
    searchPh: "Buscar películas, series...", searchBtn: "Buscar",
    kChUp: "Canal −", kChDown: "Canal +", newPlaylist: "Enviar otra lista", disconnect: "Desconectar",
    playOnTv: "Ver en TV", loading: "Cargando desde la TV...", empty: "Sin resultados.",
    sentPlay: "Reproduciendo en TV: ", sessExpired: "Sesión expirada o desconectada.",
    nHome: "Inicio", nBrowse: "Explorar", nSearch: "Buscar", nRemote: "Control",
    errCode: "Ingresa los 6 caracteres mostrados en la TV.", errHost: "Servidor inválido.",
    errUser: "Ingresa el usuario.", errPass: "Ingresa la contraseña.", errUrl: "Ingresa el enlace M3U.",
    errEpg: "EPG debe empezar con http:// o https://.", errNet: "Error de conexión.",
    okXt: "Conectado ({ms} ms)", okExp: " · hasta {d}", okCon: " · {a}/{m}", okM3u: "M3U válido ({ms} ms)",
    badAuth: "Usuario o contraseña rechazados.", badM3u: "Respondió (HTTP {s}), no parece M3U.",
    badHttp: "Error HTTP {s}.", badTimeout: "Tiempo agotado.", badReach: "Servidor inaccesible.", badLimit: "Demasiadas pruebas seguidas. Espera un minuto."
  },
  en: {
    aside1: "Enter or scan TV pairing code", aside2: "Choose Xtream or M3U", aside3: "Test and send to TV", langTitle: "Language",
    asideQr: "Scan to open pre-paired.",
    trust: "Credentials travel over HTTPS, pairing codes expire in 5 min and delete on first read. Saving locally uses unencrypted browser localStorage.",
    pairChip: "TV:", edit: "Change",
    savedBadge: "Saved connection in this browser", forget: "Forget connection",
    useSaved: "Use saved", editSaved: "Edit",
    st1: "Code", st2: "Type", st3: "Send",
    s1Title: "Enter TV code", s1Desc: "In OpenSofa: Settings → Pair from Phone.", s1Hint: "6 letters or numbers",
    paste: "Paste", scanQr: "Scan QR code on TV", qrModal: "Point camera at the QR code on TV", close: "Close",
    s2Title: "Playlist type", s2Desc: "Select the format from your provider.",
    xtDesc: "Categories, posters, series & catch-up", m3uDesc: "Single .m3u or .m3u8 link",
    s3Title: "Connection details", s3Desc: "Paste a full Xtream URL to auto-fill everything.",
    host: "Server", user: "Username", pass: "Password", show: "Show", hide: "Hide", url: "M3U URL",
    smart: "Xtream URL detected and filled.", smartUndo: "Use M3U",
    testPrompt: "Optional: test before sending", testBtn: "Test server", testing: "Testing...",
    adv: "Advanced (name, EPG, TMDB)", name: "Playlist name (optional)", namePh: "My Playlist",
    epg: "EPG — XMLTV or JSON (optional)", epgHint: "Blank = built-in Xtream EPG.",
    tmdb: "Temporary TMDB token (never saved)", tmdbHint: "Sent once to the TV only.",
    remember: "Remember my connection",
    rememberNote: "Opt-in: stores protocol, server, username, password & EPG in unencrypted localStorage isolated to this browser/origin. Pairing codes and session tokens are never stored.",
    next: "Continue", back: "Back", send: "Send to TV", sending: "Sending...",
    waitTitle: "Sent to TV", waitBody: "Waiting for your TV to read the playlist and open your authenticated session.",
    expTitle: "Code expired", expBody: "This 5-minute code expired. Open Pair from Phone on your TV for a fresh code.",
    openDash: "Open TV dashboard", retryNew: "Enter new code", sendAnother: "Edit / resend", copyLink: "Copy link", copied: "Copied!",
    dashSettings: "Connection", reconnect: "Refresh", connected: "Connected", waitingTv: "Waiting for TV...",
    profiles: "TV Profiles", newProf: "New profile", profPrompt: "New profile name (max 4):",
    quickLists: "Your library", qCont: "Continue", qFav: "Favorites", qRec: "Recent",
    bFilmes: "Movies", bSeries: "Series", bCanais: "Live TV", bMusica: "Music", categories: "Categories",
    sortAz: "A–Z", sortYear: "Year", sortRating: "Rating", sortRand: "Shuffle", playRandom: "▶ Random",
    searchPh: "Search movies, series...", searchBtn: "Search",
    kChUp: "Ch −", kChDown: "Ch +", newPlaylist: "Send another playlist", disconnect: "Disconnect",
    playOnTv: "Play on TV", loading: "Loading from TV...", empty: "Nothing found here.",
    sentPlay: "Playing on TV: ", sessExpired: "Session expired or disconnected.",
    nHome: "Home", nBrowse: "Browse", nSearch: "Search", nRemote: "Remote",
    errCode: "Enter the 6 characters shown on your TV.", errHost: "Enter a valid server.",
    errUser: "Enter your username.", errPass: "Enter your password.", errUrl: "Enter an M3U link.",
    errEpg: "EPG must start with http:// or https://.", errNet: "Connection failed.",
    okXt: "Connected ({ms} ms)", okExp: " · exp {d}", okCon: " · {a}/{m}", okM3u: "Valid M3U ({ms} ms)",
    badAuth: "Username or password rejected.", badM3u: "Responded (HTTP {s}), not M3U.",
    badHttp: "HTTP {s} error.", badTimeout: "Timed out.", badReach: "Server unreachable.", badLimit: "Too many tests in a row. Wait a minute."
  },
  fr: {
    aside1: "Saisissez ou scannez le code TV", aside2: "Choisissez Xtream ou M3U", aside3: "Testez et envoyez sur la TV", langTitle: "Langue",
    asideQr: "Scannez pour ouvrir déjà connecté.",
    trust: "Identifiants transmis en HTTPS, codes expirant après 5 min et supprimés à la 1re lecture. La sauvegarde locale utilise localStorage (non chiffré).",
    pairChip: "TV :", edit: "Changer",
    savedBadge: "Connexion enregistrée dans ce navigateur", forget: "Oublier",
    useSaved: "Utiliser", editSaved: "Modifier",
    st1: "Code", st2: "Type", st3: "Envoyer",
    s1Title: "Code de la TV", s1Desc: "Dans OpenSofa : Réglages → Associer par téléphone.", s1Hint: "6 lettres ou chiffres",
    paste: "Coller", scanQr: "Scanner le QR Code TV", qrModal: "Visez le QR Code sur la TV", close: "Fermer",
    s2Title: "Type de liste", s2Desc: "Choisissez le format de votre fournisseur.",
    xtDesc: "Catégories, affiches, séries et catch-up", m3uDesc: "Lien unique .m3u ou .m3u8",
    s3Title: "Détails de la liste", s3Desc: "Collez un lien Xtream complet pour tout remplir.",
    host: "Serveur", user: "Utilisateur", pass: "Mot de passe", show: "Voir", hide: "Masquer", url: "Lien M3U",
    smart: "Lien Xtream détecté et rempli.", smartUndo: "Utiliser M3U",
    testPrompt: "Optionnel : tester avant d'envoyer", testBtn: "Tester serveur", testing: "Test...",
    adv: "Avancé (nom, EPG, TMDB)", name: "Nom (optionnel)", namePh: "Ma liste",
    epg: "EPG — XMLTV ou JSON (optionnel)", epgHint: "Vide = EPG natif Xtream.",
    tmdb: "Jeton TMDB temporaire (non sauvegardé)", tmdbHint: "Envoyé une seule fois à la TV.",
    remember: "Mémoriser ma connexion",
    rememberNote: "Opt-in : stocke protocole, serveur, identifiant, mot de passe et EPG en localStorage (non chiffré, ce navigateur uniquement). Codes et sessions jamais stockés.",
    next: "Continuer", back: "Retour", send: "Envoyer sur la TV", sending: "Envoi...",
    waitTitle: "Envoyé sur la TV", waitBody: "En attente de lecture par la TV et de la session authentifiée.",
    expTitle: "Code expiré", expBody: "Ce code de 5 minutes a expiré. Générez-en un nouveau sur la TV.",
    openDash: "Ouvrir le panneau TV", retryNew: "Nouveau code", sendAnother: "Modifier / renvoyer", copyLink: "Copier le lien", copied: "Copié !",
    dashSettings: "Connexion", reconnect: "Actualiser", connected: "Connecté", waitingTv: "En attente TV...",
    profiles: "Profils TV", newProf: "Nouveau profil", profPrompt: "Nom du nouveau profil (max 4) :",
    quickLists: "Votre bibliothèque", qCont: "Reprendre", qFav: "Favoris", qRec: "Récents",
    bFilmes: "Films", bSeries: "Séries", bCanais: "Direct", bMusica: "Musique", categories: "Catégories",
    sortAz: "A–Z", sortYear: "Année", sortRating: "Note", sortRand: "Hasard", playRandom: "▶ Hasard",
    searchPh: "Rechercher films, séries...", searchBtn: "Chercher",
    kChUp: "Chaîne −", kChDown: "Chaîne +", newPlaylist: "Envoyer une autre liste", disconnect: "Déconnecter",
    playOnTv: "Lire sur la TV", loading: "Chargement...", empty: "Aucun résultat.",
    sentPlay: "Lecture sur la TV : ", sessExpired: "Session expirée ou déconnectée.",
    nHome: "Accueil", nBrowse: "Explorer", nSearch: "Recherche", nRemote: "Contrôle",
    errCode: "Saisissez les 6 caractères affichés sur la TV.", errHost: "Serveur invalide.",
    errUser: "Saisissez l'utilisateur.", errPass: "Saisissez le mot de passe.", errUrl: "Saisissez le lien M3U.",
    errEpg: "L'EPG doit commencer par http:// ou https://.", errNet: "Échec de connexion.",
    okXt: "Connecté ({ms} ms)", okExp: " · exp. {d}", okCon: " · {a}/{m}", okM3u: "M3U valide ({ms} ms)",
    badAuth: "Identifiant ou mot de passe refusé.", badM3u: "Réponse (HTTP {s}), pas un M3U.",
    badHttp: "Erreur HTTP {s}.", badTimeout: "Délai dépassé.", badReach: "Serveur inaccessible.", badLimit: "Trop de tests à la suite. Attendez une minute."
  },
  de: {
    aside1: "TV-Code eingeben oder scannen", aside2: "Xtream oder M3U wählen", aside3: "Testen und an TV senden", langTitle: "Sprache",
    asideQr: "Scannen zum sofortigen Verbinden.",
    trust: "Zugangsdaten über HTTPS, Codes laufen nach 5 Min. ab und werden beim Lesen gelöscht. Lokales Speichern nutzt unverschlüsseltes localStorage.",
    pairChip: "TV:", edit: "Ändern",
    savedBadge: "Verbindung in diesem Browser gespeichert", forget: "Vergessen",
    useSaved: "Nutzen", editSaved: "Bearbeiten",
    st1: "Code", st2: "Typ", st3: "Senden",
    s1Title: "TV-Code eingeben", s1Desc: "In OpenSofa: Einstellungen → Mit Handy koppeln.", s1Hint: "6 Buchstaben oder Zahlen",
    paste: "Einfügen", scanQr: "TV-QR-Code scannen", qrModal: "Kamera auf den QR-Code richten", close: "Schließen",
    s2Title: "Playlist-Typ", s2Desc: "Wähle das Format deines Anbieters.",
    xtDesc: "Kategorien, Cover, Serien & Catch-up", m3uDesc: "Einzelner .m3u oder .m3u8 Link",
    s3Title: "Verbindungsdaten", s3Desc: "Vollständigen Xtream-Link einfügen zum Auto-Ausfüllen.",
    host: "Server", user: "Benutzer", pass: "Passwort", show: "Zeigen", hide: "Ausbl.", url: "M3U-Link",
    smart: "Xtream-Link erkannt und ausgefüllt.", smartUndo: "M3U nutzen",
    testPrompt: "Optional: vor dem Senden testen", testBtn: "Server testen", testing: "Teste...",
    adv: "Erweitert (Name, EPG, TMDB)", name: "Name (optional)", namePh: "Meine Liste",
    epg: "EPG — XMLTV oder JSON (optional)", epgHint: "Leer = integriertes Xtream-EPG.",
    tmdb: "Temporäres TMDB-Token (nicht gespeichert)", tmdbHint: "Wird nur einmal an die TV gesendet.",
    remember: "Verbindung merken",
    rememberNote: "Opt-in: speichert Protokoll, Server, Benutzer, Passwort & EPG unverschlüsselt im localStorage dieses Browsers. Codes und Sessions nie.",
    next: "Weiter", back: "Zurück", send: "An TV senden", sending: "Sende...",
    waitTitle: "An TV gesendet", waitBody: "Warte auf TV, um die Playlist zu lesen und die Sitzung zu starten.",
    expTitle: "Code abgelaufen", expBody: "Dieser 5-Minuten-Code ist abgelaufen. Erstelle einen neuen auf der TV.",
    openDash: "TV-Panel öffnen", retryNew: "Neuer Code", sendAnother: "Bearbeiten / erneut", copyLink: "Link kopieren", copied: "Kopiert!",
    dashSettings: "Verbindung", reconnect: "Aktual.", connected: "Verbunden", waitingTv: "Warte auf TV...",
    profiles: "TV-Profile", newProf: "Neues Profil", profPrompt: "Name für neues Profil (max. 4):",
    quickLists: "Deine Mediathek", qCont: "Weiterschauen", qFav: "Favoriten", qRec: "Zuletzt",
    bFilmes: "Filme", bSeries: "Serien", bCanais: "Live-TV", bMusica: "Musik", categories: "Kategorien",
    sortAz: "A–Z", sortYear: "Jahr", sortRating: "Wertung", sortRand: "Zufall", playRandom: "▶ Zufall",
    searchPh: "Filme, Serien suchen...", searchBtn: "Suchen",
    kChUp: "Sender −", kChDown: "Sender +", newPlaylist: "Andere Liste senden", disconnect: "Trennen",
    playOnTv: "Auf TV abspielen", loading: "Lädt...", empty: "Nichts gefunden.",
    sentPlay: "Läuft auf TV: ", sessExpired: "Sitzung abgelaufen oder getrennt.",
    nHome: "Start", nBrowse: "Entdecken", nSearch: "Suche", nRemote: "Steuerung",
    errCode: "Gib die 6 Zeichen auf dem TV ein.", errHost: "Ungültiger Server.",
    errUser: "Benutzer eingeben.", errPass: "Passwort eingeben.", errUrl: "M3U-Link eingeben.",
    errEpg: "EPG muss mit http:// oder https:// beginnen.", errNet: "Verbindung fehlgeschlagen.",
    okXt: "Verbunden ({ms} ms)", okExp: " · bis {d}", okCon: " · {a}/{m}", okM3u: "Gültige M3U ({ms} ms)",
    badAuth: "Benutzer oder Passwort abgelehnt.", badM3u: "Antwort (HTTP {s}), keine M3U.",
    badHttp: "HTTP-Fehler {s}.", badTimeout: "Zeitüberschreitung.", badReach: "Server nicht erreichbar.", badLimit: "Zu viele Tests hintereinander. Warte eine Minute."
  }
};

const LANGS = [
  { code: "pt", short: "PT", name: "Português", region: "Brasil", flag: '<svg class="flag-svg" viewBox="0 0 28 20" aria-hidden="true"><rect width="28" height="20" fill="#009b3a"/><polygon points="14,2 25,10 14,18 3,10" fill="#fedf00"/><circle cx="14" cy="10" r="4.3" fill="#002776"/><path d="M9.9 9.3c2.4-1 5.7-.9 8.2.5" stroke="#fff" stroke-width="1" fill="none"/></svg>' },
  { code: "es", short: "ES", name: "Español", region: "España / LATAM", flag: '<svg class="flag-svg" viewBox="0 0 28 20" aria-hidden="true"><rect width="28" height="20" fill="#aa151b"/><rect y="5" width="28" height="10" fill="#f1bf00"/></svg>' },
  { code: "en", short: "EN", name: "English", region: "United States", flag: '<svg class="flag-svg" viewBox="0 0 28 20" aria-hidden="true"><rect width="28" height="20" fill="#fff"/><path d="M0 0h28v2H0zm0 4h28v2H0zm0 4h28v2H0zm0 4h28v2H0zm0 4h28v2H0zm0 4h28v2H0z" fill="#b22234"/><rect width="12" height="10.5" fill="#3c3b6e"/></svg>' },
  { code: "fr", short: "FR", name: "Français", region: "France", flag: '<svg class="flag-svg" viewBox="0 0 28 20" aria-hidden="true"><rect width="9.4" height="20" fill="#002395"/><rect x="9.4" width="9.2" height="20" fill="#fff"/><rect x="18.6" width="9.4" height="20" fill="#ed2939"/></svg>' },
  { code: "de", short: "DE", name: "Deutsch", region: "Deutschland", flag: '<svg class="flag-svg" viewBox="0 0 28 20" aria-hidden="true"><rect width="28" height="6.7" fill="#000"/><rect y="6.7" width="28" height="6.6" fill="#dd0000"/><rect y="13.3" width="28" height="6.7" fill="#ffce00"/></svg>' },
];

function detectLang() {
  const n = (navigator.language || "en").toLowerCase();
  for (const l of LANGS) if (n.startsWith(l.code)) return l.code;
  return "en";
}

const $ = (id) => document.getElementById(id);
const S = {
  lang: detectLang(),
  screen: "pair", // "pair" | "dash"
  step: 1,
  mode: "xtream",
  tab: "Home",
  browseSec: "filmes",
  quickSec: "continue",
  pairCode: "",
  sessionToken: "", // Memory only — NEVER stored in localStorage!
  qrPaired: false,
  sending: false,
  checking: false,
  expired: false,
  lastM3u: "",
  countdown: null,
  pollTimer: null,
  sessionData: null,
  lastProfileId: "",
  qrStream: null,
  qrRaf: null,
  detailItem: null,
  reqSeq: 0,
  catCache: {},
  itemCache: {},
  browseItems: [],
  browseSort: "az",
};

function readJson(k) {
  try { const r = localStorage.getItem(k); return r ? JSON.parse(r) : null; } catch { return null; }
}
function writeJson(k, v) {
  try { localStorage.setItem(k, JSON.stringify(v)); } catch {}
}
function savePrefs() {
  writeJson(PREF_KEY, { lang: S.lang, lastProfileId: S.lastProfileId });
}
function saveConnectionIfOptIn() {
  if (!$("chkRemember").checked) return;
  // Never store pairing codes, session tokens, or temporary TMDB tokens.
  writeJson(CONN_KEY, {
    mode: S.mode,
    hostProto: $("hostProto").value,
    host: $("host").value.trim(),
    user: $("user").value.trim(),
    pass: $("pass").value,
    urlProto: $("urlProto").value,
    url: $("url").value.trim(),
    name: $("name").value.trim(),
    epg: $("epg").value.trim(),
    savedAt: new Date().toISOString().slice(0, 10),
  });
}
function applySavedConnection(saved) {
  if (!saved) return;
  setMode(saved.mode === "m3u" ? "m3u" : "xtream");
  if (saved.hostProto) $("hostProto").value = saved.hostProto;
  if (saved.host) $("host").value = saved.host;
  if (saved.user) $("user").value = saved.user;
  if (saved.pass) $("pass").value = saved.pass;
  if (saved.urlProto) $("urlProto").value = saved.urlProto;
  if (saved.url) $("url").value = saved.url;
  if (saved.name) $("name").value = saved.name;
  if (saved.epg) $("epg").value = saved.epg;
  $("chkRemember").checked = true;
}
function renderSavedCard() {
  const saved = readJson(CONN_KEY);
  const show = saved && S.screen === "pair" && $("waitingView").classList.contains("hidden");
  $("savedCard").classList.toggle("hidden", !show);
  if (!show) return;
  const label = saved.mode === "m3u"
    ? "M3U · " + (saved.url || "").slice(0, 42)
    : "Xtream · " + (saved.host || "") + (saved.user ? " (" + saved.user + ")" : "");
  $("savedMeta").textContent = saved.name ? saved.name + " — " + label : label;
}
function forgetConnection() {
  try { localStorage.removeItem(CONN_KEY); } catch {}
  $("chkRemember").checked = false;
  ["host", "user", "pass", "url", "name", "epg"].forEach((id) => ($(id).value = ""));
  renderSavedCard();
  resetTest();
}

function cleanCode(r) { return String(r || "").replace(/[^A-Za-z0-9]/g, "").toUpperCase().slice(0, 6); }
function fmtCode(r) { const c = cleanCode(r); return c.length > 3 ? c.slice(0, 3) + "-" + c.slice(3) : c; }
function fmtTime(sec) {
  const s = Math.max(0, parseInt(sec || 0, 10) || 0);
  const h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60), x = s % 60;
  return h > 0 ? h + ":" + String(m).padStart(2, "0") + ":" + String(x).padStart(2, "0") : m + ":" + String(x).padStart(2, "0");
}
function splitProto(raw, sel) {
  const t = String(raw || "").trim(), l = t.toLowerCase();
  if (l.startsWith("https://")) { sel.value = "https://"; return t.slice(8); }
  if (l.startsWith("http://")) { sel.value = "http://"; return t.slice(7); }
  return t;
}
function fullUrl(inp, sel) { const v = splitProto(inp.value, sel); return v ? sel.value + v : ""; }
function isHttpUrl(v) { try { const u = new URL(v); return (u.protocol === "http:" || u.protocol === "https:") && Boolean(u.hostname); } catch { return false; } }
function parseXtream(v) {
  try {
    const u = new URL(v);
    const user = u.searchParams.get("username"), pass = u.searchParams.get("password");
    if ((u.protocol === "http:" || u.protocol === "https:") && user && pass) return { proto: u.protocol + "//", host: u.host, user, pass };
  } catch {}
  return null;
}
function setAlert(id, text, kind) {
  const el = $(id); el.textContent = text || ""; el.className = "alert" + (kind ? " " + kind : "");
}
function clearErrs() {
  ["errCode", "errHost", "errUser", "errPass", "errUrl", "errEpg"].forEach((id) => ($(id).textContent = ""));
  ["rowHost", "rowUser", "rowPass", "rowUrl", "rowEpg"].forEach((id) => $(id).classList.remove("invalid"));
  $("codeWrap").classList.remove("invalid");
  setAlert("sendAlert", "", "");
}
function resetTest() {
  $("testStrip").className = "test-strip";
  $("testMsg").textContent = T[S.lang].testPrompt;
  $("btnCheck").textContent = T[S.lang].testBtn;
  $("btnCheck").disabled = false;
}

function renderSlots() {
  const c = cleanCode($("code").value);
  document.querySelectorAll("#codeWrap .slot").forEach((el, i) => {
    const ch = c[i] || "";
    el.textContent = ch;
    el.classList.toggle("filled", Boolean(ch));
    el.classList.toggle("cur", i === Math.min(c.length, 5));
  });
  if (c.length === 6) $("asideQr").src = "/api/qr?code=" + c;
}

function renderLangPicker() {
  const cur = LANGS.find((l) => l.code === S.lang) || LANGS[2];
  $("curFlag").innerHTML = cur.flag;
  $("curLangCode").textContent = cur.short;
  const list = $("langList");
  if (!list) return;
  list.innerHTML = "";
  for (const l of LANGS) {
    const btn = document.createElement("button");
    btn.type = "button";
    btn.className = "lang-opt" + (l.code === S.lang ? " on" : "");
    btn.innerHTML = '<span class="lang-opt-left">' + l.flag + '<span><strong>' + l.name + '</strong><small>' + l.region + '</small></span></span>' + (l.code === S.lang ? '<span class="lang-check">✓</span>' : "");
    btn.addEventListener("click", () => {
      S.lang = l.code;
      savePrefs();
      syncLang();
      $("langModal").classList.add("hidden");
    });
    list.appendChild(btn);
  }
}

function syncLang() {
  const d = T[S.lang];
  document.documentElement.lang = S.lang === "pt" ? "pt-BR" : S.lang;
  renderLangPicker();
  const map = {
    tAside1: d.aside1, tAside2: d.aside2, tAside3: d.aside3, tAsideQr: d.asideQr, tAsideTrust: d.trust, tTrust: d.trust,
    tPairChip: d.pairChip, btnEditPairCode: d.edit, tSavedBadge: d.savedBadge, btnForget: d.forget,
    btnUseSaved: d.useSaved, btnEditSaved: d.editSaved, tSt1: d.st1, tSt2: d.st2, tSt3: d.st3,
    tS1Title: d.s1Title, tS1Desc: d.s1Desc, tS1Hint: d.s1Hint, btnPasteCode: d.paste, tScanQr: d.scanQr,
    tQrModal: d.qrModal, tLangTitle: d.langTitle, btnCloseLang: d.close, btnCloseQr: d.close, tS2Title: d.s2Title, tS2Desc: d.s2Desc,
    tXtDesc: d.xtDesc, tM3uDesc: d.m3uDesc, tS3Title: d.s3Title, tS3Desc: d.s3Desc,
    tHost: d.host, tUser: d.user, tPass: d.pass, btnPasteHost: d.paste, btnPasteUrl: d.paste,
    tUrl: d.url, tSmart: d.smart, btnSmartUndo: d.smartUndo, tAdv: d.adv, tName: d.name,
    tEpg: d.epg, tEpgHint: d.epgHint, tTmdb: d.tmdb, tTmdbHint: d.tmdbHint,
    tRemember: d.remember, tRememberNote: d.rememberNote, btnBack: d.back,
    btnWaitOpenDash: d.openDash, btnWaitCopy: d.copyLink, btnDashSettings: d.dashSettings,
    btnReconnect: d.reconnect, tProfiles: d.profiles, tQuickLists: d.quickLists,
    qContinue: d.qCont, qFavorites: d.qFav, qRecents: d.qRec,
    bFilmes: d.bFilmes, bSeries: d.bSeries, bCanais: d.bCanais, bMusica: d.bMusica, btnCatBack: "← " + d.categories,
    sAz: d.sortAz, sYear: d.sortYear, sRating: d.sortRating, sRand: d.sortRand, btnPlayRandom: d.playRandom,
    btnSearch: d.searchBtn, kBack: d.back, kChUp: d.kChUp, kChDown: d.kChDown,
    btnNewPlaylist: d.newPlaylist, btnDisconnect: d.disconnect, dtPlayBtn: d.playOnTv, dtCloseBtn: d.close,
    nHome: d.nHome, nBrowse: d.nBrowse, nSearch: d.nSearch, nRemote: d.nRemote,
  };
  for (const k in map) if ($(k)) $(k).textContent = map[k];
  $("name").placeholder = d.namePh;
  $("searchQuery").placeholder = d.searchPh;
  $("btnTogglePass").textContent = $("pass").type === "password" ? d.show : d.hide;
  if (!S.checking && $("testStrip").className === "test-strip") resetTest();
  syncWaitText();
  syncDock();
}

function syncWaitText() {
  const d = T[S.lang];
  if (S.expired) {
    $("waitIcon").textContent = "!"; $("waitIcon").className = "state-icon warn";
    $("tWaitTitle").textContent = d.expTitle; $("tWaitBody").textContent = d.expBody;
    $("timerBox").classList.add("expired"); $("btnWaitRetry").textContent = d.retryNew;
    $("btnWaitOpenDash").classList.add("hidden");
  } else {
    $("waitIcon").textContent = "✓"; $("waitIcon").className = "state-icon ok";
    $("tWaitTitle").textContent = d.waitTitle; $("tWaitBody").textContent = d.waitBody;
    $("timerBox").classList.remove("expired"); $("btnWaitRetry").textContent = d.sendAnother;
    $("btnWaitOpenDash").classList.toggle("hidden", !S.sessionToken);
  }
}

function setMode(m) {
  S.mode = m;
  const x = m === "xtream";
  $("typeXtream").classList.toggle("on", x); $("typeXtream").setAttribute("aria-checked", String(x));
  $("typeM3u").classList.toggle("on", !x); $("typeM3u").setAttribute("aria-checked", String(!x));
  $("xtreamFields").classList.toggle("hidden", !x); $("m3uFields").classList.toggle("hidden", x);
  resetTest(); clearErrs();
}

function setStep(n) {
  S.step = n;
  const waiting = !$("waitingView").classList.contains("hidden");
  $("stepper").classList.toggle("hidden", waiting);
  [1, 2, 3].forEach((k) => {
    $("step" + k).classList.toggle("hidden", waiting || k !== n);
    const b = $("st" + k);
    b.classList.toggle("active", k === n);
    b.classList.toggle("done", k < n);
    b.disabled = k > 1 && cleanCode($("code").value).length !== 6;
  });
  document.querySelectorAll("#asideSteps li").forEach((li) => {
    const k = Number(li.dataset.step);
    li.classList.toggle("active", k === n);
    li.classList.toggle("done", k < n || waiting);
  });
  const c = cleanCode($("code").value);
  $("pairChip").classList.toggle("hidden", !(S.screen === "pair" && !waiting && c.length === 6 && (n > 1 || S.qrPaired)));
  if (c.length === 6) $("pairChipCode").textContent = fmtCode(c);
  renderSavedCard();
  syncDock();
}

function syncDock() {
  const d = T[S.lang];
  const isPair = S.screen === "pair";
  const waiting = !$("waitingView").classList.contains("hidden");
  $("ctaRow").classList.toggle("hidden", !isPair || waiting);
  $("appNav").classList.toggle("hidden", isPair);
  if (isPair && !waiting) {
    $("btnBack").classList.toggle("hidden", S.step <= 1);
    $("ctaRow").classList.toggle("single", S.step <= 1);
    $("btnNext").disabled = S.sending;
    $("btnNext").innerHTML = S.step === 3
      ? (S.sending ? '<span class="spinner"></span><span>' + d.sending + "</span>" : d.send)
      : d.next;
  }
}

function setScreen(scr) {
  S.screen = scr;
  $("pairView").classList.toggle("hidden", scr !== "pair");
  $("dashView").classList.toggle("hidden", scr !== "dash");
  if (scr === "dash") {
    startSessionPoll();
    if (S.tab === "Home") loadQuickList(S.quickSec);
    else if (S.tab === "Browse") loadBrowseCategories(S.browseSec);
  } else {
    stopSessionPoll();
    renderSavedCard();
  }
  syncDock();
}

function setDashTab(tab) {
  S.tab = tab;
  ["Home", "Browse", "Search", "Remote"].forEach((t) => $("tab" + t).classList.toggle("hidden", t !== tab));
  document.querySelectorAll("#appNav button").forEach((b) => b.classList.toggle("on", b.dataset.tab === tab));
  if (tab === "Home") loadQuickList(S.quickSec);
  if (tab === "Browse") loadBrowseCategories(S.browseSec);
}

function startCountdown(sec) {
  if (S.countdown) clearInterval(S.countdown);
  S.expired = false; syncWaitText();
  let left = sec;
  const draw = () => {
    $("waitTimer").textContent = String(Math.floor(left / 60)).padStart(2, "0") + ":" + String(left % 60).padStart(2, "0");
  };
  draw();
  S.countdown = setInterval(() => {
    left = Math.max(0, left - 1); draw();
    if (left === 0) { clearInterval(S.countdown); S.countdown = null; S.expired = true; syncWaitText(); }
  }, 1000);
}

function applySmart(raw, fromM3u) {
  const p = parseXtream(raw);
  if (!p) return false;
  if (fromM3u) S.lastM3u = raw;
  $("hostProto").value = p.proto; $("host").value = p.host; $("user").value = p.user; $("pass").value = p.pass;
  setMode("xtream");
  $("btnSmartUndo").classList.toggle("hidden", !fromM3u);
  $("smartToast").classList.remove("hidden");
  return true;
}

async function runCheck() {
  if (S.checking) return;
  clearErrs();
  const d = T[S.lang];
  let payload;
  if (S.mode === "xtream") {
    const host = fullUrl($("host"), $("hostProto")).replace(/\\/+$/, "");
    const user = $("user").value.trim(), pass = $("pass").value.trim();
    if (!isHttpUrl(host)) { $("rowHost").classList.add("invalid"); $("errHost").textContent = d.errHost; return; }
    if (!user) { $("rowUser").classList.add("invalid"); $("errUser").textContent = d.errUser; return; }
    if (!pass) { $("rowPass").classList.add("invalid"); $("errPass").textContent = d.errPass; return; }
    payload = { mode: "xtream", host, user, pass };
  } else {
    const u = fullUrl($("url"), $("urlProto"));
    if (!isHttpUrl(u)) { $("rowUrl").classList.add("invalid"); $("errUrl").textContent = d.errUrl; return; }
    payload = { mode: "m3u", url: u };
  }
  S.checking = true; $("btnCheck").disabled = true; $("btnCheck").textContent = d.testing;
  $("testStrip").className = "test-strip";
  $("testMsg").innerHTML = '<span class="spinner light" style="display:inline-block;vertical-align:-3px;margin-right:8px"></span>' + d.testing;
  try {
    const r = await fetch("/api/check", { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(payload) });
    const j = await r.json().catch(() => ({}));
    if (j.ok) {
      $("testStrip").className = "test-strip ok";
      let msg = S.mode === "xtream" ? d.okXt.replace("{ms}", String(j.latencyMs || 0)) : d.okM3u.replace("{ms}", String(j.latencyMs || 0));
      if (j.expDate) msg += d.okExp.replace("{d}", j.expDate);
      if (j.maxCons) msg += d.okCon.replace("{a}", j.activeCons || "0").replace("{m}", j.maxCons);
      $("testMsg").textContent = "✓ " + msg;
    } else {
      $("testStrip").className = "test-strip err";
      const e = j.error;
      $("testMsg").textContent = "✗ " + (r.status === 429 ? d.badLimit : e === "auth_failed" ? d.badAuth : e === "not_m3u" ? d.badM3u.replace("{s}", String(j.status || "?")) : e === "http_error" ? d.badHttp.replace("{s}", String(j.status || "?")) : e === "timeout" ? d.badTimeout : d.badReach);
    }
  } catch {
    $("testStrip").className = "test-strip err"; $("testMsg").textContent = "✗ " + d.badReach;
  } finally {
    S.checking = false; $("btnCheck").disabled = false; $("btnCheck").textContent = T[S.lang].testBtn;
  }
}

async function submitPair() {
  if (S.sending) return;
  clearErrs();
  const d = T[S.lang];
  const c = cleanCode($("code").value);
  if (c.length !== 6) { setStep(1); $("codeWrap").classList.add("invalid"); $("errCode").textContent = d.errCode; return; }
  const epgVal = $("epg").value.trim();
  if (epgVal && !isHttpUrl(epgVal)) { $("advDetails").open = true; $("rowEpg").classList.add("invalid"); $("errEpg").textContent = d.errEpg; return; }
  let payload;
  if (S.mode === "xtream") {
    const host = fullUrl($("host"), $("hostProto")).replace(/\\/+$/, "");
    const user = $("user").value.trim(), pass = $("pass").value.trim();
    if (!isHttpUrl(host)) { $("rowHost").classList.add("invalid"); $("errHost").textContent = d.errHost; return; }
    if (!user) { $("rowUser").classList.add("invalid"); $("errUser").textContent = d.errUser; return; }
    if (!pass) { $("rowPass").classList.add("invalid"); $("errPass").textContent = d.errPass; return; }
    payload = { mode: "xtream", name: $("name").value.trim(), host, user, pass, epgUrl: epgVal, tmdbToken: $("tmdbToken").value.trim() };
  } else {
    const u = fullUrl($("url"), $("urlProto"));
    if (!isHttpUrl(u)) { $("rowUrl").classList.add("invalid"); $("errUrl").textContent = d.errUrl; return; }
    payload = { mode: "m3u", name: $("name").value.trim(), url: u, epgUrl: epgVal, tmdbToken: $("tmdbToken").value.trim() };
  }
  saveConnectionIfOptIn();
  S.sending = true; syncDock();
  try {
    const r = await fetch("/api/pair/" + c, { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(payload) });
    const j = await r.json().catch(() => ({}));
    if (!r.ok) { setAlert("sendAlert", j.error || d.errNet, "err"); return; }
    S.pairCode = c;
    S.sessionToken = j.companionToken || "";
    $("waitCode").textContent = fmtCode(c);
    $("waitingView").classList.remove("hidden");
    setStep(3);
    startCountdown(j.ttlSeconds || 300);
    // Watch for TV to read payload and become active, then transition straight into dashboard.
    startSessionPoll(true);
  } catch {
    setAlert("sendAlert", d.errNet, "err");
  } finally {
    S.sending = false; syncDock();
  }
}

/* Authenticated Companion API helpers */
function authHeaders() {
  return { "Content-Type": "application/json", "X-Companion-Token": S.sessionToken };
}
async function sendCmd(cmd) {
  if (!S.pairCode || !S.sessionToken) return false;
  const r = await fetch("/api/cmd/" + S.pairCode, { method: "POST", headers: authHeaders(), body: JSON.stringify(cmd) });
  if (r.status === 401 || r.status === 404) {
    setAlert("dashAlert", T[S.lang].sessExpired, "err");
    $("dashDot").className = "dot warn";
    return false;
  }
  return r.ok;
}
async function cmdAndAwaitResults(cmd, gridEl, expectKind, expectSec) {
  const mySeq = ++S.reqSeq;
  if (gridEl) showSkeleton(gridEl, 6);
  setAlert("dashAlert", "", "");
  const ok = await sendCmd(cmd);
  if (!ok || mySeq !== S.reqSeq) return null;
  const delays = [250, 350, 450, 550, 650, 650, 750, 750, 750, 750, 750, 750];
  for (let i = 0; i < delays.length; i++) {
    await new Promise((res) => setTimeout(res, delays[i]));
    if (mySeq !== S.reqSeq) return null;
    try {
      const r = await fetch("/api/results/" + S.pairCode, { headers: authHeaders() });
      if (mySeq !== S.reqSeq) return null;
      if (r.status === 200) {
        const data = await r.json();
        if (expectKind && data.kind && data.kind !== expectKind) continue;
        if (expectSec && data.section && data.section !== expectSec) continue;
        return data;
      }
      if (r.status === 401 || r.status === 404) { setAlert("dashAlert", T[S.lang].sessExpired, "err"); return null; }
    } catch {}
  }
  return mySeq === S.reqSeq ? { items: [], categories: [] } : null;
}

function stopSessionPoll() { if (S.pollTimer) { clearInterval(S.pollTimer); S.pollTimer = null; } }
function startSessionPoll(autoEnterDash) {
  stopSessionPoll();
  const check = async () => {
    if (!S.pairCode || !S.sessionToken) return;
    try {
      const r = await fetch("/api/session/" + S.pairCode, { headers: authHeaders() });
      if (r.status === 200) {
        const s = await r.json();
        S.sessionData = s;
        if (s.active) {
          renderSession(s);
          if (autoEnterDash && S.screen === "pair" && !$("waitingView").classList.contains("hidden")) {
            if (S.countdown) clearInterval(S.countdown);
            setScreen("dash");
          }
        }
      } else if (r.status === 401 || r.status === 404) {
        $("dashDot").className = "dot warn";
        $("dashStatus").textContent = T[S.lang].sessExpired;
      }
    } catch {}
  };
  check();
  S.pollTimer = setInterval(check, 5000);
}

function renderSession(s) {
  $("dashTvName").textContent = s.deviceName || "Roku TV";
  $("dashDot").className = "dot ok";
  const counts = [];
  if (s.filmes > 0) counts.push(s.filmes + " VOD");
  if (s.series > 0) counts.push(s.series + " Series");
  if (s.canais > 0) counts.push(s.canais + " Live");
  $("dashStatus").textContent = [T[S.lang].connected, ...counts].join(" · ");

  // Now Playing
  const np = s.nowPlaying;
  $("nowCard").classList.toggle("hidden", !np || !np.title);
  if (np && np.title) {
    $("nowTitle").textContent = np.title;
    $("nowMeta").textContent = [np.state, np.dur > 0 ? fmtTime(np.pos) + " / " + fmtTime(np.dur) : ""].filter(Boolean).join(" · ");
    $("nowProg").style.width = np.dur > 0 ? Math.min(100, Math.round((np.pos / np.dur) * 100)) + "%" : "0%";
    if (np.poster) { $("nowPoster").src = np.poster; $("nowPoster").classList.remove("hidden"); $("nowCard").style.gridTemplateColumns = "56px minmax(0, 1fr)"; }
    else { $("nowPoster").removeAttribute("src"); $("nowPoster").classList.add("hidden"); $("nowCard").style.gridTemplateColumns = "minmax(0, 1fr)"; }
  }

  // Profiles (real TV profiles, colored monogram avatars)
  const pRow = $("profilesRow");
  pRow.innerHTML = "";
  const profs = Array.isArray(s.profiles) && s.profiles.length ? s.profiles : [{ id: "", name: "Principal" }];
  profs.forEach((pf, idx) => {
    const btn = document.createElement("button");
    btn.type = "button";
    btn.className = "prof" + (pf.id === s.activeProfileId ? " on" : "");
    const av = document.createElement("div");
    av.className = "avatar";
    av.style.background = AV_COLORS[idx % AV_COLORS.length];
    av.textContent = (pf.name || "P").trim().slice(0, 1).toUpperCase();
    const nm = document.createElement("span");
    nm.textContent = pf.name || "Principal";
    btn.appendChild(av); btn.appendChild(nm);
    btn.addEventListener("click", async () => {
      S.lastProfileId = pf.id; savePrefs();
      await sendCmd({ action: "select_profile", profileId: pf.id });
      setTimeout(() => startSessionPoll(false), 900);
    });
    pRow.appendChild(btn);
  });
  if (profs.length < 4) {
    const add = document.createElement("button");
    add.type = "button"; add.className = "prof prof-add";
    const av = document.createElement("div"); av.className = "avatar"; av.textContent = "+";
    const nm = document.createElement("span"); nm.textContent = T[S.lang].newProf;
    add.appendChild(av); add.appendChild(nm);
    add.addEventListener("click", async () => {
      const pname = prompt(T[S.lang].profPrompt);
      if (pname && pname.trim()) {
        await sendCmd({ action: "create_profile", name: pname.trim().slice(0, 32) });
        setTimeout(() => startSessionPoll(false), 900);
      }
    });
    pRow.appendChild(add);
  }
}

function showSkeleton(el, n) {
  el.innerHTML = "";
  for (let i = 0; i < n; i++) {
    const s = document.createElement("div");
    s.className = "skel"; s.style.aspectRatio = "2 / 3";
    el.appendChild(s);
  }
}

function renderPosterGrid(el, items, isLive) {
  el.innerHTML = "";
  if (!items || !items.length) {
    const p = document.createElement("p");
    p.className = "hint"; p.style.gridColumn = "1 / -1"; p.textContent = T[S.lang].empty;
    el.appendChild(p); return;
  }
  for (const it of items) {
    const btn = document.createElement("button");
    btn.type = "button"; btn.className = "card";
    if (it.poster) {
      const img = document.createElement("img");
      img.className = "card-img" + (isLive || it.section === "canais" ? " live" : "");
      img.src = it.poster; img.alt = ""; img.referrerPolicy = "no-referrer"; img.loading = "lazy"; img.decoding = "async";
      btn.appendChild(img);
    } else {
      const ph = document.createElement("div");
      ph.className = "card-img" + (isLive || it.section === "canais" ? " live" : "");
      btn.appendChild(ph);
    }
    const t = document.createElement("div"); t.className = "card-title"; t.textContent = it.title;
    const sub = document.createElement("div"); sub.className = "card-sub";
    sub.textContent = it.nowText || [it.year, it.rating ? "★ " + it.rating : "", it.group].filter(Boolean).join(" · ");
    btn.appendChild(t); btn.appendChild(sub);
    btn.addEventListener("click", () => openItemDetail(it));
    el.appendChild(btn);
  }
}

async function loadQuickList(sec) {
  S.quickSec = sec;
  document.querySelectorAll("[data-q]").forEach((b) => b.classList.toggle("on", b.dataset.q === sec));
  const data = await cmdAndAwaitResults({ action: "browse", section: sec }, $("homeGrid"), "items", sec);
  if (data) renderPosterGrid($("homeGrid"), data.items || [], false);
}

function sortBrowseItems(items, sortMode) {
  const arr = items.slice();
  if (sortMode === "year") {
    arr.sort((a, b) => (parseInt(b.year || "0", 10) || 0) - (parseInt(a.year || "0", 10) || 0));
  } else if (sortMode === "rating") {
    arr.sort((a, b) => (parseFloat(b.rating || "0") || 0) - (parseFloat(a.rating || "0") || 0));
  } else if (sortMode === "rand") {
    for (let i = arr.length - 1; i > 0; i--) {
      const j = Math.floor(Math.random() * (i + 1));
      const tmp = arr[i]; arr[i] = arr[j]; arr[j] = tmp;
    }
  } else {
    arr.sort((a, b) => String(a.title || "").localeCompare(String(b.title || "")));
  }
  return arr;
}

function renderSortedBrowse() {
  document.querySelectorAll("[data-sort]").forEach((b) => b.classList.toggle("on", b.dataset.sort === S.browseSort));
  const sorted = sortBrowseItems(S.browseItems, S.browseSort);
  renderPosterGrid($("browseGrid"), sorted, S.browseSec === "canais" || S.browseSec === "musica");
}

function renderCatRows(sec, cats) {
  const box = $("catList"); box.innerHTML = "";
  if (!cats.length) { box.innerHTML = '<p class="hint">' + T[S.lang].empty + "</p>"; return; }
  for (const c of cats) {
    const row = document.createElement("button");
    row.type = "button"; row.className = "cat-row";
    const t = document.createElement("span"); t.textContent = c.title;
    const cnt = document.createElement("span"); cnt.textContent = c.count > 0 ? String(c.count) : "›";
    row.appendChild(t); row.appendChild(cnt);
    row.addEventListener("click", async () => {
      $("catList").classList.add("hidden");
      $("catCrumbWrap").classList.remove("hidden");
      $("catCrumb").textContent = c.title;
      $("browseTools").classList.remove("hidden");
      $("browseGrid").classList.remove("hidden");
      const ck = sec + ":" + c.idx;
      const hit = S.itemCache[ck];
      if (hit && Date.now() - hit.ts < 300000) {
        S.browseItems = hit.items;
        renderSortedBrowse();
        return;
      }
      const res = await cmdAndAwaitResults({ action: "browse", section: sec, categoryIdx: c.idx }, $("browseGrid"), "items", sec);
      if (res) {
        S.browseItems = res.items || [];
        S.itemCache[ck] = { ts: Date.now(), items: S.browseItems };
        renderSortedBrowse();
      }
    });
    box.appendChild(row);
  }
}

async function loadBrowseCategories(sec) {
  S.browseSec = sec;
  document.querySelectorAll("[data-sec]").forEach((b) => b.classList.toggle("on", b.dataset.sec === sec));
  $("catCrumbWrap").classList.add("hidden");
  $("browseTools").classList.add("hidden");
  $("browseGrid").classList.add("hidden");
  $("catList").classList.remove("hidden");
  if (S.catCache[sec] && S.catCache[sec].length) {
    renderCatRows(sec, S.catCache[sec]);
    return;
  }
  $("catList").innerHTML = '<div class="skel" style="height:44px"></div><div class="skel" style="height:44px"></div>';
  const data = await cmdAndAwaitResults({ action: "browse", section: sec, categoryIdx: -1 }, null, "categories", sec);
  if (!data) return;
  const cats = data.categories || [];
  if (cats.length) S.catCache[sec] = cats;
  renderCatRows(sec, cats);
}

async function openItemDetail(it) {
  S.detailItem = it;
  $("dtTitle").textContent = it.title;
  $("dtMeta").textContent = [it.section === "canais" ? "Live TV" : it.section === "series" ? "Series" : "Movie", it.year, it.rating ? "★ " + it.rating : "", it.group].filter(Boolean).join(" · ");
  $("dtPlot").textContent = it.plot || it.nowText || "";
  if (it.poster) { $("dtPoster").src = it.poster; $("dtPoster").classList.remove("hidden"); }
  else { $("dtPoster").classList.add("hidden"); }
  $("dtEps").innerHTML = "";
  $("dtEps").classList.add("hidden");
  $("dtPlayBtn").classList.toggle("hidden", it.section === "series" && !it.streamId);
  $("detailModal").classList.remove("hidden");

  if (it.section === "series" && it.seriesId) {
    $("dtEps").classList.remove("hidden");
    $("dtEps").innerHTML = '<div class="skel" style="height:44px"></div><div class="skel" style="height:44px"></div>';
    const data = await cmdAndAwaitResults({ action: "series_detail", sourceId: it.sourceId, seriesId: it.seriesId, title: it.title }, null, "series");
    const epsBox = $("dtEps"); epsBox.innerHTML = "";
    if (data && data.plot && !$("dtPlot").textContent) $("dtPlot").textContent = data.plot;
    const eps = (data && data.items) || [];
    if (!eps.length) { epsBox.innerHTML = '<p class="hint">' + T[S.lang].empty + "</p>"; return; }
    for (const ep of eps) {
      const row = document.createElement("button");
      row.type = "button"; row.className = "ep-row";
      const left = document.createElement("div");
      const st = document.createElement("strong"); st.textContent = (ep.season ? ep.season + " · " : "") + (ep.episode ? "E" + ep.episode + " " : "") + ep.title;
      const sm = document.createElement("small"); sm.textContent = ep.duration || "";
      left.appendChild(st); left.appendChild(sm);
      const go = document.createElement("span"); go.style.color = "var(--accent)"; go.textContent = "▶";
      row.appendChild(left); row.appendChild(go);
      row.addEventListener("click", async () => {
        const ok = await sendCmd({ action: "play", section: "series", sourceId: ep.sourceId, streamId: ep.streamId, title: ep.title });
        if (ok) { $("detailModal").classList.add("hidden"); setAlert("dashAlert", T[S.lang].sentPlay + ep.title, "ok"); }
      });
      epsBox.appendChild(row);
    }
  }
}

/* QR Scanner */
function stopQr() {
  if (S.qrRaf) { cancelAnimationFrame(S.qrRaf); S.qrRaf = null; }
  if (S.qrStream) { S.qrStream.getTracks().forEach((t) => t.stop()); S.qrStream = null; }
  $("qrModal").classList.add("hidden");
}
async function startQr() {
  try {
    const det = new BarcodeDetector({ formats: ["qr_code"] });
    const stream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: "environment" } });
    S.qrStream = stream;
    const video = $("qrVideo"); video.srcObject = stream; await video.play();
    $("qrModal").classList.remove("hidden");
    const tick = async () => {
      if (!S.qrStream) return;
      try {
        const codes = await det.detect(video);
        for (const item of codes) {
          let code = "", tok = "";
          try {
            const u = new URL(item.rawValue || "");
            code = cleanCode(u.searchParams.get("code") || "");
            const hp = new URLSearchParams(u.hash.replace(/^#/, ""));
            tok = hp.get("t") || "";
          } catch { code = cleanCode(item.rawValue || ""); }
          if (code.length === 6) {
            stopQr();
            $("code").value = fmtCode(code); S.pairCode = code; S.qrPaired = true;
            if (tok) { S.sessionToken = tok; setScreen("dash"); return; }
            renderSlots(); setStep(2); return;
          }
        }
      } catch {}
      S.qrRaf = requestAnimationFrame(tick);
    };
    S.qrRaf = requestAnimationFrame(tick);
  } catch { stopQr(); }
}

/* Event wiring */
$("btnLang").addEventListener("click", () => { renderLangPicker(); $("langModal").classList.remove("hidden"); });
$("btnCloseLang").addEventListener("click", () => $("langModal").classList.add("hidden"));
$("langModal").addEventListener("click", (e) => { if (e.target === $("langModal")) $("langModal").classList.add("hidden"); });
$("btnUseSaved").addEventListener("click", () => { applySavedConnection(readJson(CONN_KEY)); if (cleanCode($("code").value).length === 6) setStep(3); else { setStep(1); $("code").focus(); } });
$("btnEditSaved").addEventListener("click", () => { applySavedConnection(readJson(CONN_KEY)); if (cleanCode($("code").value).length === 6) setStep(3); else setStep(2); });
$("btnForget").addEventListener("click", forgetConnection);
$("btnEditPairCode").addEventListener("click", () => { S.qrPaired = false; $("waitingView").classList.add("hidden"); setStep(1); $("code").focus(); });
[1, 2, 3].forEach((k) => $("st" + k).addEventListener("click", () => { if (k === 1 || cleanCode($("code").value).length === 6) setStep(k); }));
$("typeXtream").addEventListener("click", () => setMode("xtream"));
$("typeM3u").addEventListener("click", () => setMode("m3u"));
$("btnCheck").addEventListener("click", runCheck);
$("btnBack").addEventListener("click", () => setStep(Math.max(1, S.step - 1)));
$("btnNext").addEventListener("click", () => {
  if (S.step === 1) {
    if (cleanCode($("code").value).length !== 6) { $("codeWrap").classList.add("invalid"); $("errCode").textContent = T[S.lang].errCode; $("code").focus(); return; }
    setStep(2);
  } else if (S.step === 2) setStep(3);
  else submitPair();
});
$("code").addEventListener("focus", () => $("codeWrap").classList.add("focused"));
$("code").addEventListener("blur", () => $("codeWrap").classList.remove("focused"));
$("code").addEventListener("input", () => {
  const c = cleanCode($("code").value);
  $("code").value = fmtCode(c); $("codeWrap").classList.remove("invalid"); $("errCode").textContent = "";
  renderSlots();
  if (c.length === 6 && S.step === 1) setStep(2);
});
$("code").addEventListener("keydown", (e) => { if (e.key === "Enter") { e.preventDefault(); $("btnNext").click(); } });
$("host").addEventListener("input", () => {
  const v = $("host").value.trim();
  if (applySmart(v, false)) return;
  const st = splitProto(v, $("hostProto")); if (st !== v) $("host").value = st;
  $("rowHost").classList.remove("invalid"); $("errHost").textContent = ""; resetTest();
});
$("url").addEventListener("input", () => {
  const v = $("url").value.trim();
  const full = v.toLowerCase().startsWith("http") ? v : $("urlProto").value + v;
  if (applySmart(full, true)) return;
  const st = splitProto(v, $("urlProto")); if (st !== v) $("url").value = st;
  $("rowUrl").classList.remove("invalid"); $("errUrl").textContent = ""; $("smartToast").classList.add("hidden"); resetTest();
});
$("btnSmartUndo").addEventListener("click", () => { if (S.lastM3u) { $("url").value = splitProto(S.lastM3u, $("urlProto")); S.lastM3u = ""; } $("smartToast").classList.add("hidden"); setMode("m3u"); });
["user", "pass", "epg"].forEach((id) => $(id).addEventListener("input", () => { const m = { user: ["rowUser", "errUser"], pass: ["rowPass", "errPass"], epg: ["rowEpg", "errEpg"] }; $(m[id][0]).classList.remove("invalid"); $(m[id][1]).textContent = ""; }));
$("chkRemember").addEventListener("change", () => { if (!$("chkRemember").checked) try { localStorage.removeItem(CONN_KEY); } catch {} });
$("btnTogglePass").addEventListener("click", () => { const sh = $("pass").type === "password"; $("pass").type = sh ? "text" : "password"; $("btnTogglePass").textContent = sh ? T[S.lang].hide : T[S.lang].show; });
$("pairForm").addEventListener("submit", (e) => { e.preventDefault(); submitPair(); });
$("btnWaitOpenDash").addEventListener("click", () => { if (S.countdown) clearInterval(S.countdown); setScreen("dash"); });
$("btnWaitRetry").addEventListener("click", () => {
  if (S.countdown) clearInterval(S.countdown);
  $("waitingView").classList.add("hidden");
  if (S.expired) { S.expired = false; S.qrPaired = false; $("code").value = ""; renderSlots(); setStep(1); $("code").focus(); }
  else setStep(3);
});
$("btnWaitCopy").addEventListener("click", async () => {
  const link = location.origin + "/?code=" + (S.pairCode || cleanCode($("code").value));
  try { await navigator.clipboard.writeText(link); setAlert("waitAlert", T[S.lang].copied, "ok"); } catch { setAlert("waitAlert", link, "info"); }
});
$("btnDashSettings").addEventListener("click", () => { $("waitingView").classList.add("hidden"); setScreen("pair"); setStep(cleanCode($("code").value).length === 6 ? 2 : 1); });
$("btnReconnect").addEventListener("click", () => startSessionPoll(false));
document.querySelectorAll("#appNav button").forEach((b) => b.addEventListener("click", () => setDashTab(b.dataset.tab)));
document.querySelectorAll("[data-q]").forEach((b) => b.addEventListener("click", () => loadQuickList(b.dataset.q)));
document.querySelectorAll("[data-sec]").forEach((b) => b.addEventListener("click", () => loadBrowseCategories(b.dataset.sec)));
document.querySelectorAll("[data-sort]").forEach((b) => b.addEventListener("click", () => { S.browseSort = b.dataset.sort; renderSortedBrowse(); }));
$("btnPlayRandom").addEventListener("click", async () => {
  if (!S.browseItems.length) return;
  const pick = S.browseItems[Math.floor(Math.random() * S.browseItems.length)];
  if (!pick) return;
  const ok = await sendCmd({ action: "play", section: pick.section === "musica" ? "canais" : pick.section, sourceId: pick.sourceId, streamId: pick.streamId, seriesId: pick.seriesId, title: pick.title });
  if (ok) setAlert("dashAlert", T[S.lang].sentPlay + pick.title, "ok");
});
$("btnCatBack").addEventListener("click", () => loadBrowseCategories(S.browseSec));
$("searchForm").addEventListener("submit", async (e) => {
  e.preventDefault();
  const q = $("searchQuery").value.trim();
  if (q.length < 2) return;
  const res = await cmdAndAwaitResults({ action: "search", query: q }, $("searchGrid"), "items");
  if (res) renderPosterGrid($("searchGrid"), res.items || [], false);
});
document.querySelectorAll("[data-k]").forEach((b) => b.addEventListener("click", () => sendCmd({ action: "key", key: b.dataset.k })));
$("btnNewPlaylist").addEventListener("click", () => { $("waitingView").classList.add("hidden"); setScreen("pair"); setStep(2); });
$("btnDisconnect").addEventListener("click", async () => {
  if (S.pairCode && S.sessionToken) {
    try { await fetch("/api/session/" + S.pairCode, { method: "DELETE", headers: authHeaders() }); } catch {}
  }
  stopSessionPoll(); S.sessionToken = ""; S.pairCode = ""; S.qrPaired = false;
  $("code").value = ""; renderSlots(); $("waitingView").classList.add("hidden"); setScreen("pair"); setStep(1);
});
$("dtPlayBtn").addEventListener("click", async () => {
  if (!S.detailItem) return;
  const it = S.detailItem;
  const ok = await sendCmd({ action: "play", section: it.section, sourceId: it.sourceId, streamId: it.streamId, seriesId: it.seriesId, title: it.title });
  if (ok) { $("detailModal").classList.add("hidden"); setAlert("dashAlert", T[S.lang].sentPlay + it.title, "ok"); }
});
$("dtCloseBtn").addEventListener("click", () => $("detailModal").classList.add("hidden"));
$("btnCloseQr").addEventListener("click", stopQr);
document.addEventListener("keydown", (e) => {
  if (e.key === "Escape") { $("detailModal").classList.add("hidden"); $("langModal").classList.add("hidden"); stopQr(); }
});

if (navigator.clipboard && typeof navigator.clipboard.readText === "function") {
  ["btnPasteCode", "btnPasteHost", "btnPasteUrl"].forEach((id) => $(id).classList.remove("hidden"));
  $("btnPasteCode").addEventListener("click", async () => { try { $("code").value = (await navigator.clipboard.readText()).trim(); $("code").dispatchEvent(new Event("input")); } catch {} });
  $("btnPasteHost").addEventListener("click", async () => { try { $("host").value = (await navigator.clipboard.readText()).trim(); $("host").dispatchEvent(new Event("input")); } catch {} });
  $("btnPasteUrl").addEventListener("click", async () => { try { $("url").value = (await navigator.clipboard.readText()).trim(); $("url").dispatchEvent(new Event("input")); } catch {} });
}
if (navigator.mediaDevices && navigator.mediaDevices.getUserMedia && "BarcodeDetector" in window) {
  $("btnScanQr").classList.remove("hidden");
  $("btnScanQr").addEventListener("click", startQr);
}

/* Boot: non-sensitive prefs + opt-in saved connection (NEVER auto-send!) + URL/fragment token */
const prefs = readJson(PREF_KEY);
if (prefs) {
  if (prefs.lang && T[prefs.lang]) S.lang = prefs.lang;
  if (typeof prefs.lastProfileId === "string") S.lastProfileId = prefs.lastProfileId;
}
const savedConn = readJson(CONN_KEY);
if (savedConn) applySavedConnection(savedConn);

const qs = new URLSearchParams(location.search);
const qsCode = cleanCode(qs.get("code") || "");
const fragTok = new URLSearchParams(location.hash.replace(/^#/, "")).get("t") || "";
if (qsCode.length === 6) {
  $("code").value = fmtCode(qsCode);
  S.pairCode = qsCode;
  S.qrPaired = true;
}
if (fragTok && qsCode.length === 6) {
  S.sessionToken = fragTok;
  // Clear token from address bar immediately so screenshots/history never leak it.
  history.replaceState(null, "", location.pathname + location.search);
}

setMode(S.mode);
syncLang();
renderSlots();
if (S.sessionToken && S.pairCode && qs.get("tab") === "remote") {
  setScreen("dash");
} else {
  setScreen("pair");
  setStep(S.qrPaired ? 2 : 1);
}
</script>
</body>
</html>
`;

const LOGO_JPG_B64 = "/9j/4AAQSkZJRgABAQAASABIAAD/4QBMRXhpZgAATU0AKgAAAAgAAYdpAAQAAAABAAAAGgAAAAAAA6ABAAMAAAABAAEAAKACAAQAAAABAAAARKADAAQAAAABAAAARAAAAAD/7QA4UGhvdG9zaG9wIDMuMAA4QklNBAQAAAAAAAA4QklNBCUAAAAAABDUHYzZjwCyBOmACZjs+EJ+/8AAEQgARABEAwEiAAIRAQMRAf/EAB8AAAEFAQEBAQEBAAAAAAAAAAABAgMEBQYHCAkKC//EALUQAAIBAwMCBAMFBQQEAAABfQECAwAEEQUSITFBBhNRYQcicRQygZGhCCNCscEVUtHwJDNicoIJChYXGBkaJSYnKCkqNDU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6g4SFhoeIiYqSk5SVlpeYmZqio6Slpqeoqaqys7S1tre4ubrCw8TFxsfIycrS09TV1tfY2drh4uPk5ebn6Onq8fLz9PX29/j5+v/EAB8BAAMBAQEBAQEBAQEAAAAAAAABAgMEBQYHCAkKC//EALURAAIBAgQEAwQHBQQEAAECdwABAgMRBAUhMQYSQVEHYXETIjKBCBRCkaGxwQkjM1LwFWJy0QoWJDThJfEXGBkaJicoKSo1Njc4OTpDREVGR0hJSlNUVVZXWFlaY2RlZmdoaWpzdHV2d3h5eoKDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uLj5OXm5+jp6vLz9PX29/j5+v/bAEMAAQEBAQEBAgEBAgMCAgIDBAMDAwMEBQQEBAQEBQYFBQUFBQUGBgYGBgYGBgcHBwcHBwgICAgICQkJCQkJCQkJCf/bAEMBAQEBAgICBAICBAkGBQYJCQkJCQkJCQkJCQkJCQkJCQkJCQkJCQkJCQkJCQkJCQkJCQkJCQkJCQkJCQkJCQkJCf/dAAQABf/aAAwDAQACEQMRAD8A+M/28/26dd8aazd+HNAvmisIS0btGx/eHoQDn/V9uPv/AHm7Kv4F/ED4mXN5PIzSk5PrXSfF7xtc3l5MzP1J718Xa/rEs8rZav8ARfxE4sw+UYaOU5XFQpU1ZJfm+7e7b1bP4T8MfD+pXnLMsxl7StU1lJ7t/olsktEtFobureLppmb5uteh/Dj4DfGz4weH7vxp4R0kx+HbF/Lutb1CaOw0yF/+ebXly0cTSf8ATJGaQ9lNe4f8E+f2XfBf7QnjzXviT8dbiWy+F/w3sTrPiSWJiklyqhmhsYnGCHuCjbiOQinbhiprjf2pf2ufGH7R/icXjW8eh+E9CX7LoPh+wXytO0eyziKKKJMIHYcySEb5HySTwB+Cxx9WdFY/GzahK/KlvK278knpezu9LH7BTzDnzOWTZXTTlTSdST+GHMrxjZfFNr3mrpRi023dJ+M+Ifh2+hTm1j8S6NqEqnBFrNOUz7SSwRxn67se9ee6guqaJd/Y9UjaFyN65IKsp6MrDKsp7FSRXN3usyPyTmtzQbq+1nTf7A1BJGs7iRo7SdlOyK8xlVV+g8zhXTPQhsZUVx0OJaNefsaN4Tfwu9030Tv32vey6q2q/b8myRKKU9zUsNflhYENX0L8L/ixrfhLWINV0e7e2niZWV0Yggg5H618XQX7KcSAg9Dmuu0fV3icFT0r77w/8WcXgK8ZRmz6TBuVGSlDRo/so/Zt/wCCwr2HwosdN+JUT32p2xMRuBIFMiKF2lt2SW9T375OSfef+Hx/gP8A6B8v/f8AT/Cv42dD8c3Nvp6xq/Ga1/8AhP7r+/8ArX7pLJfDnEv6zXy6PPPV2lOKu9XaKaSV9kkktlofWLN8M9ZUE38/8z//0P46PiFqzT3D4Pc189alNlzXpfiy7824bmuMtvCHiPXYUutPtm8q4mFtDK/ypLOxCrHGT/rHJIG1MkZ5xX9PeIeMqYnFy5dT8V4Vw1PD4ePM7LzP1jjvx8FP+CP39j6efI1H4k6yt7eMOGeAXHlwqf8AZ8u1yB/tn1rqPhT/AMFj/wBoj4Q6B4H/AGVf2MPB2j/8K5s9OsrHW/CN3oNpqsvjTUZ4lOrS6q5hlupjczNJHbrC6GGARhMMDXkP/BQ3UoPA/hDwL+y3opNxd6HZ2gnhiBZg0UIgiXaMktLIzsB1PHqK/oH/AOCWn/Bqh8bdX8G6Z+0t+1v8QvEHwi8R3UIutF0Xwq6W+t2Kyr8kt9eOGEEjKebaNCwBxI6tlAvpC4all+NoZNhmnPD0KcHfb2vK5Svb+9Kz0umn1Pnfo506mKy/EZzVTSxdepVT68jkow3/ALkVbyt0Py1+GX/BvD+1f8dNW1f4keKUsfgt4V1G7ubnSNH1qR9R1a3s5ZGe3glhg2hTFGVQmWRJDjJQVo/t6+Av+CkX7GP7Mz/BLxvqPhzX/gBBptrodppWlLHDaWd/GUkh1X7POiXQ1WS6Rp5LlHlZ97xswhIQf02/ED/gnJ/wWZ+AkhsvgR8dPD/xZ0IHbHa/ELTZLa/iTtm+0/e0xHUlyM+lfnz+03/wQY/aT/a18BXHi39pz4xy3vxIg3S6Za2dt5XhewyP+PaO2I8/DnAe6z5nQlGxg/w9wDwz4s4niN18zr4dYNa8sFe66KF+Wal5yk0uz2P7vxtTguGTcuEp1XiujbSSfd7prySTfdbn8OXiVLbT/FV9HOjGNpTIoUhfkl/eLyQf4WHau38Ha98JoLmOPxhpGqSwEgPJZ3sSyKO5CPblW+hYfWvR/wBor4AfEj4TeKNU8B/EfTH0rxh4I26dr+nsQW8uIBba+hYcSwSRGNS65GNj9H44v9nf4EeLv2g/iBbeC/DaGK2DK99eEZS2gzyxPQueiL1ZvbJH9mZbgMzWcwwmWUVUnWleEXCMubme3vJ2tqpfytO70PzrBYLEVcZCjh4c0pv3Va979P0fazP1b8Of8E1dI+IfhnTPHXwv8aldE1e1iu7cX9oWnCyruAYxsq8AgdAQcj3rY/4dR+Kf+h2s/wDwDk/+OV6743/b9+Df7Mmo23wN8HaRLrlt4dtIbN5baRRHE8S7DDuP3mRQpcjjcSOoNcb/AMPdvA//AEJ15/3+T/Cv9E3lPhjQ/cY6pTVWOk0qk7KS0kl72yd7eR/bdPhTwxpRVLGzgqq0mlOpZSXxW97a97H/0f5g9K/Z10D4VfAa3/a6/aRtWl0vWpntvCPhwu0UuuXEYy9zcOuHi06Dq5TDzHCIVDBjx/7PevTzeJdQ/bI+MiR3eneC3WDQtNVFhtp9WZS1rbQQoAkVtaD9/IEHGF6sxJ/XX/g4w+FPivQNe+Gni3w9YND4H0fSptDt0gUi3srhJAyREDhPMhCKmevlkDpX4i/HPVF8MfDzwN8KdLbba6bo8WozBej3mpfv5ZD6kKUUegXFf2vVwaw+OxGLqr3MNGMkv56kmuS/dL3pJbWha3vO/wDDPh7xLPifIMNjeb38bKaaT/hUYtqUI9pSSjGctJNzck0owS/bP/g2y+Dvhz9tL/gsKPip8eimtzeCtJvvGSRXIDJNqcM1vbWbFDxtt3uBLGvRWjT0r+9z/gpv8d/FHwS+ANtr/hHVJdKub7U47Z7iBykuzypZCA45XJQZxyRxX+Xf/wAEdP2/Lb/gnT+374V+P/iQufDF1HPoXiLywWZdM1DaskyqOWNvKkU+0csIyo5Nf3Lf8F3v2i9E1z9iLwb4x8E6jFqGnat4gtpra7tnEkM8E1jcPHJG65DK64KkHkV8n4G8Ky4m4/wFDELnVSqubm1vu9b73Z+++JWBq0uDMVhcvbhJQtHl91pXS0ttppp0MH4Ff8Fydb8M61H4I/aF04+JNK3CMapZhU1CEdMyRnbHcAd+Uf3Y1+vlh8XPhF8dPBA8e/CXWLfV9PfhjFlZInIzsmiYB439mA9RkV/EL+xp+y3+0P8Ataa1/anw/wBLdNFik23Os3uYbCLHUeaQTK4/uRBm9QBzX9E/h34DT/sxfCfUfA3wz8UyxavraxjU9XSJfO/dBgqWkblo4QN7fvH8xzngLgY/t76R3gVwNlGYRoZJVVLG3XNThrDfVzir+zdtkrX/AJNeZfvPhtkODocI0XjsRKeLSjZP3uZaX5m9dFs73e1nuvwW/wCC+nwo8Ba5+1D4B+M2ja9puh32l6bdWXiaaZkYm0jdWtY5Y+kjSpLPHsbkpwQRgH+e34j/ALTumfDTwivwo/Zg05vD+i36PK+rci5ulZmRjEzfMvKld7HeAMALXoH/AAVi8R+EL79q29+HPgm/n1WLwun2fUb24uHuHuNTkYyXJZ2JBMWVjOAMOHGK+YvGHhFf+GV/DfjSdNstv4hvbCJu7Qy28cxHuFkQn6sa/nTMeMvqmHzHLOF17N0otzr71J+9ThOMHtRg1uoNym4q82rJfT5PjcVCnWWDfK4xbbW9rpOz6X6tauyPBrWTMW5jkk5JPOTVjetQ2ce6AFhVryl9P1/+tX880k+VHy6P/9L85/hp/wAFtfhl8R/hr/wqT9uTw293M8AtbvUoLZL2yv1AxvurNvmSQ9WMYdS3zAL0Hy78aNF/4JOfGbPiPwv4mm0p7WCOBYbJruIJFGNsa+TcQSYCgYGK/KD4peBLzQNVns7mMqyMQcjH0P418+ut/pN19qsWMcg7juO4I5BHtX+gnEHGOY5BiJZbmuEp16N7Pni27K9tVJXtv591e5/DHDf0f8jVR5jw/iq2ElLXlpztC7392UZWv5aLorKx9b+OfDf7DXheSQ+HtR17XnXO1ExGh9Ms8UX6V+q//BLH/gqZ8O/Cl/p/7CX7THh221j4P63dJHpCa0329dKv3kzEG84EC2kkOMD/AFLtuUhWcV/PTda29z/x92q7u5Qlf05rDe9QOJIo3jYHIIPII6EH1r81zbxWaqRlldChh0mn+6pcs9HdfvJc1SO32Zo/o7hbhapg4pV69Ss+9Sd1/wCApRj98T/U61b49+H/AA34eg8N+GIoNOsLKMQ29raosUMKLwESNAqqB6ACv58/+CoH/BXXTfgl4ev/AIU/B6+j1D4g38bRF4yHj0lHGDNLjI+0YP7qLqDh3AAAb8Bvjd/wVw/ag+KWhjwn4QlTwjpxhWGSWzdpb+UKu0lrl8bC3U+UiH/ar839P13Tortr3VbKbUJXYu5ebbvYnJLNtZiSeSc5PrX0uceJmVU4PC5NK0pfFVmpaX3cUk5N+bWnRN6r9ewONcYWW/5HqPws+Fnjn4z+No9H0OKW/v76UyTTSEtgu2Xllc5PJJJJ5J9Sa+i/2zPFHgrQ9P8AC37M/wAOblL6y8GJLLqN1GQVm1K4wJACOD5YBBx0LFf4a+f3/aF+JyeHpPCPgtofDOmTDbLHpiGKWUEYIkuCWmbI6/MB7V53oXh+4uZAqrnJrwpZzl9HKp5HkMJVKle3tasly3jFqShTjdvlcknKUrN2S5Ut/ssPnVDDZfUweFjedWynJ9Ipp8sV5tJtu21rbl3T9Pna2BUZFXf7OuP7pr638Afs8eLPEvhyPVLO2PlsxAJzzjHSu1/4ZZ8bf8+386+4wfgrmMqUZez3S/I4YZJiJJNQZ//T/Fn9vP4WeDrHVm1izgMU0xkZ9pABI74x3zz789c5/FXxFp1rHOyqvc1+9/7fvVP+239K/B7xN/x8t9TX+hWXyeJ4Fy6tiPelyyV3q7RlJRV3rZJJJdEkkfzy0qedYiFPRXWi21Sb+96vzPMbmxtwx4PFZjWkHHFb91981kt2+tfgOMw9Pnfur7j9AoTdtymLK3B6da0oNNtSw4qDuPxrVt/vCuzA4Wk2rxX3HvZfUl3N3StIspGG5a+yPgL8OvDGva9FDqUbMgG7AOM47Hjp9K+StH+8K+7v2bP+Rij/ANw/0r+mPB7LsPLGR5oJ/JH6TwvBSxMFJX1P3j+FXgDwtpvgq1tbO2VEHQAD0HtXo3/CH6B/zxH6f4VmfDj/AJFK2+n9BXdV/CGa5piquKqVKlSTk5Ntttttt3bd9wr1pubbk9z/2Q==";
