// Uploads the skinned characters, the boat and the dock (art/models/light.py) and the map models
// (art/models/ship.py) as private Models and puts them into the open place as ReplicatedStorage.PeopleModels: one MeshPart each.
// Usage: node scripts/import-people.js new [name ...]   uploads what changed in art/export/people and art/export/map
//        node scripts/import-people.js     only puts the uploaded ones into the place again
// art/export/people.json remembers the uploads. Studio must be in Edit mode, and the art folder
// approved for uploads in Studio: Assistant Settings -> MCP Permissions.
const { spawn } = require("child_process"), fs = require("fs"), path = require("path"), crypto = require("crypto");
const book = path.join(__dirname, "..", "art", "export", "people.json");
const known = fs.existsSync(book) ? JSON.parse(fs.readFileSync(book, "utf8")) : {};
const bat = fs.readFileSync(path.join(process.env.LOCALAPPDATA, "Roblox", "mcp.bat"), "utf8");
const child = spawn(bat.match(/"([^"]*StudioMCP\.exe)"/)[1], [], { stdio: ["pipe", "pipe", "ignore"] });
let buf = "", next = 1; const pending = new Map();
child.stdout.on("data", (d) => { buf += d; let i; while ((i = buf.indexOf("\n")) >= 0) { const l = buf.slice(0, i); buf = buf.slice(i + 1); try { const m = JSON.parse(l); if (pending.has(m.id)) { pending.get(m.id)(m); pending.delete(m.id); } } catch {} } });
const send = (method, params) => new Promise((r) => { const id = next++; pending.set(id, r); child.stdin.write(JSON.stringify({ jsonrpc: "2.0", id, method, params }) + "\n"); });
const text = (r) => (r.result?.content || []).map((c) => c.text || "").join("") || JSON.stringify(r.error || "");
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const json = (s) => { if (!s.includes("{")) throw new Error(s); return JSON.parse(s.slice(s.indexOf("{"))); };
let studio_id;
const call = async (name, args) => text(await send("tools/call", { name, arguments: { studio_id, ...args } }));
const lua = (code) => call("execute_luau", { datamodel_type: "Edit", code });

const folders = ["people", "map"].map((f) => path.join(__dirname, "..", "art", "export", f)).filter((f) => fs.existsSync(f));
const fbx = (name) => folders.map((f) => path.join(f, name + ".fbx")).find((f) => fs.existsSync(f)) || (() => { throw new Error("no export of " + name); })();
// what one bumps into keeps its real shape; the other map models are never touched, so a box is enough
const SOLID = ["raider_tents", "log_fort", "rock_towers", "troll_tents", "volcano_throne", "jungle_ruin", "frozen_bowl", "market_stall", "egg_house"];
const shape = (name) => SOLID.includes(name) ? "PreciseConvexDecomposition" : known[name].map ? "Box" : null;

async function upload(name, userId) {
	const file = fbx(name);
	const print = crypto.createHash("sha1").update(fs.readFileSync(file)).digest("hex");
	const info = JSON.parse(fs.readFileSync(file.replace(/fbx$/, "json"), "utf8"));
	const request = JSON.stringify({ assetType: "Model", displayName: `Clone Army ${name}`, description: name, creationContext: { creator: { userId } } });
	let op = json(await call("open_cloud_invoke", { endpoint: "/assets/v1/assets", method: "POST", scopes: ["asset:read", "asset:write"], body: JSON.stringify({ request }), files: [{ name: "fileContent", path: file, contentType: "model/fbx" }] }));
	for (let i = 0; i < 30 && op.path && !op.done; i++) {
		await sleep(2000);
		op = json(await call("open_cloud_invoke", { endpoint: "/assets/v1/" + op.path, method: "GET", scopes: ["asset:read"] }));
	}
	if (!op.response) throw new Error(name + ": " + JSON.stringify(op).slice(0, 300));
	known[name] = { ...info, map: path.basename(path.dirname(file)) === "map" || undefined, id: op.response.assetId, print };
	fs.writeFileSync(book, JSON.stringify(known, null, "\t") + "\n");
	console.log("uploaded " + name);
}

