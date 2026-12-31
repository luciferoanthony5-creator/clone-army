// Run many Studio tool calls over ONE bridge session (much faster than one process per call).
// Usage: node scripts/batch.js <calls.json>   calls = [{tool, args, tag, expect?}]  -> JSON lines
// expect: a pattern the answer must match; if it does not, nothing after it is run.
const { spawn } = require("child_process"), fs = require("fs"), path = require("path");
const bat = fs.readFileSync(path.join(process.env.LOCALAPPDATA, "Roblox", "mcp.bat"), "utf8");
const child = spawn(bat.match(/"([^"]*StudioMCP\.exe)"/)[1], [], { stdio: ["pipe", "pipe", "ignore"] });
let buf = "", next = 1; const pending = new Map();
child.stdout.on("data", (d) => { buf += d; let i; while ((i = buf.indexOf("\n")) >= 0) { const l = buf.slice(0, i); buf = buf.slice(i + 1); try { const m = JSON.parse(l); if (pending.has(m.id)) { pending.get(m.id)(m); pending.delete(m.id); } } catch {} } });
const send = (method, params) => new Promise((r) => { const id = next++; pending.set(id, r); child.stdin.write(JSON.stringify({ jsonrpc: "2.0", id, method, params }) + "\n"); });
// A picture is saved to a file, and its path stands in the text.
const picture = (c) => { const f = path.join(require("os").tmpdir(), `studio-${Date.now()}-${Math.random().toString(36).slice(2, 7)}.png`); fs.writeFileSync(f, Buffer.from(c.data, "base64")); return `[image saved ${f}]`; };
const text = (r) => (r.result?.content || []).map((c) => c.text || (c.data ? picture(c) : "")).join("") || JSON.stringify(r.error || "");
(async () => {
  await send("initialize", { protocolVersion: "2024-11-05", capabilities: {}, clientInfo: { name: "cli", version: "1" } });
  child.stdin.write(JSON.stringify({ jsonrpc: "2.0", method: "notifications/initialized", params: {} }) + "\n");
  let studio;
  for (let i = 0; i < 30 && !studio; i++) { try { studio = JSON.parse(text(await send("tools/call", { name: "list_roblox_studios", arguments: {} }))).studios.find((s) => s.mode && s.placeId === 109896577977666); } catch {} if (!studio) await new Promise((r) => setTimeout(r, 700)); }
  for (const c of JSON.parse(fs.readFileSync(process.argv[2], "utf8"))) {
    const out = text(await send("tools/call", { name: c.tool, arguments: { studio_id: studio.id, ...c.args } }));
    console.log(JSON.stringify({ tag: c.tag, out }));
    if (c.expect && !new RegExp(c.expect).test(out.trim())) { child.kill(); process.exit(1); } // the rest depends on it
  }
  child.kill(); process.exit(0);
})();
