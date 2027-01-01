// Uploads art/export/home.fbx (made by art/export.py) to Roblox as a private Model, inserts it
// into the open place and turns it into ServerStorage.HomeModels (Decor.assemble).
// Usage: node scripts/import-models.js        then: node scripts/studio-sync.js --dress
//        node scripts/import-models.js <id>   to use a model that is uploaded already
//        node scripts/import-models.js beasts [id]   the bosses (art/beasts.py), which become
//        ReplicatedStorage.BeastModels: a folder for each, a mesh for each moving part
//        node scripts/import-models.js bosses [id]   the new bosses (art/models/bosses.py -- export art/export),
//        which take the place of the old ones of the same name in BeastModels
//        node scripts/import-models.js gear [id]   weapons, fists, staffs, hats (art/export_gear.py), which
//        become ReplicatedStorage.GearModels; Config.Fist is the only one still used
// Studio must be in Edit mode with this code synced, and the art folder approved for uploads in
// Studio: Assistant Settings -> MCP Permissions.
const fs = require("fs"), path = require("path"), os = require("os");
const { execFileSync } = require("child_process");
const folder = path.join(__dirname, "..", "art", "export");
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "models-"));
process.on("exit", () => fs.rmSync(tmp, { recursive: true, force: true }));
function run(tool, args) {
	const f = path.join(tmp, "a.json");
	fs.writeFileSync(f, JSON.stringify(args));
	return execFileSync("node", [path.join(__dirname, "studio-mcp.js"), "call", tool, f], { encoding: "utf8", stdio: ["ignore", "pipe", "ignore"], maxBuffer: 1 << 28 }).trim();
}
const kind = process.argv[2], bosses = kind === "bosses", beasts = kind === "beasts" || bosses, gear = kind === "gear", file = beasts || gear ? kind : "home";
const studio_id = require("./studio-id.js")(run).id;
const lua = (code) => run("execute_luau", { studio_id, datamodel_type: "Edit", code });
function upload() {
	const userId = lua('return tostring(game:GetService("StudioService"):GetUserId())').match(/\d+/)[0];
	const request = JSON.stringify({ assetType: "Model", displayName: `Clone Army ${file} models`, description: `${file} models`, creationContext: { creator: { userId } } });
	const answer = run("open_cloud_invoke", { studio_id, endpoint: "/assets/v1/assets", method: "POST", scopes: ["asset:read", "asset:write"], body: JSON.stringify({ request }), files: [{ name: "fileContent", path: path.join(folder, file + ".fbx"), contentType: "model/fbx" }] });
	if (!answer.includes("{")) { console.error("upload refused: " + answer); process.exit(1); }
	const json = (s) => JSON.parse(s.slice(s.indexOf("{")));
	let op = json(answer);
	for (let i = 0; i < 30 && op.path && !op.done; i++) {
		Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, 3000);
		op = json(run("open_cloud_invoke", { studio_id, endpoint: "/assets/v1/" + op.path, method: "GET", scopes: ["asset:read"] }));
	}
	if (!op.response) throw new Error("upload failed: " + JSON.stringify(op));
	return op.response.assetId;
}
const assetId = process.argv[beasts || gear ? 3 : 2] || upload();
console.log("model " + assetId);
run("insert_asset", { studio_id, assetId: String(assetId), assetName: "ImportHome", assetType: "Model", parentPath: "game.ServerStorage" });
const manifest = fs.readFileSync(path.join(folder, file + ".json"), "utf8");
if (beasts) console.log(lua(`local import = game.ServerStorage:FindFirstChild("ImportHome")
if not import then return "the model was not inserted" end
local manifest = game:GetService("HttpService"):JSONDecode([==[${manifest}]==])
local folder, count, problems = Instance.new("Folder"), 0, {}
folder.Name = "BeastModels"
for _, mesh in import:GetDescendants() do
	local info = mesh:IsA("MeshPart") and manifest[mesh.Name]
	if info then
		local own = folder:FindFirstChild(info.beast) or Instance.new("Folder")
		own.Name, own.Parent = info.beast, folder
		local size = Vector3.new(table.unpack(info.size))
		if (mesh.Size.Unit - size.Unit).Magnitude > 0.03 then table.insert(problems, mesh.Name .. " shape " .. tostring(mesh.Size)) end
		local piece = mesh:Clone()
		piece:ClearAllChildren()
		piece.Name, piece.Size, piece.Color = info.node, size, Color3.new(1, 1, 1)
		piece.CFrame = CFrame.new(table.unpack(info.center))
		piece.Material = if info.kind == "neon" then Enum.Material.Neon else Enum.Material.SmoothPlastic
		piece.Transparency = if info.kind == "jelly" then 0.38 else 0
		if ${bosses} then piece:SetAttribute("Sculpted", true) end
		piece.Anchored, piece.CanCollide, piece.CanQuery, piece.CanTouch = true, false, false, false
		piece.CastShadow = info.kind ~= "neon"
		piece.CollisionFidelity = Enum.CollisionFidelity.Box
		piece:SetAttribute("Kind", info.kind)
		piece:SetAttribute("Pivot", Vector3.new(table.unpack(info.pivot)))
		piece:SetAttribute("Parent", info.parent)
		piece.Parent = own
		manifest[mesh.Name] = nil
		count += 1
	end
end
for name in manifest do table.insert(problems, "missing " .. name) end
if #problems == 0 then
	local old = game.ReplicatedStorage:FindFirstChild("BeastModels")
	if old and ${bosses} then -- the bosses not in this file stay
		for _, own in old:GetChildren() do
			if not folder:FindFirstChild(own.Name) then own:Clone().Parent = folder end
		end
	end
	if old then old:Destroy() end
	folder.Parent = game.ReplicatedStorage
end
import:Destroy()
return count .. " pieces, " .. #problems .. " problems " .. table.concat(problems, " | ")`));
else console.log(lua(`local import = game.ServerStorage:FindFirstChild("ImportHome") or workspace:FindFirstChild("ImportHome")
if not import then return "the model was not inserted" end
local copy = game.ServerScriptService.Server:Clone() copy.Parent = game.ServerStorage
local manifest = game:GetService("HttpService"):JSONDecode([==[${manifest}]==])
local ok, answer = pcall(function() return require(copy.Decor).assemble(import, manifest, ${gear ? '"GearModels", game.ReplicatedStorage' : '"HomeModels", game.ServerStorage'}) end)
copy:Destroy() import:Destroy()
return answer`));
