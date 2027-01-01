// Mirror src/ into the open Studio place (Edit mode): src/shared -> ReplicatedStorage.Shared,
// src/server -> ServerScriptService.Server, src/client -> StarterPlayerScripts.Client.
// It refuses any place that is not marked as Clone Army, so it cannot overwrite another game.
//   node scripts/studio-sync.js              code only; the map is left alone
//   node scripts/studio-sync.js --new-place  first time in an empty place: marks it, builds the map
//   node scripts/studio-sync.js --new-machines  swaps only the clone machines for the current design
//   node scripts/studio-sync.js --new-camps  rebuilds only the camps where they stand
//   node scripts/studio-sync.js --dress    puts the Blender models on the homes and trees (Decor.luau);
//                                          also needed after --new-machines and --rebuild-map
//   node scripts/studio-sync.js --docks    puts the Blender dock over the plain ones; after --rebuild-map
//   node scripts/studio-sync.js --town     builds only the town again; with --look --sculpt
//   node scripts/studio-sync.js --arena    builds only the arena and the ground under it again
//   node scripts/studio-sync.js --sculpt   puts the models of camps, plants and shops on the map (Sculpt.luau)
//   node scripts/studio-sync.js --look     crisp blocks and classic Roblox colours on the whole map
//                                          (Look.luau); needed after any of the ones that build
//   node scripts/studio-sync.js --rebuild-map  replaces workspace.Map (loses edits made in Studio)
const fs = require("fs"), path = require("path"), os = require("os");
const { execFileSync } = require("child_process");
const root = path.join(__dirname, "..", "src");
const mounts = [["shared", ["ReplicatedStorage"], "Shared"], ["server", ["ServerScriptService"], "Server"], ["client", ["StarterPlayer", "StarterPlayerScripts"], "Client"]];
const items = []; // {svc, path:[names], cls, src}
function walk(dir, svc, names) {
  const ents = fs.readdirSync(dir, { withFileTypes: true });
  const init = ents.find((e) => /^init(\.server|\.client)?\.luau$/.test(e.name));
  const cls = !init ? "Folder" : init.name.includes(".server") ? "Script" : init.name.includes(".client") ? "LocalScript" : "ModuleScript";
  items.push({ svc, names, cls, src: init ? fs.readFileSync(path.join(dir, init.name), "utf8") : null });
  for (const e of ents) {
    if (e === init) continue;
    const p = path.join(dir, e.name);
    if (e.isDirectory()) walk(p, svc, [...names, e.name]);
    else if (e.name.endsWith(".luau")) {
      const m = e.name.match(/^(.*?)(\.server|\.client)?\.luau$/);
      items.push({ svc, names: [...names, m[1]], cls: m[2] === ".server" ? "Script" : m[2] === ".client" ? "LocalScript" : "ModuleScript", src: fs.readFileSync(p, "utf8") });
    }
  }
}
for (const [d, svc, name] of mounts) walk(path.join(root, d), svc, [name]);
function lit(s) { let n = 0; while (s.includes("]" + "=".repeat(n) + "]")) n++; const eq = "=".repeat(n); return `[${eq}[\n${s}]${eq}]`; }
const head = `local function at(svc, names, cls)
	local p = game
	for _, s in svc do p = p:FindFirstChild(s) or game:GetService(s) end
	for i, n in names do
		local c = p:FindFirstChild(n)
		if i == #names then
			if c and c.ClassName ~= cls then c:Destroy() c = nil end
			if not c then c = Instance.new(cls) c.Name = n c.Parent = p end
		end
		p = c
	end
	return p
end
local n = 0
`;
const chunks = []; let cur = head; 
const reset = `for _, x in { game.ReplicatedStorage:FindFirstChild("Shared"), game.ServerScriptService:FindFirstChild("Server"), game.StarterPlayer.StarterPlayerScripts:FindFirstChild("Client") } do x:Destroy() end\n`;
cur += reset;
for (const it of items) {
  const line = `do local o = at(${JSON.stringify(it.svc).replace(/^\[/, "{").replace(/\]$/, "}")}, ${JSON.stringify(it.names).replace(/^\[/, "{").replace(/\]$/, "}")}, "${it.cls}")${it.src !== null ? ` o.Source = ${lit(it.src)}` : ""} n += 1 end\n`;
  if (cur.length + line.length > 90000 && cur !== head) { chunks.push(cur + "return n\n"); cur = head; }
  cur += line;
}
chunks.push(cur + "return n\n");
const fresh = process.argv.includes("--new-place");
const guard = fresh
  ? `for _, s in { game.ServerScriptService, game.ReplicatedStorage } do if #s:GetChildren() > 0 then return "REFUSED: this place already has a game in it" end end
if game.PlaceId ~= 0 and workspace:FindFirstChild("Plots") then return "REFUSED" end
workspace:SetAttribute("CloneArmy", true)
for _, n in { "Baseplate", "SpawnLocation" } do local o = workspace:FindFirstChild(n) if o then o:Destroy() end end
return 0`
  : `return if workspace:GetAttribute("CloneArmy") then 0 else "REFUSED: the open place is not Clone Army"`;
