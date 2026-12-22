// Minimal stdio MCP client for Roblox StudioMCP.
// Usage: node scripts/studio-mcp.js list
//        node scripts/studio-mcp.js call <tool> <jsonArgsFile>
const { spawn } = require("child_process");
const fs = require("fs");
// Studio installs %LOCALAPPDATA%\Roblox\mcp.bat, which names the current StudioMCP.exe.
// Set STUDIO_MCP_EXE to override.
const path = require("path");
function findExe() {
	if (process.env.STUDIO_MCP_EXE) return process.env.STUDIO_MCP_EXE;
	const bat = fs.readFileSync(path.join(process.env.LOCALAPPDATA, "Roblox", "mcp.bat"), "utf8");
	const m = bat.match(/"([^"]*StudioMCP\.exe)"/);
	if (!m) throw new Error("StudioMCP.exe not found in mcp.bat; set STUDIO_MCP_EXE");
	return m[1];
}
const EXE = findExe();
const EXE_ARGS = [];
const [mode, tool, argsFile] = process.argv.slice(2);
const child = spawn(EXE, EXE_ARGS, { stdio: ["pipe", "pipe", "pipe"] });
let buf = "";
const pending = new Map();
let nextId = 1;
child.stdout.on("data", (d) => {
	buf += d.toString();
	let i;
	while ((i = buf.indexOf("\n")) >= 0) {
		const line = buf.slice(0, i).trim();
		buf = buf.slice(i + 1);
		if (!line) continue;
		let msg;
		try { msg = JSON.parse(line); } catch { continue; }
		if (msg.id && pending.has(msg.id)) { pending.get(msg.id)(msg); pending.delete(msg.id); }
	}
});
child.stderr.on("data", (d) => process.stderr.write(d));
function send(method, params, notify) {
	const msg = { jsonrpc: "2.0", method, params };
	if (notify) { child.stdin.write(JSON.stringify(msg) + "\n"); return Promise.resolve(); }
	const id = nextId++;
	msg.id = id;
	child.stdin.write(JSON.stringify(msg) + "\n");
	return new Promise((res) => pending.set(id, res));
}
const timer = setTimeout(() => { console.log("TIMEOUT"); child.kill(); process.exit(2); }, Number(process.env.STUDIO_MCP_TIMEOUT || 180000));
(async () => {
	await send("initialize", { protocolVersion: "2024-11-05", capabilities: {}, clientInfo: { name: "cli", version: "1" } });
	await send("notifications/initialized", {}, true);
	let r;
	if (mode === "list") {
		r = await send("tools/list", {});
		for (const t of r.result.tools) console.log(`${t.name}: ${JSON.stringify(t.inputSchema.properties)}\n  ${(t.description || "").slice(0, 200)}`);
	} else {
		const args = argsFile ? JSON.parse(fs.readFileSync(argsFile, "utf8")) : {};
		// A fresh proxy has no Studio attached yet; Studio reconnects within a few seconds.
		{
			for (let i = 0; i < 40; i++) {
				const l = await send("tools/call", { name: "list_roblox_studios", arguments: {} });
				const t = (l.result?.content || []).map((c) => c.text || "").join("");
				let found = false;
				try { found = JSON.parse(t).studios.length > 0; } catch {}
				if (found) break;
				await new Promise((res) => setTimeout(res, 1500));
			}
		}
		r = await send("tools/call", { name: tool, arguments: args });
		if (r.error) console.log("ERROR", JSON.stringify(r.error));
		else for (const c of r.result.content || []) {
			if (c.type === "image") {
				const f = `${process.env.TEMP}\\studio_shot_${Date.now()}.${(c.mimeType || "image/png").split("/")[1]}`;
				fs.writeFileSync(f, Buffer.from(c.data, "base64"));
				console.log(`[image saved ${f}]`);
			} else console.log(c.type === "text" ? c.text : `[${c.type}]`);
		}
	}
	clearTimeout(timer);
	child.kill();
	process.exit(0);
})();
