// Plays groups of features with real keys, films them and lays the pictures on sheets, so somebody can LOOK at them.
// CLOSE=1 shows only the middle of the picture, larger. FPS=15 takes more pictures a second, for short effects.
//   node scripts/looks.js            all scenes    |    node scripts/looks.js air block    only these
// Starts a fresh game first, so no window or setting of an earlier test is in the way; SAME=1 stays in the running one.
// Sheets: $TEMP/clone-looks/<scene>-1.png ... Look at every one before publishing (README).
const { execFileSync } = require("child_process"), fs = require("fs"), path = require("path"), os = require("os");
const out = path.join(os.tmpdir(), "clone-looks");
fs.mkdirSync(out, { recursive: true });
const near = "client @scripts/beside.luau", style = (n) => ["client game.ReplicatedStorage.Remotes.Act:FireServer('Style','" + n + "') game.ReplicatedStorage.Remotes.Act:FireServer('Hand',false) return 1", "wait 900"];
const camp = (level) => ["test go " + level, "wait 2200", "test refill", "client game.ReplicatedStorage.Remotes.Act:FireServer('Order','retreat') return 1", "wait 900"];
const moves = (name) => ({ before: [...style(name), ...camp(3), near], keys: ["keys ButtonR2:40 450 ButtonR2:40 450 ButtonR2:40 450 ButtonR2:40 1300", near, "keys Q:60 1700", "test refill", near, "keys E:60 2300"] });
const ults = (name, list) => ({ before: [...style(name), ...camp(3), near, "test nowait"], keys: ["client workspace:SetAttribute('Ults', '" + list + "') return 1", "client @scripts/ults.luau", "wait " + (list.includes("BlackSun") ? 7500 : list.split(",").length * 4100)], after: ["test nowait"] });
const SCENES = {
	// on a clear stage and from the side, so the body can be seen
	// the camera stands at the side, so A runs ahead
	move: { before: [...style("Sword"), "client @scripts/stage.luau", "wait 1200"], keys: ["keys A+ 900 A- 350 A+ 500 Space:60 330 Space:60 900 LeftShift:50 250 Space:60 900 A- 300", "keys D+ 500 D- 30 A+ 500 A- 300 C+ 250 A+ 60 LeftShift:50 700 A- C- 300"], after: ["client workspace.Stage:Destroy() return 1", "test go"] },
	dash: { before: [...style("Sword"), "client @scripts/stage.luau", "wait 1200"], keys: ["keys A+ 500 LeftShift:50 700 LeftShift:50 900 Space:60 260 LeftShift:50 900 A- 400", "keys D+ 400 Space:60 300 Space:60 350 Space:60 350 Space:60 350 LeftShift:50 1200 D- 300"], after: ["client workspace.Stage:Destroy() return 1", "test go"] },
	fall: { before: [...style("Sword"), "client @scripts/stage.luau", "wait 1200"], keys: ["client local r=game.Players.LocalPlayer.Character.HumanoidRootPart r.CFrame+=Vector3.yAxis*26 return 1", "keys A+ 1700 A- 400", "client local r=game.Players.LocalPlayer.Character.HumanoidRootPart r.CFrame+=Vector3.yAxis*22 return 1", "keys 150 ButtonR2:50 1300"], after: ["client workspace.Stage:Destroy() return 1", "test go"] },
	row: { before: [...style("Sword"), "test upgrades 0", ...camp(3), near], keys: ["keys ButtonR2:40 420 ButtonR2:40 420 ButtonR2:40 420 ButtonR2:40 1100", near, "keys ButtonR2:40 420 ButtonR2:40 420 ButtonR2:40 380 W+ 40 ButtonR2:40 200 W- 900"] },
	fists: { before: [...style("Sword"), "test upgrades 0", "key One", ...camp(3), near], keys: ["keys ButtonR2:40 450 ButtonR2:40 450 ButtonR2:40 450 ButtonR2:40 1100", "keys Two:60 700 One:60 700", near, "keys ButtonR2+ 1500 ButtonR2- 700"] },
	air: { before: [...style("Sword"), ...camp(3), near], keys: ["keys ButtonR2:40 420 ButtonR2:40 420 ButtonR2:40 380 S+ 60 ButtonR2:40 60 S- 180 Space:60 260 ButtonR2:40 420 ButtonR2:40 420 ButtonR2:40 420 ButtonR2:40 1300"] },
	heavy: { before: [...style("Sword"), ...camp(3), near], keys: ["keys ButtonR2+ 1500 ButtonR2- 900", near, "keys LeftShift:50 130 ButtonR2:40 900"] },
	block: { before: [...style("Sword"), "test upgrades 0", ...camp(3), "test god", near], keys: ["keys C+ 5200 C- 900"], after: ["test god"] },
	hurt: { before: [...style("Sword"), "test upgrades 0", ...camp(3), "test god", near], keys: ["wait 5500"], after: ["test god"] },
	clones: { before: [...style("Sword"), ...camp(3), near, "client game.ReplicatedStorage.Remotes.Act:FireServer('Order','charge') return 1"], keys: ["keys 600 ButtonR2:40 420 ButtonR2:40 420 ButtonR2:40 420 ButtonR2:40 1500 ButtonR2:40 420 ButtonR2:40 1500"] },
	ults1: ults("Sword", "SkyCut,GiantYou"), ults2: ults("Archer", "ArrowStorm,StarFall"), ults3: ults("Tank", "ShieldFall"), ults4: ults("Wizard", "BlackSun"),
	boss: { before: [...style("Sword"), "test boss kaboom", "wait 3500", "client @scripts/beside-boss.luau"], keys: ["keys ButtonR2:40 420 ButtonR2:40 420 ButtonR2:40 420 ButtonR2:40 1200 LeftShift:50 300 Q:60 1700 E:60 1800"] },
	sword: moves("Sword"), archer: moves("Archer"), giant: moves("Giant"), tank: moves("Tank"), wizard: moves("Wizard"),
};
const asked = process.argv.slice(2);
if (!process.env.SAME) execFileSync("node", [path.join(__dirname, "steps.js"), "stop", "wait 1000", "play", "wait 6000", "test give all", "test god", "wait 500"], { stdio: "ignore", timeout: 60000 });
for (const name of asked.length ? asked : Object.keys(SCENES)) {
	const scene = SCENES[name];
	const said = execFileSync("node", [path.join(__dirname, "steps.js"), ...scene.before, "film start", "wait 300", ...scene.keys, "film stop", ...(scene.after || [])], { encoding: "utf8", timeout: 90000 });
	const film = said.match(/[A-Za-z]:[^\s"']+\.(mp4|webm|mkv|avi|mov)/);
	if (!film) { console.log(name + ": no film\n" + said); continue; }
	for (const old of fs.readdirSync(out)) if (old.startsWith(name + "-")) fs.rmSync(path.join(out, old));
	execFileSync("ffmpeg", ["-v", "error", "-y", "-i", film[0], "-vf", "fps=" + (process.env.FPS || 5) + (process.env.CLOSE ? ",crop=iw*0.45:ih*0.7:iw*0.275:ih*0.15" : "") + ",scale=480:-2,tile=4x5", path.join(out, name + "-%d.png")]);
	console.log(name + ": " + fs.readdirSync(out).filter((f) => f.startsWith(name + "-")).length + " sheets in " + out + "  (" + said.split("\n").filter((l) => /away|no guard/.test(l)).join("; ") + ")");
}
