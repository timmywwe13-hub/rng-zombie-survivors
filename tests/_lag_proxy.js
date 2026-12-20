// Slow / flaky HTTP proxy used to reproduce a school network in the co-op lag
// gate. It forwards the relay's HTTPS long-poll endpoints with an added delay
// in BOTH directions (like a ~150-300 ms school proxy), refuses WebSocket
// upgrades (like a filter that blocks WebSockets) and can stall every request
// for a window to reproduce the periodic "everything hangs for a few seconds"
// behaviour that used to kick the guest out of a run.
//
//   PORT=8795 TARGET=http://127.0.0.1:8794 DELAY_MS=150 \
//   STALL_EVERY_MS=9000 STALL_FOR_MS=4500 STALL_EXTRA_MS=1200 \
//   node tests/_lag_proxy.js
//
// Prints one JSON status line on every request (for test logs).
const http = require('http');

const PORT = parseInt(process.env.PORT || '8795', 10);
const TARGET = process.env.TARGET || 'http://127.0.0.1:8794';
const DELAY_MS = parseInt(process.env.DELAY_MS || '150', 10);
const STALL_EVERY_MS = parseInt(process.env.STALL_EVERY_MS || '0', 10);
const STALL_FOR_MS = parseInt(process.env.STALL_FOR_MS || '0', 10);
const STALL_EXTRA_MS = parseInt(process.env.STALL_EXTRA_MS || '0', 10);

const target = new URL(TARGET);
const started = Date.now();
let stats = { reqs: 0, stalled: 0, errors: 0 };

function stallExtraAt(t) {
  if (STALL_EVERY_MS <= 0 || STALL_FOR_MS <= 0) return 0;
  // Windows start after the first couple of seconds so the initial join is
  // not always the thing being stalled.
  const phase = (t - 2500) % STALL_EVERY_MS;
  if (t < 2500 || phase < 0 || phase >= STALL_FOR_MS) return 0;
  return STALL_EXTRA_MS;
}

function delay(ms) {
  return new Promise((r) => setTimeout(r, ms));
}

const server = http.createServer((req, res) => {
  const chunks = [];
  req.on('data', (c) => chunks.push(c));
  req.on('end', async () => {
    const body = Buffer.concat(chunks);
    const extra = stallExtraAt(Date.now() - started);
    if (extra > 0) stats.stalled++;
    stats.reqs++;
    const wait = DELAY_MS + extra;
    if (wait > 0) await delay(wait);
    const opts = {
      hostname: target.hostname,
      port: target.port || 80,
      path: req.url,
      method: req.method,
      headers: {
        'content-type': req.headers['content-type'] || 'text/plain;charset=UTF-8',
        'content-length': body.length,
      },
    };
    const up = http.request(opts, (ures) => {
      const out = [];
      ures.on('data', (c) => out.push(c));
      ures.on('end', async () => {
        if (extra > 0) await delay(DELAY_MS + extra);
        if (res.writableEnded) return;
        const hdrs = {
          'Content-Type': 'application/json',
          'Cache-Control': 'no-store',
          'Access-Control-Allow-Origin': '*',
        };
        res.writeHead(ures.statusCode || 502, hdrs);
        res.end(Buffer.concat(out));
        if (req.url.startsWith('/poll/send')) {
          console.log(JSON.stringify({ t: Date.now() - started, req: stats.reqs, stalled: extra > 0, extra, code: ures.statusCode, ms: wait * 2 + DELAY_MS }));
        }
      });
    });
    up.on('error', (e) => {
      stats.errors++;
      if (!res.writableEnded) {
        res.writeHead(502, { 'Content-Type': 'application/json' });
        res.end(JSON.stringify({ ok: false, error: 'proxy upstream: ' + e.message }));
      }
    });
    if (body.length > 0) up.write(body);
    up.end();
  });
});

server.on('upgrade', (req, socket) => {
  // Like a WebSocket-blocking filter: refuse every upgrade. The game must
  // fall back to the HTTPS long-poll transport.
  try {
    socket.write('HTTP/1.1 403 Forbidden\r\nConnection: close\r\n\r\n');
  } catch (e) {}
  socket.destroy();
});

server.listen(PORT, () => {
  console.log('lag proxy listening on ' + PORT + ' -> ' + TARGET + ' delay=' + DELAY_MS + 'ms each way stall=' + STALL_EVERY_MS + '/' + STALL_FOR_MS + 'ms +' + STALL_EXTRA_MS + 'ms');
});
