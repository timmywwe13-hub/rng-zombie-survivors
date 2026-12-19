// Co-op relay for Deno Deploy (https://dash.deno.com) - the same relay as
// server.js, without any npm dependency.
//
//   /ws?upstream=<url-encoded Supabase Realtime wss URL>
//   /health -> {"ok":true,"service":"rng-coop-relay"}
//
// Only *.supabase.co Realtime WebSocket URLs are accepted; frames are piped
// byte-for-byte in both directions.
//
// Deploy: dash.deno.com -> Create a Playground -> paste this file -> Deploy.
// Use wss://<your-project>.deno.dev as the RELAY URL in the game.

const ALLOWED_HOST_SUFFIX = ".supabase.co";
const ALLOWED_PATH = "/realtime/v1/websocket";
const MAX_UPSTREAM = 64;
let upstreamCount = 0;

function allowedUpstream(raw: string): string | null {
  try {
    const u = new URL(raw);
    const host = u.hostname.toLowerCase();
    if (u.protocol !== "wss:" && u.protocol !== "ws:") return null;
    if (!host.endsWith(ALLOWED_HOST_SUFFIX)) return null;
    if (u.pathname !== ALLOWED_PATH) return null;
    return u.toString();
  } catch {
    return null;
  }
}

function bridge(client: WebSocket, upstream: WebSocket): void {
  const pending: (string | ArrayBuffer)[] = [];
  // Deno's "open" event gives a real WebSocket in the event's extras in some
  // versions; the standard path is to use the socket object directly.
  upstream.binaryType = "arraybuffer";
  client.binaryType = "arraybuffer";

  const sendUp = (data: string | ArrayBuffer) => {
    if (upstream.readyState === WebSocket.OPEN) {
      try { upstream.send(data); } catch { /* closed */ }
    } else if (upstream.readyState === WebSocket.CONNECTING) {
      pending.push(data);
    }
  };
  const sendDown = (data: string | ArrayBuffer) => {
    if (client.readyState === WebSocket.OPEN) {
      try { client.send(data); } catch { /* closed */ }
    }
  };

  // Queue frames until upstream opens. Deno's WebSocket fires open on the
  // socket object itself.
  const flush = () => {
    while (pending.length > 0 && upstream.readyState === WebSocket.OPEN) {
      const d = pending.shift()!;
      try { upstream.send(d); } catch { break; }
    }
  };
  if (upstream.readyState === WebSocket.OPEN) flush();

  upstream.addEventListener("open", flush);
  client.addEventListener("message", (e) => sendUp(e.data as string | ArrayBuffer));
  upstream.addEventListener("message", (e) => sendDown(e.data as string | ArrayBuffer));
  client.addEventListener("close", () => {
    upstreamCount = Math.max(0, upstreamCount - 1);
    try { upstream.close(); } catch { /* ignore */ }
  });
  upstream.addEventListener("close", () => {
    upstreamCount = Math.max(0, upstreamCount - 1);
    try { client.close(); } catch { /* ignore */ }
  });
  client.addEventListener("error", () => {
    try { upstream.close(); } catch { /* ignore */ }
  });
  upstream.addEventListener("error", () => {
    try { client.close(); } catch { /* ignore */ }
  });
}

Deno.serve((req: Request): Response | Promise<Response> => {
  const url = new URL(req.url);
  if (url.pathname === "/health") {
    return new Response(JSON.stringify({ ok: true, service: "rng-coop-relay" }), {
      headers: { "content-type": "application/json", "access-control-allow-origin": "*" },
    });
  }
  if (url.pathname !== "/ws") return new Response("not found", { status: 404 });
  if (req.headers.get("upgrade")?.toLowerCase() !== "websocket") {
    return new Response("expected websocket upgrade", { status: 426 });
  }
  let rawUp = url.searchParams.get("upstream") ?? "";
  const b = url.searchParams.get("b");
  if (b) {
    try {
      let s = b.replace(/-/g, "+").replace(/_/g, "/");
      while (s.length % 4) s += "=";
      rawUp = atob(s);
    } catch {
      rawUp = "";
    }
  }
  const upstreamUrl = allowedUpstream(rawUp);
  if (!upstreamUrl) return new Response("upstream not allowed", { status: 403 });
  if (upstreamCount >= MAX_UPSTREAM) return new Response("busy", { status: 503 });

  const { response, socket: client } = Deno.upgradeWebSocket(req);
  upstreamCount++;
  let upstream: WebSocket;
  try {
    upstream = new WebSocket(upstreamUrl);
  } catch {
    upstreamCount = Math.max(0, upstreamCount - 1);
    try { client.close(); } catch { /* ignore */ }
    return response;
  }
  bridge(client, upstream);
  return response;
});
