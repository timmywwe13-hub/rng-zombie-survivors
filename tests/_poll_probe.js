// Ad-hoc HTTPS poll probe (the transport the game uses when WebSockets are
// blocked): two clients join a room through the relay's /poll endpoints and
// exchange broadcasts. Uses the same shape as the game: frame sends are
// POST /poll/send (responses piggyback queued incoming frames), idle listening
// is POST /poll/send with an empty body and wait=<ms>.
// Usage: node tests/_poll_probe.js [http://relayHost]   (ws:// is converted to http://)
// Prints POLL_OK / POLL_FAIL.
const KEY = 'sb_publishable_I8IzmI1anP_A8c1jqjeFVQ_Q9rO5VYA';
const upstream = 'wss://wrnsgderoroqvommsskp.supabase.co/realtime/v1/websocket?apikey=' + KEY + '&vsn=1.0.0';
const base = (process.argv[2] || 'http://127.0.0.1:8787').replace(/^ws/, 'http');
const b = Buffer.from(upstream, 'utf8').toString('base64').replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
const code = 'PLT' + Math.random().toString(36).slice(2, 4).toUpperCase();
const topic = 'realtime:room:rngcoop_' + code;
const seen = { 1: [], 2: [] };
let waitMs = 0;

function mkClient(name) {
  return new Promise((resolve) => {
    const cid = name + '_' + Date.now() + '_' + Math.random().toString(36).slice(2, 6);
    const sendUrl = `${base}/poll/send?c=${cid}&b=${b}`;
    const waitUrl = `${base}/poll/send?c=${cid}&b=${b}&wait=2000`;
    const sendFrames = (frames) => fetch(sendUrl, {
      method: 'POST',
      headers: { 'Content-Type': 'text/plain;charset=UTF-8' },
      body: JSON.stringify(frames),
    }).then((r) => r.json());
    let resolved = false;
    const handle = (j) => {
      for (const m of (j.msgs || [])) {
        if (m.includes('"event":"lint"')) seen[name].push(m);
        if (!resolved && m.includes('"event":"phx_reply"') && m.includes('"status":"ok"')) {
          resolved = true;
          resolve({ send: (ev, payload) => sendFrames([JSON.stringify({ topic, event: 'broadcast', payload: { type: 'broadcast', event: ev, payload }, ref: '' })]) });
        }
      }
    };
    (async () => {
      const join = JSON.stringify({
        topic, event: 'phx_join',
        payload: { config: { broadcast: { self: false, ack: false }, presence: { key: name }, private: false }, access_token: KEY },
        ref: '1',
      });
      try { handle(await sendFrames([join])); } catch (e) { console.log(name, 'send err', e.message); }
      while (true) {
        let r;
        const t0 = Date.now();
        try {
          r = await fetch(waitUrl, { method: 'POST', headers: { 'Content-Type': 'text/plain;charset=UTF-8' }, body: '[]' });
        } catch (e) { console.log(name, 'wait fetch err', e.message); break; }
        let j;
        try { j = await r.json(); } catch (e) { console.log(name, 'bad json', r.status); break; }
        if (!j.ok) { console.log(name, 'relay err', JSON.stringify(j)); break; }
        if (name === '1' && waitMs === 0 && (j.msgs || []).length === 0) waitMs = Date.now() - t0;
        handle(j);
        if (j.closed) { console.log(name, 'closed'); break; }
      }
    })();
  });
}

(async () => {
  console.log('base', base, 'room', code);
  const a = await mkClient('1');
  const c = await mkClient('2');
  console.log('BOTH JOINED');
  await a.send('lint', { hello: 'from-1' });
  setTimeout(() => a.send('lint', { hello2: 'from-1-again' }), 300);
  setTimeout(() => c.send('lint', { reply: 'from-2' }), 600);
  setTimeout(() => {
    const ok = seen['1'].length >= 1 && seen['2'].length >= 1 && waitMs >= 1500;
    console.log('WAIT_MS=' + waitMs + ' a_got=' + seen['1'].length + ' b_got=' + seen['2'].length + ' => ' + (ok ? 'POLL_OK' : 'POLL_FAIL'));
    process.exit(ok ? 0 : 1);
  }, 3800);
})();
