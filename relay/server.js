// RNG Zombie Survivors - co-op WebSocket relay
//
// School/network filters (e.g. iboss) block the host name *.supabase.co, so
// the browser WebSocket to Supabase Realtime never opens. This tiny relay runs
// on a host name the filter allows and forwards raw WebSocket frames to
// Supabase Realtime, so the game protocol is unchanged.
//
//   wss://<relay-host>/ws?b=<base64url(wss://<project>.supabase.co/realtime/v1/websocket?apikey=...&vsn=1.0.0)>
//
// The upstream URL is base64url-encoded in the `b` parameter so network
// filters cannot see the blocked host name in the request URL. The older
// `?upstream=<url-encoded url>` form is still accepted.
//
// It is a dumb byte pipe: no game state, no accounts, nothing stored. Only
// *.supabase.co Realtime URLs are accepted so the relay cannot be used as an
// open proxy.
//
// Run locally:   npm install && npm start        (listens on PORT, default 8787)
// Health check:  GET /health -> {"ok":true}
const http = require('http');
const { WebSocketServer, WebSocket } = require('ws');

const PORT = parseInt(process.env.PORT || '8787', 10);
const ALLOW_HOST_SUFFIX = '.supabase.co';
const ALLOW_PATH_PREFIX = '/realtime/v1/websocket';
const MAX_UPSTREAM = 64;
const DEBUG = !!process.env.RELAY_DEBUG;

function allowedUpstream(raw) {
  let u;
  try { u = new URL(raw); } catch (e) { return null; }
  if (u.protocol !== 'wss:' && u.protocol !== 'ws:') return null;
  if (!u.hostname.endsWith(ALLOW_HOST_SUFFIX)) return null;
  if (!u.pathname.startsWith(ALLOW_PATH_PREFIX)) return null;
  return u.toString();
}

function decodeB64Url(s) {
  try {
    s = String(s || '').replace(/-/g, '+').replace(/_/g, '/');
    while (s.length % 4) s += '=';
    return Buffer.from(s, 'base64').toString('utf8');
  } catch (e) { return ''; }
}

// Upstream comes from `?b=` (base64url) or the legacy `?upstream=` (urlencoded).
function upstreamFromQuery(url) {
  const b = url.searchParams.get('b');
  const raw = b ? decodeB64Url(b) : (url.searchParams.get('upstream') || '');
  return allowedUpstream(raw);
}

const server = http.createServer((req, res) => {
  if (req.url === '/health' || req.url === '/') {
    res.writeHead(200, { 'Content-Type': 'application/json', 'Access-Control-Allow-Origin': '*' });
    res.end(JSON.stringify({ ok: true, service: 'rng-coop-relay' }));
    return;
  }
  res.writeHead(404, { 'Content-Type': 'text/plain' });
  res.end('not found');
});

const wss = new WebSocketServer({ noServer: true, maxPayload: 256 * 1024 });

server.on('upgrade', (req, socket, head) => {
  let url;
  try { url = new URL(req.url, 'http://relay.local'); } catch (e) { socket.destroy(); return; }
  if (url.pathname !== '/ws') { socket.destroy(); return; }
  const upstream = upstreamFromQuery(url);
  if (!upstream) {
    socket.write('HTTP/1.1 400 Bad Request\r\nConnection: close\r\n\r\n');
    socket.destroy();
    return;
  }
  wss.handleUpgrade(req, socket, head, (client) => {
    if (wss.clients.size > MAX_UPSTREAM) {
      try { client.close(1013, 'relay busy'); } catch (e) {}
      return;
    }
    bridge(client, upstream);
  });
});

function bridge(client, upstreamUrl) {
  const upstream = new WebSocket(upstreamUrl, {
    handshakeTimeout: 10000,
    maxPayload: 256 * 1024,
  });
  let open = false;
  const pending = [];

  function flush() {
    if (!open) return;
    while (pending.length > 0 && upstream.readyState === WebSocket.OPEN) {
      const m = pending.shift();
      upstream.send(m.data, { binary: m.binary });
    }
  }

  client.on('message', (data, isBinary) => {
    if (DEBUG) console.log('c->u', isBinary ? 'bin' : 'txt', String(data).slice(0, 100));
    if (open && upstream.readyState === WebSocket.OPEN) {
      upstream.send(data, { binary: isBinary });
    } else if (pending.length < 64) {
      pending.push({ data: data, binary: isBinary });
    }
  });

  upstream.on('open', () => {
    open = true;
    flush();
  });
  upstream.on('message', (data, isBinary) => {
    if (DEBUG) console.log('u->c', isBinary ? 'bin' : 'txt', String(data).slice(0, 100));
    if (client.readyState === WebSocket.OPEN) client.send(data, { binary: isBinary });
  });

  const closeBoth = (code, reason) => {
    try { if (client.readyState === WebSocket.OPEN || client.readyState === WebSocket.CONNECTING) client.close(code || 1000, reason || ''); } catch (e) {}
    try { if (upstream.readyState === WebSocket.OPEN || upstream.readyState === WebSocket.CONNECTING) upstream.close(code || 1000, reason || ''); } catch (e) {}
  };
  upstream.on('close', (code, reason) => closeBoth(code >= 1000 ? code : 1011, reason ? reason.toString() : ''));
  upstream.on('error', (err) => {
    console.log('upstream error:', err && err.message ? err.message : String(err));
    closeBoth(1011, 'upstream error');
  });
  client.on('close', (code, reason) => {
    try { if (upstream.readyState === WebSocket.OPEN || upstream.readyState === WebSocket.CONNECTING) upstream.close(code >= 1000 ? code : 1000, reason ? reason.toString() : ''); } catch (e) {}
  });
  client.on('error', () => {});
}

server.listen(PORT, () => {
  console.log('rng-coop-relay listening on ' + PORT);
});
