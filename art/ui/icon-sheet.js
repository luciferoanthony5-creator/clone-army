// Puts the UI icons into one sheet, art/ui/icons.png, that the game shows and tints: white, with a
// see-through black edge baked in, which turns into a darker shade of whatever lies behind it. The
// list in src/client/Theme.luau has the same order: add new icons at the end.
//   node art/ui/icon-sheet.js   (needs Chrome or Edge, and Python with Pillow)
const fs = require("fs"), path = require("path"), os = require("os");
const { execFileSync } = require("child_process");
const maker = path.join(os.homedir(), ".claude", "skills", "roblox-ui", "scripts", "icons.js");
const CELL = 128, ACROSS = 8;
const svg = (inner, box = "0 0 64 64") => `<svg viewBox="${box}" fill="#fff" stroke-linecap="round" stroke-linejoin="round">${inner}</svg>`;
const line = (d, width) => `<path d="${d}" fill="none" stroke="#fff" stroke-width="${width}"/>`;
const turned = (inner, count, extra = "") => Array.from({ length: count }, (_, i) => `<g transform="rotate(${i * 360 / count} 32 32)" ${extra}>${inner}</g>`).join("");
const sword = `<path d="M32 -4L38 4V41H26V4z"/><rect x="17" y="41" width="30" height="7" rx="3"/><rect x="28.500" y="47" width="7" height="12" rx="3"/><circle cx="32" cy="62" r="5"/>`;
// Our own, drawn thick so that they read on a phone; the names without a drawing come from icons/.
const OWN = {
	speaker: svg(`<path d="M3 9.2H7L12.2 4.8V19.2L7 14.800H3z"/>` + line("M15.800 9a4.400 4.400 0 0 1 0 6M18.600 6.200a8.400 8.400 0 0 1 0 11.600", 2.6), "0 0 24 24"),
	close: svg(line("M6 6L18 18M18 6L6 18", 4.4), "0 0 24 24"),
	slash: svg(`<path d="M14 58C14 38 30 14 58 5C58 25 42 49 14 58z"/><path d="M7 38C8 25 17 14 30 9C30 21 21 33 7 38z"/>`),
	slashes: svg(`<mask id="hub"><rect width="64" height="64" fill="#fff"/><circle cx="32" cy="32" r="5.500" fill="#000"/></mask><g mask="url(#hub)"><circle cx="32" cy="32" r="13"/>${turned(`<path d="M22 27C20 14 28 4 44 2C38 9 38 17 42 26z"/>`, 6)}</g>`),
	dash: svg(`<path d="M27 8H43C44 18 45 27 47 30C53 33 61 35 61 43V46H27z"/><rect x="27" y="50" width="35" height="7" rx="3"/>` + line("M6 18H18M3 32H18M9 46H18", 7)),
	crown: svg(`<path d="M10 45L6 21L20 31L32 12L44 31L58 21L54 45z"/><rect x="9" y="49" width="46" height="9" rx="3"/><circle cx="6" cy="18" r="5"/><circle cx="32" cy="9" r="5.500"/><circle cx="58" cy="18" r="5"/>`),
	follow: svg(`<rect x="10" y="4" width="8" height="57" rx="4"/><path d="M21 9C33 3 42 17 58 9V37C43 45 33 30 21 37z"/>`),
	charge: svg(`<mask id="under" maskUnits="userSpaceOnUse" x="-20" y="-20" width="104" height="104"><rect x="-20" y="-20" width="104" height="104" fill="#fff"/><g transform="rotate(45 32 32)" fill="#000" stroke="#000" stroke-width="7">${sword}</g></mask><g mask="url(#under)"><g transform="rotate(-45 32 32)">${sword}</g></g><g transform="rotate(45 32 32)">${sword}</g>`, "0 0 64 64"),
	retreat: svg(`<circle cx="42" cy="9" r="7.500"/>` + line("M36 23L29 39", 11) + line("M36 22L47 31L57 26M34 22L21 23L15 33M29 39L42 45L39 59M29 39L21 50L7 49", 7.5)),
	locked: svg(`<mask id="key"><rect width="64" height="64" fill="#fff"/><circle cx="32" cy="41" r="5" fill="#000"/><rect x="29.500" y="42" width="5" height="10" fill="#000"/></mask><rect x="10" y="27" width="44" height="33" rx="7" mask="url(#key)"/>` + line("M19 27V19a13 13 0 0 1 26 0V27", 7.5)),
	star: svg(`<path d="M32 5L40 23L60 25L45 38L49.500 58L32 47.500L14.500 58L19 38L4 25L24 23z" stroke="#fff" stroke-width="4"/>`),
	heart: svg(`<path d="M32 58C6 40 2 25 8 15C15 5 28 7 32 18C36 7 49 5 56 15C62 25 58 40 32 58z"/>`),
};
const ICONS = [
	"coins", "army", "charge", "follow", "retreat", "brawler", "archer", "tank", "work", "locked", "speaker", "close",
	"slash", "slashes", "slam", "fist", "meteor", "swirl", "dash", "crown",
	"box", "bubbles", "candy", "drum", "eclipse", "wave", "flask", "star", "heart",
];
const cells = ICONS.map((icon, i) => `<div style="left:${(i % ACROSS) * CELL}px;top:${Math.floor(i / ACROSS) * CELL}px">${OWN[icon] || `<img src="icons/${icon}.png">`}</div>`);
const page = path.join(__dirname, ".sheet.html"), out = path.join(__dirname, "icons.png");
fs.writeFileSync(page, `<style>body{margin:0;zoom:2}div{position:absolute;width:104px;height:104px;padding:12px}img,svg{width:104px;height:104px;filter:brightness(0) invert(1);overflow:visible}</style>${cells.join("")}`);
execFileSync("node", [maker, "shot", page, out, "2048", "1024"]);
fs.rmSync(page);
execFileSync("python", ["-c", `
import sys
from PIL import Image, ImageFilter, ImageChops
p = sys.argv[1]
white = Image.open(p).convert("RGBA").getchannel("A")
wide = white.filter(ImageFilter.GaussianBlur(7)).point(lambda v: max(0, min(255, (v - 14) * 9)))  # grown, with round corners
edge = wide.point(lambda v: int(v * 0.66))
alpha = ImageChops.lighter(white, edge)
grey = Image.new("L", white.size)
grey.putdata([255 * w // a if a else 0 for w, a in zip(white.getdata(), alpha.getdata())])
grey = ImageChops.lighter(grey, wide.point(lambda v: 0))
sheet = Image.merge("RGBA", (grey, grey, grey, alpha)).resize((1024, 512), Image.LANCZOS)
sheet.save(p)
show = Image.new("RGBA", sheet.size)
cols = [(239, 84, 158), (232, 60, 66), (38, 170, 160), (238, 170, 50), (52, 120, 220), (90, 180, 80)]
for i in range(32): show.paste((*cols[i % 6], 255), (i % 8 * 128, i // 8 * 128, i % 8 * 128 + 128, i // 8 * 128 + 128))
show.alpha_composite(sheet); show.convert("RGB").save(sys.argv[2])`, out, path.join(__dirname, "..", "..", "options", "battle-screen", "icons-on-colour.png")]);
console.log(ICONS.length + " icons");
