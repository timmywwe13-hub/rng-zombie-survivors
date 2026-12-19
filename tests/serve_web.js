// Static server for the web build with the MIME types the browser is picky
// about (.wasm in particular). No dependencies, no COOP headers needed:
// the export is single-threaded (variant/thread_support=false).
import { createServer } from "node:http";
import { readFile } from "node:fs/promises";
import { extname, join, normalize } from "node:path";

const root = process.argv[2] || "build/web";
const port = Number(process.argv[3] || 8123);

const TYPES = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".wasm": "application/wasm",
  ".png": "image/png",
  ".svg": "image/svg+xml",
  ".json": "application/json",
  ".pck": "application/octet-stream",
};

createServer(async (req, res) => {
  const url = new URL(req.url, "http://127.0.0.1");
  let path = normalize(decodeURIComponent(url.pathname));
  // /?_spike=1&role=host... is a shortcut: serve index.html and keep the query.
  // (path is platform-normalized: backslashes on Windows, so match on the route.)
  const route = url.pathname.replace(/\/+$/, "");
  if (route === "" || route === "/spike") {
    path = "/index.html";
  }
  const file = join(root, path);
  try {
    let data = await readFile(file);
  if (path.endsWith(".html")) {
    // Dev hook: pipe a query value into a <meta> the game reads, so a tab that
    // reconnects or reloads with a bare URL still lands in the same mode.
    const spike = url.searchParams.get("spike") || "";
    const meta = `<meta name="rng-debug" content="spike=${spike}">`;
    data = Buffer.from(String(data).replace("<head>", `<head>${meta}`));
  }
    res.writeHead(200, {
      "content-type": TYPES[extname(path)] || "application/octet-stream",
      "cache-control": "no-store",
    });
    res.end(data);
  } catch {
    res.writeHead(404, { "content-type": "text/plain" });
    res.end("not found");
  }
}).listen(port, "127.0.0.1", () => {
  console.log(`serving ${root} on http://127.0.0.1:${port}`);
});