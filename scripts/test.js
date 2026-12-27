// All rule checks, in Edit mode: node scripts/test.js [parts]
// Studio runs one script at a time, so the parts share one connection instead of competing for it.
const fs = require("fs"), path = require("path"), os = require("os");
const { execFileSync } = require("child_process");
const parts = Number(process.argv[2]) || 4;
const code = fs.readFileSync(path.join(__dirname, "test.luau"), "utf8");
const calls = Array.from({ length: parts }, (_, i) => ({ tag: `part ${i + 1}`, tool: "execute_luau", args: { datamodel_type: "Edit", code: code.replace("PART, PARTS = 1, 1", `PART, PARTS = ${i + 1}, ${parts}`) } }));
const file = path.join(fs.mkdtempSync(path.join(os.tmpdir(), "tests-")), "calls.json");
fs.writeFileSync(file, JSON.stringify(calls));
const lines = execFileSync("node", [path.join(__dirname, "batch.js"), file], { encoding: "utf8", timeout: 170000 }).trim().split("\n").map((l) => JSON.parse(l));
fs.rmSync(path.dirname(file), { recursive: true, force: true });
for (const l of lines) console.log(`${l.tag}: ${l.out}`);
process.exit(lines.length === parts && lines.every((l) => / 0 failed/.test(l.out)) ? 0 : 1);
