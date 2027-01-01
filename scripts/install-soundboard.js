// Puts the sound board (scripts/soundboard.luau) into Roblox Studio's plugins folder.
// Studio reads that folder when it starts, so restart Studio afterwards.
const fs = require("fs"), path = require("path");
const dir = path.join(process.env.LOCALAPPDATA, "Roblox", "Plugins");
fs.mkdirSync(dir, { recursive: true });
const to = path.join(dir, "CloneArmySoundBoard.lua");
fs.copyFileSync(path.join(__dirname, "soundboard.luau"), to);
console.log(`installed: ${to}\nRestart Studio, then: Plugins tab, Sound board`);
