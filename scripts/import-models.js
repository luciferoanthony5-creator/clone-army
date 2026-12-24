// Uploads art/export/home.fbx (made by art/export.py) to Roblox as a private Model, inserts it
// into the open place and turns it into ServerStorage.HomeModels (Decor.assemble).
// Usage: node scripts/import-models.js        then: node scripts/studio-sync.js --dress
//        node scripts/import-models.js <id>   to use a model that is uploaded already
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
const studio_id = require("./studio-id.js")(run).id;
const lua = (code) => run("execute_luau", { studio_id, datamodel_type: "Edit", code });
function upload() {
	const userId = lua('return tostring(game:GetService("StudioService"):GetUserId())').match(/\d+/)[0];
	const request = JSON.stringify({ assetType: "Model", displayName: "Clone Army home models", description: "Home models", creationContext: { creator: { userId } } });
	const answer = run("open_cloud_invoke", { studio_id, endpoint: "/assets/v1/assets", method: "POST", scopes: ["asset:read", "asset:write"], body: JSON.stringify({ request }), files: [{ name: "fileContent", path: path.join(folder, "home.fbx"), contentType: "model/fbx" }] });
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
const assetId = process.argv[2] || upload();
console.log("model " + assetId);
run("insert_asset", { studio_id, assetId: String(assetId), assetName: "ImportHome", assetType: "Model", parentPath: "game.ServerStorage" });
console.log(lua(`local import = game.ServerStorage:FindFirstChild("ImportHome") or workspace:FindFirstChild("ImportHome")
if not import then return "the model was not inserted" end
local copy = game.ServerScriptService.Server:Clone() copy.Parent = game.ServerStorage
local manifest = game:GetService("HttpService"):JSONDecode([==[${fs.readFileSync(path.join(folder, "home.json"), "utf8")}]==])
local ok, answer = pcall(function() return require(copy.Decor).assemble(import, manifest) end)
copy:Destroy() import:Destroy()
return answer`));
