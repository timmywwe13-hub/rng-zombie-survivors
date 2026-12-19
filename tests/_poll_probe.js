// Ad-hoc HTTP long-poll probe: two clients join a room through the relay's
// /poll endpoints and exchange a broadcast each way.
// Usage: node tests/_poll_probe.js [http://relayHost]   (ws:// is converted to http://)
// Prints POLL_OK / POLL_FAIL.
const KEY = 'sb_publishable_I8IzmI1anP_A8c1jqjeFVQ_Q9rO5VYA';
const upstream = 'wss://wrnsgderoroqvommsskp.supabase.co/realtime/v1/websocket?apikey=' + KEY + '&vsn=1.0.0';
const base = (process.argv[2] || 'http://127.0.0.1:8787').replace(/^ws/, 'http');
const b = Buffer.from(upstream, 'utf8').toString('base64').replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
const code = 'PLT' + Math.random().toString(36).slice(2, 4).toUpperCase();
const topic = 'realtime:room:rngcoop_' + code;
const seen = { 1: [], 2: [] };

function mkClient(name) {
  return new Promise((resolve) => {
    const cid = name + '_' + Date.now() + '_' + Math.random().toString(36).slice(2, 6);
    const sendUrl = `${base}/poll/send?c=${cid}&b=${b}`;
    const recvUrl = `${base}/poll/recv?c=${cid}&b=${b}&wait=2000`;
    const sendFrames = (frames) => fetch(sendUrl, {
      method: 'POST',
      headers: { 'Content-Type': 'text/plain;charset=UTF-8' },
      body: JSON.stringify(frames),
    }).then((r) => r.json());
    let resolved = false;
    (async () => {
      const join = JSON.stringify({
        topic, event: 'phx_join',
        payload: { config: { broadcast: { self: false, ack: false }, presence: { key: name }, private: false }, access_token: KEY },
        ref: '1',
      });
      await sendFrames([join]);
      while (true) {
        let r;
        try { r = await fetch(recvUrl); } catch (e) { console.log(name, 'recv fetch err', e.message); break; }
        let j;
        try { j = await r.json(); } catch (e) { console.log(name, 'bad json', r.status); break; }
        if (!j.ok) { console.log(name, 'relay err', JSON.stringify(j)); break; }
        for (const m of (j.msgs || [])) {
          if (m.includes('"event":"lint"')) seen[name].push(m);
          if (!resolved && m.includes('"event":"phx_reply"') && m.includes('"status":"ok"')) {
            resolved = true;
            resolve({ send: (ev, payload) => sendFrames([JSON.stringify({ topic, event: 'broadcast', payload: { type: 'broadcast', event: ev, payload }, ref: '' })]) });
          }
        }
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
    const ok = seen['1'].length >= 1 && seen['2'].length >= 1;
    console.log('RESULT a_got=' + seen['1'].length + ' b_got=' + seen['2'].length + ' => ' + (ok ? 'POLL_OK' : 'POLL_FAIL'));
    process.exit(ok ? 0 : 1);
  }, 3500);
})();
