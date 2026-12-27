// Puts the UI icons into one white sheet, art/ui/icons.png, that the game shows and tints. The
// list in src/client/Theme.luau has the same order: add new icons at the end.
//   node art/ui/icon-sheet.js   (needs Chrome or Edge)
const fs = require("fs"), path = require("path"), os = require("os");
const { execFileSync } = require("child_process");
const maker = path.join(os.homedir(), ".claude", "skills", "roblox-ui", "scripts", "icons.js");
const CELL = 128, ACROSS = 8;
const svg = (inner) => `<svg viewBox="0 0 24 24">${inner}</svg>`;
const ICONS = [
	"coins", "army", "charge", "follow", "retreat", "brawler", "archer", "tank", "work", "locked",
	svg(`<path d="M3 9.2H7L12.2 4.8V19.2L7 14.8H3z" fill="#fff"/><path d="M15.8 9a4.4 4.4 0 0 1 0 6M18.6 6.2a8.4 8.4 0 0 1 0 11.6" fill="none" stroke="#fff" stroke-width="2.4" stroke-linecap="round"/>`), // speaker
	svg(`<path d="M6 6L18 18M18 6L6 18" stroke="#fff" stroke-width="4" stroke-linecap="round"/>`), // close
	"slash", "slashes", "slam", "fist", "meteor", "swirl", "dash", "crown",
	"box", "bubbles", "candy", "drum", "eclipse", "wave", "flask", "star",
];
const cells = ICONS.map((icon, i) => `<div style="left:${(i % ACROSS) * CELL}px;top:${Math.floor(i / ACROSS) * CELL}px">${icon.startsWith("<") ? icon : `<img src="icons/${icon}.png">`}</div>`);
const page = path.join(__dirname, ".sheet.html");
// Nearly clear white behind the icons: clear black would darken their edges when Roblox shrinks them.
fs.writeFileSync(page, `<style>body{margin:0;background:rgba(255,255,255,.004)}div{position:absolute;width:112px;height:112px;padding:8px}img,svg{width:112px;height:112px;filter:brightness(0) invert(1)}</style>${cells.join("")}`);
execFileSync("node", [maker, "shot", page, path.join(__dirname, "icons.png"), "1024", "512"]);
fs.rmSync(page);
console.log(ICONS.length + " icons");