const place = (name, info) => `local import = game.ServerStorage:FindFirstChild("Import_${name}")
if not import then return "${name}: not inserted" end
local mesh = import:FindFirstChildWhichIsA("MeshPart", true):Clone()
import:Destroy()
for _, each in mesh:GetDescendants() do if not each:IsA("Bone") then each:Destroy() end end
${shape(name) ? `mesh = game:GetService("AssetService"):CreateMeshPartAsync(Content.fromUri(mesh.MeshId), { CollisionFidelity = Enum.CollisionFidelity.${shape(name)} }) -- setting it later does nothing` : ""}
local size = Vector3.new(${info.size.join(",")})
if (mesh.Size - size).Magnitude > 0.1 then return "${name}: size " .. tostring(mesh.Size) .. " instead of " .. tostring(size) end
mesh.Name, mesh.Color, mesh.Material, mesh.CFrame = "${name}", Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, CFrame.identity
mesh.Anchored, mesh.CanCollide, mesh.CanQuery, mesh.CanTouch, mesh.Massless = true, false, false, false, true
mesh:SetAttribute("Middle", Vector3.new(${info.middle.join(",")}))
mesh:SetAttribute("Scale", ${info.scale || 1})
local folder = game.ReplicatedStorage:FindFirstChild("PeopleModels") or Instance.new("Folder")
folder.Name, folder.Parent = "PeopleModels", game.ReplicatedStorage
local old = folder:FindFirstChild("${name}")
if old then old:Destroy() end
mesh.Parent = folder
return "ok"`;

// a few at a time, so neither Studio nor the upload service is flooded
async function each(list, work) {
	const queue = [...list]; let bad = 0;
	await Promise.all([1, 2, 3, 4, 5].map(async () => {
		while (queue.length) { const one = queue.shift(); try { await work(one); } catch (e) { bad++; console.log("FAILED " + one + ": " + e.message); } }
	}));
	return bad;
}

(async () => {
	await send("initialize", { protocolVersion: "2024-11-05", capabilities: {}, clientInfo: { name: "cli", version: "1" } });
	child.stdin.write(JSON.stringify({ jsonrpc: "2.0", method: "notifications/initialized", params: {} }) + "\n");
	for (let i = 0; i < 30 && !studio_id; i++) {
		try { studio_id = JSON.parse(text(await send("tools/call", { name: "list_roblox_studios", arguments: {} }))).studios.find((s) => s.mode === "Edit" && s.placeId === 109896577977666)?.id; } catch {}
		if (!studio_id) await sleep(700);
	}
	if (!studio_id) throw new Error("Grow a Clone Army is not open in Edit mode");
	const [fromDisk, ...only] = process.argv.slice(2);
	let names = Object.keys(known), bad = 0;
	if (fromDisk) {
		names = only.length ? only : folders.flatMap((f) => fs.readdirSync(f)).filter((f) => f.endsWith(".fbx")).map((f) => f.slice(0, -4));
		const fresh = names.filter((n) => known[n]?.print !== crypto.createHash("sha1").update(fs.readFileSync(fbx(n))).digest("hex"));
		const userId = (await lua('return tostring(game:GetService("StudioService"):GetUserId())')).match(/\d+/)[0];
		bad += await each(fresh, (n) => upload(n, userId));
	}
	let put = 0;
	bad += await each(names.filter((n) => known[n]), async (n) => {
		await call("insert_asset", { assetId: String(known[n].id), assetName: "Import_" + n, assetType: "Model", parentPath: "game.ServerStorage" });
		const answer = await lua(place(n, known[n]));
		if (!answer.includes("ok")) throw new Error(answer);
		put++;
	});
	console.log(`${put} models in ReplicatedStorage.PeopleModels, ${bad} problems`);
	child.kill(); process.exit(bad ? 1 : 0);
})().catch((e) => { console.error(e.message); child.kill(); process.exit(1); });
