// RNG Zombie Survivors - co-op WebSocket relay
//
// School/network filters (e.g. iboss) block the host name *.supabase.co, so the
// browser WebSocket to Supabase Realtime never opens. This tiny relay runs on a
// host name the filter allows and forwards raw WebSocket frames to
// Supabase Realtime, so the game protocol is unchanged.
//
//   wss://<relay-host>/ws?b=<base64url(wss://<project>.supabase.co/realtime/v1/websocket?apikey=...&vsn=1.0.0)>
//
// The upstream URL is base64url-encoded in the `b` parameter so network
// filters cannot see the blocked host name in the request URL. The older
// `?upstream=<url-encoded url>` form is still accepted.
//
// Some filters block WebSockets entirely (even to allowed hosts). For those
// networks the relay also offers the same byte pipe over plain HTTPS:
//
//   POST /poll/send?c=<client>&b=<token>   body: ["<raw frame>", ...]
//   GET  /poll/recv?c=<client>&b=<token>&wait=<ms>  -> {"msgs":[...]} (long poll)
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
// Simulates a WebSocket-blocking filter for tests (WS upgrades are refused,
// the HTTPS long-poll endpoints still work).
const BLOCK_WS = process.env.BLOCK_WS === '1';

const MAX_POLL_CLIENTS = 128;
const POLL_IDLE_MS = 90 * 1000;
const POLL_MAX_WAIT_MS = 20000;
const POLL_MAX_BODY = 200 * 1024;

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

// --- HTTP helpers -----------------------------------------------------------
function setCors(res) {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'content-type');
  res.setHeader('Access-Control-Max-Age', '86400');
}

