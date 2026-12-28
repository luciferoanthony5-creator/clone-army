// Runs a list of steps in Studio over one connection, many times faster than one st.js call each.
//   node scripts/steps.js "play" "wait 6000" "shot hud" "key G" "client return 1" "sheet all hud moves"
// play | stop | wait <ms> | key <KeyCode> [hold ms] | log [lines] | test <tester command>
// client/server/edit <luau code, or @file> | shot <name> [x,y,z lx,ly,lz]
// record <name> <seconds> [client code]   films the game view of a maximised Studio (15 pictures a second, 2560 px screen) while the code runs
// sheet <name> <shot names...>   puts shots together in one picture. Pictures go to $TEMP/clone-shots.
// QUIET=1 leaves the windows alone while the owner is playing on this computer: no focus, no film.
const { spawn, execFileSync } = require("child_process"), fs = require("fs"), path = require("path"), os = require("os");
const dir = path.join(os.tmpdir(), "clone-shots");
fs.mkdirSync(dir, { recursive: true });
const bat = fs.readFileSync(path.join(process.env.LOCALAPPDATA, "Roblox", "mcp.bat"), "utf8");
const child = spawn(bat.match(/"([^"]*StudioMCP\.exe)"/)[1], [], { stdio: ["pipe", "pipe", "ignore"] });
let buf = "", next = 1; const pending = new Map();
child.stdout.on("data", (d) => { buf += d; let i; while ((i = buf.indexOf("\n")) >= 0) { const l = buf.slice(0, i); buf = buf.slice(i + 1); try { const m = JSON.parse(l); if (pending.has(m.id)) { pending.get(m.id)(m); pending.delete(m.id); } } catch {} } });
const send = (method, params) => new Promise((r) => { const id = next++; pending.set(id, r); child.stdin.write(JSON.stringify({ jsonrpc: "2.0", id, method, params }) + "\n"); });
const text = (r) => (r.result?.content || []).map((c) => c.text || "").join("") || JSON.stringify(r.error || "");
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let studio;
const call = (name, args) => send("tools/call", { name, arguments: { studio_id: studio, ...args } });
const lua = async (side, code) => text(await call("execute_luau", { datamodel_type: side, code: code.startsWith("@") ? fs.readFileSync(code.slice(1), "utf8") : code }));
const STEP = {
	play: () => call("start_stop_play", { is_start: true }).then(text),
	stop: () => call("start_stop_play", { is_start: false }).then(text),
	wait: (a) => sleep(Number(a)),
	key: (a) => { const [k, ms] = a.split(" "); return call("user_keyboard_input", { datamodel_type: "Client", actions: ms ? [{ action: "keyDown", key_code: k }, { action: "wait", wait_time_ms: Number(ms) }, { action: "keyUp", key_code: k }] : [{ action: "keyPress", key_code: k }] }).then(() => null); },
	log: async (a) => text(await call("get_console_output", {})).split("\n").slice(-(Number(a) || 20)).join("\n"),
	test: (a) => lua("Client", `game.ReplicatedStorage.Remotes.Act:FireServer("Test", ${JSON.stringify(a)})`).then(() => null),
	client: (a) => lua("Client", a), server: (a) => lua("Server", a), edit: (a) => lua("Edit", a),
	// device iphone_7 | device default: which screen Studio pretends to have; set it before play
	device: (a) => lua("Edit", `local s = game:GetService("StudioDeviceSimulatorService") ${a === "default" ? "s:StopSimulationAsync()" : `s:SetDeviceAsync("${a}")`} return s:GetDeviceAsync()`),
	shot: async (a) => {
		const [name, at, to] = a.split(" ");
		const args = { datamodel_type: STEP.editing ? "Edit" : "Client", capture_id: "ScreenCapture_" + Date.now() };
		if (at) { args.camera_position = at.split(",").map(Number); args.look_at_position = to.split(",").map(Number); }
		const r = await call("screen_capture", args);
		const image = (r.result?.content || []).find((c) => c.type === "image");
		if (!image) return "no picture: " + text(r);
		fs.writeFileSync(path.join(dir, name + ".png"), Buffer.from(image.data, "base64"));
	},
	record: async (a) => {
		if (process.env.QUIET) return "not filmed: it would film whatever window is in front";
		const [name, seconds, ...code] = a.split(" ");
		const file = path.join(dir, name + ".mp4");
		const film = spawn("ffmpeg", ["-v", "error", "-y", "-f", "lavfi", "-i", "ddagrab=framerate=15:draw_mouse=0:offset_y=250:video_size=2560x1090,hwdownload,format=bgra", "-t", seconds, "-vf", "scale=1280:-2", "-r", "15", "-c:v", "libx264", "-preset", "ultrafast", "-pix_fmt", "yuv420p", file], { stdio: ["ignore", "ignore", "pipe"] });
		let wrong = ""; film.stderr.on("data", (d) => { wrong += d; });
		const done = new Promise((r) => film.on("exit", r));
		await sleep(500);
		if (code.length) await lua("Client", code.join(" "));
		await done;
		return wrong || file;
	},
	sheet: (a) => {
		const [name, ...shots] = a.split(" ");
		execFileSync("python", ["-c", `
import sys
from PIL import Image
d, name, *shots = sys.argv[1:]
cols = 2 if len(shots) < 5 else 3
w = 1920 // cols
ims = [Image.open(f"{d}/{s}.png").convert("RGB") for s in shots]
h = w * ims[0].height // ims[0].width
c = Image.new("RGB", (w * cols, h * -(-len(ims) // cols)))
for i, m in enumerate(ims): c.paste(m.resize((w, h)), (i % cols * w, i // cols * h))
c.save(f"{d}/{name}.png")`, dir, name, ...shots]);
		return path.join(dir, name + ".png");
	},
};
(async () => {
	if (!process.env.QUIET) try { execFileSync("powershell", ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File", path.join(__dirname, "focus-studio.ps1")], { stdio: "ignore" }); } catch {}
	await send("initialize", { protocolVersion: "2024-11-05", capabilities: {}, clientInfo: { name: "cli", version: "1" } });
	child.stdin.write(JSON.stringify({ jsonrpc: "2.0", method: "notifications/initialized", params: {} }) + "\n");
	for (let i = 0; i < 60 && !studio; i++) {
		try { const s = JSON.parse(text(await send("tools/call", { name: "list_roblox_studios", arguments: {} }))).studios.find((s) => s.mode && s.placeId === 109896577977666); if (s) { studio = s.id; STEP.editing = s.mode === "Edit"; } } catch {}
		if (!studio) await sleep(400);
	}
	if (!studio) { console.log("Grow a Clone Army is not open in a connected Studio"); process.exit(1); }
	for (const step of process.argv.slice(2)) {
		const [name, ...rest] = step.split(" ");
		if (name === "play") STEP.editing = false; else if (name === "stop") STEP.editing = true;
		const out = await STEP[name](rest.join(" "));
		if (out) console.log(`${name} ${rest.join(" ").slice(0, 40)}: ${out}`);
	}
	child.kill(); process.exit(0);
})();
