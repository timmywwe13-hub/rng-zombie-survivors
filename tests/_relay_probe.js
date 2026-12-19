// Ad-hoc relay probe: two clients join a room through the relay and exchange a
// broadcast each way. Usage: node tests/_relay_probe.js [relayBaseUrl]
const path = require('path');
const WebSocket = require(path.join(__dirname, '..', 'relay', 'node_modules', 'ws'));
const KEY = 'sb_publishable_I8IzmI1anP_A8c1jqjeFVQ_Q9rO5VYA';
const upstream = 'wss://wrnsgderoroqvommsskp.supabase.co/realtime/v1/websocket?apikey=' + KEY + '&vsn=1.0.0';
const relayBase = process.argv[2] || 'ws://127.0.0.1:8787';
const b64url = (s) => Buffer.from(s, 'utf8').toString('base64').replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
const url = process.env.DIRECT ? upstream : relayBase + '/ws?' + (process.env.LEGACY ? 'upstream=' + encodeURIComponent(upstream) : 'b=' + b64url(upstream));
const code = 'RLT' + Math.random().toString(36).slice(2, 4).toUpperCase();
const topic = 'realtime:room:rngcoop_' + code;
let seen = { 1: [], 2: [] };
function mk(name) {
  return new Promise((res) => {
    const w = new WebSocket(url);
    w.on('open', () => {
      w.send(JSON.stringify({ topic, event: 'phx_join', payload: { config: { broadcast: { self: false, ack: false }, presence: { key: name }, private: false }, access_token: KEY }, ref: '1' }));
    });
    w.on('message', (d) => {
      const s = d.toString();
      console.log(name, 'RECV', s.replace(/"topic":"[^"]*"/, '').slice(0, 140));
      if (s.indexOf('"event":"lint"') >= 0) seen[name].push(s);
      if (s.indexOf('phx_reply') >= 0 && s.indexOf('"ok"') >= 0) res(w);
    });
    w.on('close', (c, r) => console.log(name, 'close', c, String(r)));
    w.on('error', (e) => console.log(name, 'err', e.message));
  });
}
(async () => {
  const a = await mk('1');
  const b = await mk('2');
  console.log('BOTH JOINED');
  setTimeout(() => a.send(JSON.stringify({ topic, event: 'broadcast', payload: { type: 'broadcast', event: 'lint', payload: { hello: 'from-1' } }, ref: '' })), 1200);
  setTimeout(() => a.send(JSON.stringify({ topic, event: 'broadcast', payload: { type: 'broadcast', event: 'lint', payload: { hello2: 'from-1-again' } }, ref: '' })), 1600);
  setTimeout(() => b.send(JSON.stringify({ topic, event: 'broadcast', payload: { type: 'broadcast', event: 'lint', payload: { reply: 'from-2' } }, ref: '' })), 2000);
  setTimeout(() => {
    console.log('RESULT a_got=' + seen['1'].length + ' b_got=' + seen['2'].length + ' => ' + ((seen['1'].length >= 1 && seen['2'].length >= 1) ? 'RELAY_OK' : 'RELAY_FAIL'));
    process.exit((seen['1'].length >= 1 && seen['2'].length >= 1) ? 0 : 1);
  }, 5500);
})();
