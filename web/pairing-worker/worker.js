/**
 * LibreTV Phone Pairing Worker (Cloudflare Workers — free tier: 100k req/day).
 *
 * Zero accounts, zero tracking, zero permanent storage:
 *   - Phone POSTs playlist credentials to /api/pair/<CODE> (stored in KV with 300s TTL).
 *   - TV GETs /api/pair/<CODE> — payload is returned ONCE and deleted immediately.
 *   - GET / serves a clean PT-BR / ES / EN mobile-friendly pairing web page.
 *
 * Deploy:
 *   cd web/pairing-worker
 *   npx wrangler kv namespace create PAIR_KV
 *   # paste namespace id into wrangler.toml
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

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const cors = {
      "Access-Control-Allow-Origin": "*",
      "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
      "Access-Control-Allow-Headers": "Content-Type, Authorization",
    };

    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: cors });
    }

    if (url.pathname === "/" || url.pathname === "/pair") {
      return new Response(HTML_PAGE, {
        headers: { "Content-Type": "text/html; charset=utf-8", "Cache-Control": "public, max-age=300" },
      });
    }

    // Anonymous aggregate analytics counter (no IP, no user ID, no URLs, no titles)
    if (url.pathname === "/api/event" && request.method === "POST") {
      let body;
      try {
        body = await request.json();
      } catch {
        return json({ error: "Invalid JSON" }, 400, cors);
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
        let body;
        try {
          body = await request.json();
        } catch {
          return json({ error: "Invalid JSON" }, 400, cors);
        }
        const mode = body.mode === "xtream" ? "xtream" : "m3u";
        const payload = {
          mode,
          name: String(body.name || "").trim().slice(0, 60),
          host: String(body.host || "").trim().slice(0, 240),
          user: String(body.user || "").trim().slice(0, 120),
          pass: String(body.pass || "").trim().slice(0, 120),
          url: String(body.url || "").trim().slice(0, 500),
          epgUrl: String(body.epgUrl || "").trim().slice(0, 500),
          tmdbToken: String(body.tmdbToken || "").trim().slice(0, 500),
        };
        if (mode === "xtream" && (!payload.host || !payload.user || !payload.pass)) {
          return json({ error: "Host, username, and password are required" }, 400, cors);
        }
        if (mode === "m3u" && !payload.url) {
          return json({ error: "M3U URL is required" }, 400, cors);
        }
        await env.PAIR_KV.put(key, JSON.stringify(payload), { expirationTtl: 300 });
        return json({ ok: true, ttlSeconds: 300 }, 200, cors);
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
          headers: { ...cors, "Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store" },
        });
      }
    }

    return new Response("Not found", { status: 404 });
  },
};

function json(data, status = 200, extra = {}) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { ...extra, "Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store" },
  });
}

const HTML_PAGE = `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width,initial-scale=1" />
<title>LibreTV — Pair with TV</title>
<style>
  :root { color-scheme: dark; }
  body { margin: 0; font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif; background: #000; color: #f2f2f7; display: flex; justify-content: center; padding: 24px 16px; }
  .card { width: 100%; max-width: 460px; background: #1c1c1e; border: 1px solid #2c2c2e; border-radius: 16px; padding: 24px; box-sizing: border-box; }
  h1 { margin: 0 0 6px; font-size: 24px; letter-spacing: -0.02em; }
  .sub { color: #8e8e93; font-size: 14px; margin: 0 0 18px; }
  .langs { display: flex; gap: 8px; margin-bottom: 18px; }
  .langs button, .tabs button { flex: 1; padding: 9px; border-radius: 10px; border: 1px solid #3a3a3c; background: #2c2c2e; color: #f2f2f7; font-weight: 600; cursor: pointer; }
  .langs button.on, .tabs button.on { background: #f2f2f7; color: #000; border-color: #f2f2f7; }
  .tabs { display: flex; gap: 8px; margin: 14px 0; }
  label { display: block; font-size: 13px; color: #aeaeb2; margin: 12px 0 5px; }
  input { width: 100%; box-sizing: border-box; padding: 12px; border-radius: 10px; border: 1px solid #3a3a3c; background: #0a0a0c; color: #fff; font-size: 15px; }
  input.code { text-transform: uppercase; letter-spacing: 0.22em; font-size: 22px; text-align: center; font-weight: 700; color: #f5b342; }
  button.send { margin-top: 18px; width: 100%; padding: 14px; border-radius: 12px; border: 0; background: #f5b342; color: #000; font-size: 16px; font-weight: 700; cursor: pointer; }
  .msg { margin-top: 14px; font-size: 14px; text-align: center; min-height: 20px; }
  .ok { color: #30d158; }
  .err { color: #f0605d; }
  .note { margin-top: 18px; font-size: 12px; color: #8e8e93; line-height: 1.45; border-top: 1px solid #2c2c2e; padding-top: 12px; }
</style>
</head>
<body>
<div class="card">
  <h1>LibreTV</h1>
  <p class="sub" id="tSub"></p>
  <div class="langs">
    <button onclick="setLang('pt')" id="l-pt">PT-BR</button>
    <button onclick="setLang('es')" id="l-es">ES</button>
    <button onclick="setLang('en')" id="l-en">EN</button>
  </div>
  <label id="tCode"></label>
  <input id="code" class="code" maxlength="7" placeholder="ABC123" autocomplete="off" />
  <div class="tabs">
    <button id="m-xtream" class="on" onclick="setMode('xtream')">Xtream Codes</button>
    <button id="m-m3u" onclick="setMode('m3u')">M3U / M3U8</button>
  </div>
  <label id="tName"></label>
  <input id="name" placeholder="My Playlist" />
  <div id="f-xtream">
    <label id="tHost"></label>
    <input id="host" placeholder="http://provider.example:8080" />
    <label id="tUser"></label>
    <input id="user" autocomplete="off" />
    <label id="tPass"></label>
    <input id="pass" type="password" autocomplete="off" />
  </div>
  <div id="f-m3u" style="display:none">
    <label id="tUrl"></label>
    <input id="url" placeholder="https://example.com/playlist.m3u8" />
    <label id="tEpg"></label>
    <input id="epg" placeholder="https://example.com/epg/index.json" />
  </div>
  <button class="send" id="tSend" onclick="send()"></button>
  <div class="msg" id="msg"></div>
  <div class="note" id="tNote"></div>
</div>
<script>
const T = {
  pt: {
    sub: "Envie sua lista M3U ou conta Xtream direto para a TV.",
    code: "Código de 6 dígitos mostrado na TV",
    name: "Nome da lista (opcional)",
    host: "Endereço do servidor Xtream",
    user: "Usuário",
    pass: "Senha",
    url: "Link da lista M3U / M3U8",
    epg: "Link de EPG fatiado JSON (opcional)",
    send: "Enviar para a TV",
    ok: "Enviado! Sua TV vai carregar em segundos.",
    note: "Privacidade: os dados expiram em 5 minutos e são apagados na hora assim que a TV lê. O LibreTV é gratuito, código aberto e não fornece conteúdo."
  },
  es: {
    sub: "Envía tu lista M3U o cuenta Xtream directo al televisor.",
    code: "Código de 6 caracteres mostrado en la TV",
    name: "Nombre de la lista (opcional)",
    host: "Dirección del servidor Xtream",
    user: "Usuario",
    pass: "Contraseña",
    url: "Enlace de la lista M3U / M3U8",
    epg: "Enlace de EPG JSON (opcional)",
    send: "Enviar a la TV",
    ok: "¡Enviado! Tu TV cargará en unos segundos.",
    note: "Privacidad: los datos expiran en 5 minutos y se borran al instante cuando la TV los lee. LibreTV es gratis, de código abierto y no proporciona contenido."
  },
  en: {
    sub: "Send your M3U playlist or Xtream account straight to your TV.",
    code: "6-character code shown on your TV",
    name: "Playlist name (optional)",
    host: "Xtream server URL",
    user: "Username",
    pass: "Password",
    url: "M3U / M3U8 playlist URL",
    epg: "Sliced JSON EPG URL (optional)",
    send: "Send to TV",
    ok: "Sent! Your TV will load it within seconds.",
    note: "Privacy: your details expire in 5 minutes and are deleted immediately once read by your TV. LibreTV is free, open source, and provides no content."
  }
};
let lang = (navigator.language || "en").toLowerCase().startsWith("pt") ? "pt" : (navigator.language || "en").toLowerCase().startsWith("es") ? "es" : "en";
let mode = "xtream";
function setLang(l) {
  lang = l;
  ["pt","es","en"].forEach(k => document.getElementById("l-"+k).classList.toggle("on", k === l));
  const d = T[l];
  tSub.textContent = d.sub; tCode.textContent = d.code; tName.textContent = d.name;
  tHost.textContent = d.host; tUser.textContent = d.user; tPass.textContent = d.pass;
  tUrl.textContent = d.url; tEpg.textContent = d.epg; tSend.textContent = d.send; tNote.textContent = d.note;
}
function setMode(m) {
  mode = m;
  document.getElementById("m-xtream").classList.toggle("on", m === "xtream");
  document.getElementById("m-m3u").classList.toggle("on", m === "m3u");
  document.getElementById("f-xtream").style.display = m === "xtream" ? "block" : "none";
  document.getElementById("f-m3u").style.display = m === "m3u" ? "block" : "none";
}
async function send() {
  const c = code.value.replace(/[^A-Za-z0-9]/g, "").toUpperCase();
  msg.className = "msg";
  if (c.length !== 6) { msg.className = "msg err"; msg.textContent = "6 chars required"; return; }
  const payload = mode === "xtream"
    ? { mode, name: name.value, host: host.value, user: user.value, pass: pass.value }
    : { mode, name: name.value, url: url.value, epgUrl: epg.value };
  try {
    const r = await fetch("/api/pair/" + c, { method: "POST", headers: {"Content-Type": "application/json"}, body: JSON.stringify(payload) });
    const j = await r.json();
    if (!r.ok) { msg.className = "msg err"; msg.textContent = j.error || "Error"; return; }
    msg.className = "msg ok"; msg.textContent = T[lang].ok;
  } catch (e) {
    msg.className = "msg err"; msg.textContent = String(e);
  }
}
const qsCode = new URLSearchParams(location.search).get("code");
if (qsCode) code.value = qsCode.toUpperCase();
setLang(lang);
</script>
</body>
</html>`;