chunks.unshift(guard);
if (fresh || process.argv.includes("--rebuild-map")) chunks.push(`local copy = game.ServerScriptService.Server:Clone() copy.Parent = game.ServerStorage
local ok, err = pcall(function() require(copy.Valley).build() end) copy:Destroy()
return if ok then "map built" else err`);
for (const [flag, call] of [["--new-machines", "renewMachines"], ["--new-camps", "renewCamps"]]) if (process.argv.includes(flag)) chunks.push(`local copy = game.ServerScriptService.Server:Clone() copy.Parent = game.ServerStorage
local ok, err = pcall(function() require(copy.Valley).${call}(workspace.Map) end) copy:Destroy()
return if ok then "${call} done" else err`);
if (process.argv.includes("--dress")) chunks.push(`local copy = game.ServerScriptService.Server:Clone() copy.Parent = game.ServerStorage
local ok, answer = pcall(function() return require(copy.Decor).dress(workspace.Map) end) copy:Destroy()
return if not ok then answer elseif answer then "homes dressed: done" else "no HomeModels: run scripts/import-models.js first"`);
if (process.argv.includes("--arena")) chunks.push(`local copy = game.ServerScriptService.Server:Clone() copy.Parent = game.ServerStorage
local ok, answer = pcall(function() return require(copy.Valley).renewArena(workspace.Map) end) copy:Destroy()
return if ok then answer .. ": done" else answer`);
if (process.argv.includes("--town")) chunks.push(`local copy = game.ServerScriptService.Server:Clone() copy.Parent = game.ServerStorage
local ok, answer = pcall(function() return require(copy.Valley).renewTown(workspace.Map) end) copy:Destroy()
return if ok then answer .. ": done" else answer`);
if (process.argv.includes("--docks")) chunks.push(`local copy = game.ServerScriptService.Server:Clone() copy.Parent = game.ServerStorage
local ok, answer = pcall(function() return require(copy.Decor).docks(workspace.Map) end) copy:Destroy()
return if ok then answer .. " docks: done" else answer`);
// always last, so that nothing repaints the models
const sculpt = `local copy = game.ServerScriptService.Server:Clone() copy.Parent = game.ServerStorage
local ok, answer = pcall(function() return require(copy.Sculpt).apply(workspace.Map) end) copy:Destroy()
return if ok then answer .. ": done" else answer`;
if (process.argv.includes("--look")) chunks.push(`local copy = game.ServerScriptService.Server:Clone() copy.Parent = game.ServerStorage
local ok, answer = pcall(function() return require(copy.Look).apply(workspace.Map) end) copy:Destroy()
return if ok then answer .. ": done" else answer`);
if (process.argv.includes("--sculpt")) chunks.push(sculpt);
const bridge = path.join(__dirname, "studio-mcp.js");
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "studio-sync-"));
const run = (tool, args) => {
  const f = path.join(tmp, "args.json");
  fs.writeFileSync(f, JSON.stringify(args));
  return execFileSync("node", [bridge, "call", tool, f], { encoding: "utf8", stdio: ["ignore", "pipe", "ignore"] }).trim();
};
const studios = JSON.parse(run("list_roblox_studios", {})).studios;
if (!studios.length) throw new Error("No Studio connected; open the place and retry");
if (fresh && studios.length > 1) throw new Error("Close the other Studios before --new-place");
const studio_id = fresh ? studios[0].id : require("./studio-id.js")(run).id;
const good = /^\d+$|map built|done$/;
if (fresh) { // an empty place has no id yet, so the shared connection below cannot find it
  for (const [i, code] of chunks.entries()) {
    const r = run("execute_luau", { studio_id, datamodel_type: "Edit", code });
    console.log(`chunk ${i + 1}/${chunks.length}: ${r}`);
    if (!good.test(r)) process.exit(1);
  }
} else { // all pieces over one connection; it stops at the first one that is refused
  const f = path.join(tmp, "calls.json");
  fs.writeFileSync(f, JSON.stringify(chunks.map((code, i) => ({ tag: `chunk ${i + 1}/${chunks.length}`, tool: "execute_luau", args: { studio_id, datamodel_type: "Edit", code }, expect: good.source }))));
  execFileSync("node", [path.join(__dirname, "batch.js"), f], { stdio: "inherit" });
}
fs.rmSync(tmp, { recursive: true, force: true });
console.log(`synced ${items.length} instances`);