function sendJson(res, code, obj) {
  if (res.writableEnded) return;
  setCors(res);
  res.writeHead(code, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' });
  res.end(JSON.stringify(obj));
}

// --- Local room shortcut -----------------------------------------------------
// When both players of a room are connected to THIS relay instance, broadcast
// frames are delivered straight to the other local client instead of travelling
// relay -> Supabase Realtime -> relay. That removes the upstream hop from every
// frame (including ping/pong). Frames are only forwarded upstream when no other
// local client took them (e.g. the partner is on a different relay instance).
const localRooms = new Map(); // topic -> Map(clientId -> {alive, deliver})
const stats = { localDelivered: 0 };

function localJoin(topic, clientId, entry) {
  let room = localRooms.get(topic);
  if (!room) {
    room = new Map();
    localRooms.set(topic, room);
  }
  room.set(clientId, entry);
}

function localLeaveTopic(topic, clientId) {
  const room = localRooms.get(topic);
  if (!room) return;
  room.delete(clientId);
  if (room.size === 0) localRooms.delete(topic);
}

function localLeaveAll(clientId, topics) {
  for (const t of topics) localLeaveTopic(t, clientId);
  topics.clear();
}

// Inspects one outgoing client frame. Tracks phx_join / phx_leave so the
// relay knows which rooms this client is subscribed to, and routes broadcast
// frames directly to the other local subscribers when there are any.
// Returns true when the frame was delivered locally (do not send upstream).
function routeOutbound(clientId, entry, topics, text) {
  if (typeof text !== 'string' || text.length > 64 * 1024 || text.charCodeAt(0) !== 123) return false;
  let d;
  try { d = JSON.parse(text); } catch (e) { return false; }
  if (!d || typeof d !== 'object' || typeof d.topic !== 'string') return false;
  const topic = d.topic;
  if (d.event === 'phx_join') {
    if (!topics.has(topic)) {
      topics.add(topic);
      localJoin(topic, clientId, entry);
    }
    return false;
  }
  if (d.event === 'phx_leave') {
    localLeaveTopic(topic, clientId);
    topics.delete(topic);
    return false;
  }
  if (d.event !== 'broadcast') return false;
  const payload = d.payload;
  if (!payload || typeof payload !== 'object' || payload.type !== 'broadcast') return false;
  const room = localRooms.get(topic);
  if (!room || room.size <= 1) return false;
  let delivered = 0;
  for (const [cid, target] of room) {
    if (cid === clientId) continue;
    if (!target.alive()) continue;
    try { target.deliver(text); delivered++; } catch (e) { /* drop for that client */ }
  }
  if (delivered > 0) stats.localDelivered += delivered;
  return delivered > 0;
}

// --- HTTP long-poll transport (for networks that block WebSockets) ----------
const pollClients = new Map(); // cid -> {upstream, queue, pending, waiter, closed, lastSeen}

function createPollClient(cid, upstreamUrl) {
  const c = {
    cid,
    clientId: 'p_' + cid,
    topics: new Set(),
    upstream: null,
    queue: [],
    pending: [],
    waiter: null,
    closed: false,
    lastSeen: Date.now(),
  };
  c.entry = {
    alive: () => !c.closed && !!c.upstream && c.upstream.readyState === WebSocket.OPEN,
    deliver: (text) => {
      c.queue.push(text);
      flushPollWaiter(c);
    },
  };
  pollClients.set(cid, c);
  let ws;
  try {
    ws = new WebSocket(upstreamUrl, { handshakeTimeout: 10000, maxPayload: 256 * 1024 });
  } catch (e) {
    c.closed = true;
    return c;
  }
  c.upstream = ws;
  ws.on('open', () => {
    while (c.pending.length > 0 && ws.readyState === WebSocket.OPEN) {
      try { ws.send(c.pending.shift()); } catch (e) { break; }
    }
  });
  ws.on('message', (data, isBinary) => {
    const text = isBinary ? data.toString('utf8') : String(data);
    if (DEBUG) console.log('poll u->c', cid, text.slice(0, 100));
    c.queue.push(text);
    flushPollWaiter(c);
  });
  const markClosed = () => {
    c.closed = true;
    localLeaveAll(c.clientId, c.topics);
    flushPollWaiter(c);
  };
  ws.on('close', markClosed);
  ws.on('error', (err) => {
    if (DEBUG) console.log('poll upstream error:', err && err.message ? err.message : String(err));
    markClosed();
  });
  return c;
}

function flushPollWaiter(c) {
  if (!c.waiter) return;
  const w = c.waiter;
  c.waiter = null;
  clearTimeout(w.timer);
  if (c.closed && c.queue.length === 0) {
    sendJson(w.res, 200, { ok: true, msgs: [], closed: true });
    return;
  }
  const msgs = c.queue.splice(0, c.queue.length);
  sendJson(w.res, 200, { ok: true, msgs });
}

function pollClientFromRequest(u, res) {
  const cid = (u.searchParams.get('c') || '').slice(0, 80);
  if (!cid) {
    sendJson(res, 400, { ok: false, error: 'missing client id' });
    return null;
  }
  let c = pollClients.get(cid);
  if (c && c.closed) {
    pollClients.delete(cid);
    c = null;
  }
  if (!c) {
    const upstream = upstreamFromQuery(u);
    if (!upstream) {
      sendJson(res, 403, { ok: false, error: 'upstream not allowed' });
      return null;
    }
    if (pollClients.size >= MAX_POLL_CLIENTS) {
      sendJson(res, 503, { ok: false, error: 'busy' });
      return null;
    }
    c = createPollClient(cid, upstream);
  }
  c.lastSeen = Date.now();
  return c;
}

function handlePollSend(req, res, u) {
  const c = pollClientFromRequest(u, res);
  if (!c) return;
  const waitParam = parseInt(u.searchParams.get('wait') || '0', 10);
  const wait = Math.min(POLL_MAX_WAIT_MS, Math.max(0, isNaN(waitParam) ? 0 : waitParam));
  let body = '';
  let tooBig = false;
  req.setEncoding('utf8');
  req.on('data', (chunk) => {
    if (tooBig) return;
    body += chunk;
    if (body.length > POLL_MAX_BODY) {
      tooBig = true;
      sendJson(res, 413, { ok: false, error: 'too large' });
      req.destroy();
    }
  });
  req.on('end', () => {
    if (tooBig) return;
    let list;
    try { list = JSON.parse(body); } catch (e) {
      sendJson(res, 400, { ok: false, error: 'bad json' });
      return;
    }
    if (typeof list === 'string') list = [list];
    if (!Array.isArray(list)) list = [];
    let sent = 0;
    for (const m of list) {
      if (typeof m !== 'string' || c.closed) continue;
      if (routeOutbound(c.clientId, c.entry, c.topics, m)) {
        sent++;
        continue;
      }
      if (c.upstream && c.upstream.readyState === WebSocket.OPEN) {
        try { c.upstream.send(m); sent++; } catch (e) { /* closed */ }
      } else if (c.pending.length < 128) {
        c.pending.push(m);
        sent++;
      }
    }
    if (DEBUG) console.log('poll c->u', c.cid, 'frames=' + sent);
    // Piggyback any queued incoming frames on the send response: during
    // active play both directions then ride the same HTTP round trip.
    if (c.queue.length > 0 || c.closed || wait <= 0) {
      const msgs = c.queue.splice(0, c.queue.length);
      sendJson(res, 200, { ok: true, sent, closed: c.closed, msgs });
      return;
    }
    // Nothing to send back yet and the caller asked to wait: hold the
    // response as a long-poll (same slot as /poll/recv).
    if (c.waiter) {
      const old = c.waiter;
      c.waiter = null;
      clearTimeout(old.timer);
      sendJson(old.res, 200, { ok: true, msgs: [] });
    }
    const timer = setTimeout(() => {
      if (c.waiter && c.waiter.res === res) {
        c.waiter = null;
        sendJson(res, 200, { ok: true, sent, closed: c.closed, msgs: [] });
      }
    }, wait);
    c.waiter = { res, timer };
    res.on('close', () => {
      if (c.waiter && c.waiter.res === res) {
        clearTimeout(c.waiter.timer);
        c.waiter = null;
      }
    });
  });
}

function handlePollRecv(req, res, u) {
  const c = pollClientFromRequest(u, res);
  if (!c) return;
  const waitParam = parseInt(u.searchParams.get('wait') || '15000', 10);
  const wait = Math.min(POLL_MAX_WAIT_MS, Math.max(0, isNaN(waitParam) ? 15000 : waitParam));
  if (c.queue.length > 0) {
    const msgs = c.queue.splice(0, c.queue.length);
    sendJson(res, 200, { ok: true, msgs });
    return;
  }
  if (c.closed) {
    sendJson(res, 200, { ok: true, msgs: [], closed: true });
    return;
  }
  if (c.waiter) {
    // A newer poll superseded the old one: release it with nothing.
    const old = c.waiter;
    c.waiter = null;
    clearTimeout(old.timer);
    sendJson(old.res, 200, { ok: true, msgs: [] });
  }
  const timer = setTimeout(() => {
    if (c.waiter && c.waiter.res === res) {
      c.waiter = null;
      sendJson(res, 200, { ok: true, msgs: [] });
    }
  }, wait);
  c.waiter = { res, timer };
  req.on('close', () => {
    if (c.waiter && c.waiter.res === res) {
      clearTimeout(c.waiter.timer);
      c.waiter = null;
    }
  });
}

function sweepPollClients() {
  const now = Date.now();
  for (const [cid, c] of pollClients) {
    if (now - c.lastSeen <= POLL_IDLE_MS) continue;
    localLeaveAll(c.clientId, c.topics);
    c.closed = true;
    if (c.waiter) {
      clearTimeout(c.waiter.timer);
      sendJson(c.waiter.res, 200, { ok: true, msgs: [], closed: true });
      c.waiter = null;
    }
    try { if (c.upstream) c.upstream.close(); } catch (e) {}
    pollClients.delete(cid);
  }
}

// --- WebSocket relay --------------------------------------------------------
const wss = new WebSocketServer({ noServer: true, maxPayload: 256 * 1024 });

let wsSeq = 0;

function bridge(client, upstreamUrl) {
  const upstream = new WebSocket(upstreamUrl, {
    handshakeTimeout: 10000,
    maxPayload: 256 * 1024,
  });
  let open = false;
  const pending = [];
  const clientId = 'w_' + (++wsSeq);
  const topics = new Set();
  const entry = {
    alive: () => client.readyState === WebSocket.OPEN,
    deliver: (text) => {
      if (client.readyState === WebSocket.OPEN) client.send(text);
    },
  };

  function flush() {
    if (!open) return;
    while (pending.length > 0 && upstream.readyState === WebSocket.OPEN) {
      const m = pending.shift();
      upstream.send(m.data, { binary: m.binary });
    }
  }

  client.on('message', (data, isBinary) => {
    if (DEBUG) console.log('c->u', isBinary ? 'bin' : 'txt', String(data).slice(0, 100));
    if (!isBinary && routeOutbound(clientId, entry, topics, String(data))) {
      // Delivered to the other local player directly; skip Supabase.
      return;
    }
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
    localLeaveAll(clientId, topics);
    try { if (upstream.readyState === WebSocket.OPEN || upstream.readyState === WebSocket.CONNECTING) upstream.close(code >= 1000 ? code : 1000, reason ? reason.toString() : ''); } catch (e) {}
  });
  client.on('error', () => {});
}

// --- HTTP server -------------------------------------------------------------
const server = http.createServer((req, res) => {
  let u;
  try { u = new URL(req.url || '/', 'http://relay.local'); } catch (e) { res.writeHead(400); res.end(); return; }
  if (req.method === 'OPTIONS') {
    setCors(res);
    res.writeHead(204);
    res.end();
    return;
  }
  if (req.method === 'GET' && (u.pathname === '/health' || u.pathname === '/')) {
    sendJson(res, 200, { ok: true, service: 'rng-coop-relay', localDelivered: stats.localDelivered });
    return;
  }
  if (u.pathname === '/poll/send' && req.method === 'POST') {
    handlePollSend(req, res, u);
    return;
  }
  if (u.pathname === '/poll/recv' && req.method === 'GET') {
    handlePollRecv(req, res, u);
    return;
  }
  setCors(res);
  res.writeHead(404, { 'Content-Type': 'text/plain' });
  res.end('not found');
});

server.on('upgrade', (req, socket, head) => {
  if (BLOCK_WS) {
    // Test mode: behave like a filter that refuses WebSocket upgrades.
    socket.write('HTTP/1.1 403 Forbidden\r\nConnection: close\r\n\r\n');
    socket.destroy();
    return;
  }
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

setInterval(sweepPollClients, 20000).unref();

server.listen(PORT, () => {
  console.log('rng-coop-relay listening on ' + PORT);
});
