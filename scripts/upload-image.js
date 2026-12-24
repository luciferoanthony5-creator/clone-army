// Uploads one picture to Roblox as an Image and prints its asset id.
// Usage: node scripts/upload-image.js <file.png> <display name>
// The place must be open in Studio, and the file's folder approved for uploads in
// Studio: Assistant Settings -> MCP Permissions. An uploaded image cannot be deleted again.
const fs = require("fs"), path = require("path"), os = require("os");
const { execFileSync } = require("child_process");
const [file, displayName] = process.argv.slice(2);
if (!file || !displayName) { console.error("usage: upload-image.js <file.png> <display name>"); process.exit(1); }
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "img-"));
function run(tool, args) {
	const f = path.join(tmp, "a.json");
	fs.writeFileSync(f, JSON.stringify(args));
	return execFileSync("node", [path.join(__dirname, "studio-mcp.js"), "call", tool, f], { encoding: "utf8", stdio: ["ignore", "pipe", "ignore"], maxBuffer: 1 << 28 }).trim();
}
const json = (s) => { if (!s.includes("{")) throw new Error(s); return JSON.parse(s.slice(s.indexOf("{"))); };
const studio_id = require("./studio-id.js")(run).id;
const userId = run("execute_luau", { studio_id, datamodel_type: "Edit", code: 'return tostring(game:GetService("StudioService"):GetUserId())' }).match(/\d+/)[0];
const request = JSON.stringify({ assetType: "Image", displayName, description: displayName, creationContext: { creator: { userId } } });
const answer = run("open_cloud_invoke", { studio_id, endpoint: "/assets/v1/assets", method: "POST", scopes: ["asset:read", "asset:write"], body: JSON.stringify({ request }), files: [{ name: "fileContent", path: path.resolve(file), contentType: "image/png" }] });
let op;
try { op = json(answer); } catch { console.error("upload refused: " + answer); process.exit(1); }
for (let i = 0; i < 15 && op.path && !op.done; i++) {
	Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, 3000);
	op = json(run("open_cloud_invoke", { studio_id, endpoint: "/assets/v1/" + op.path, method: "GET", scopes: ["asset:read"] }));
}
console.log(op.response ? `rbxassetid://${op.response.assetId} (${op.response.moderationResult?.moderationState})` : "not finished: " + JSON.stringify(op));
fs.rmSync(tmp, { recursive: true, force: true });
