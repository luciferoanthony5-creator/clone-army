// Draws the UI mockups into options/: node art/ui/shots.js   (needs Chrome or Edge)
const fs = require("fs"), path = require("path"), os = require("os");
const { execFile } = require("child_process");
const maker = path.join(os.homedir(), ".claude", "skills", "roblox-ui", "scripts", "icons.js");
const html = fs.readFileSync(path.join(__dirname, "mockup.html"), "utf8");
const SHOTS = [["1-screen", "", 1280, 720], ["2-army", "army", 1280, 720], ["3-sound", "sound", 1280, 720], ["4-phone", "", 740, 360], ["5-phone-army", "army", 740, 360]];
for (const [name, open, width, height] of SHOTS) {
	const page = path.join(__dirname, `.${name}.html`); // beside the icons it shows
	fs.writeFileSync(page, html.replace("location.hash.slice(1)", JSON.stringify(open)));
	execFile("node", [maker, "shot", page, path.join(__dirname, "../../options", `ui-${name}.png`), String(width), String(height)], (error) => {
		fs.rmSync(page);
		console.log(name, error ? error.message : "ok");
	});
}
