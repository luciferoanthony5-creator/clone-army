// Shortcuts over studio-mcp.js. Studio id is looked up each call.
//   node scripts/st.js lua <Edit|Server|Client> <file.luau>
//   node scripts/st.js shot <x,y,z> <lx,ly,lz> [outfile]      (edit-time capture)
//   node scripts/st.js go <x,y,z>            (walk the character there; Play mode)
//   node scripts/st.js list                    (open Studios; set STUDIO_ID to pick one)
//   node scripts/st.js key <KeyCode> [holdMs]  (press or hold a key; Play mode)
//   node scripts/st.js play | stop | log [lines]
//   node scripts/st.js tool <toolName> '<json args without studio_id>'
// Two players: run this in Edit, inside task.spawn; EndTest("done") on the server ends it:
//   game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2, "")
const fs = require("fs"), path = require("path"), os = require("os");
const { execFileSync } = require("child_process");
const bridge = path.join(__dirname, "studio-mcp.js");
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "st-"));
function run(tool, args) {
	const f = path.join(tmp, "a.json");
	fs.writeFileSync(f, JSON.stringify(args));
	return execFileSync("node", [bridge, "call", tool, f], { encoding: "utf8", stdio: ["ignore", "pipe", "ignore"], maxBuffer: 1 << 28 }).trim();
}
// STUDIO_ID picks one Studio when several are open (a multiplayer test opens a server and a
// Studio per client); `node scripts/st.js list` prints them.
const studios = JSON.parse(run("list_roblox_studios", {})).studios;
const [cmd, a, b, c] = process.argv.slice(2);
const studio_id = process.env.STUDIO_ID || (cmd === "list" ? null : require("./studio-id.js")(run).id);
// Input and capture only work while the Studio window is in front.
if (["shot", "go", "key", "tool"].includes(cmd)) {
	try { execFileSync("powershell", ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File", path.join(__dirname, "focus-studio.ps1")], { stdio: "ignore" }); } catch {}
}
let out;
if (cmd === "list") out = JSON.stringify(studios, null, 1);
else if (cmd === "lua") out = run("execute_luau", { studio_id, datamodel_type: a, code: fs.readFileSync(b, "utf8") });
else if (cmd === "shot") {
	const mode = (studios.find((s) => s.id === studio_id) || {}).mode;
	const args = { studio_id, datamodel_type: mode === "Edit" ? "Edit" : "Client", capture_id: "ScreenCapture_" + Date.now() };
	if (a && a !== "-") { args.camera_position = a.split(",").map(Number); args.look_at_position = b.split(",").map(Number); }
	out = run("screen_capture", args);
	const m = out.match(/\[image saved (.*)\]/);
	if (m && c) { fs.copyFileSync(m[1], c); out = "saved " + c; }
} else if (cmd === "play" || cmd === "stop") out = run("start_stop_play", { studio_id, is_start: cmd === "play" });
else if (cmd === "log") out = run("get_console_output", { studio_id }).split("\n").slice(-(Number(a) || 20)).join("\n");
else if (cmd === "go") { const [x, y, z] = a.split(",").map(Number); out = run("character_navigation", { studio_id, datamodel_type: "Client", x, y, z, speed_multiplier: 3 }); }
else if (cmd === "key") out = run("user_keyboard_input", { studio_id, datamodel_type: "Client", actions: b ? [{ action: "keyDown", key_code: a }, { action: "wait", wait_time_ms: Number(b) }, { action: "keyUp", key_code: a }] : [{ action: "keyPress", key_code: a }] });
else if (cmd === "tool") out = run(a, { studio_id, ...(b ? JSON.parse(b.startsWith("@") ? fs.readFileSync(b.slice(1), "utf8") : b) : {}) });
console.log(out);
fs.rmSync(tmp, { recursive: true, force: true });
