// Shapes the screens are built from, that plain Roblox frames cannot make. Writes art/ui/shapes.png,
// 4 x 2 cells of 256 px: bow, coin, tail (white, to tint), clip / glow (white), pointer (white, to tint), star (white, to tint), blank.
//   node art/ui/shapes.js     then upload it with scripts/upload-image.js
const fs = require("fs"), path = require("path"), os = require("os"), { execFileSync } = require("child_process");
const K = 'stroke="#0c0a18" stroke-width="11" stroke-linejoin="round"';
const cells = [
	`<defs><linearGradient id="b" x2="0" y2="1"><stop stop-color="#ffe97a"/><stop offset="1" stop-color="#ff9d1c"/></linearGradient></defs>
	 <path ${K} fill="#e07a10" d="M112 150 L60 236 L96 226 L118 246 L132 160 Z M144 150 L196 236 L160 226 L138 246 L124 160 Z"/>
	 <path ${K} fill="url(#b)" d="M124 128 C96 50 28 28 16 72 C6 112 14 176 40 186 C76 196 108 160 124 128 Z M132 128 C160 50 228 28 240 72 C250 112 242 176 216 186 C180 196 148 160 132 128 Z"/>
	 <path fill="#c96a08" opacity=".55" d="M106 122 C86 84 50 78 44 100 C40 122 66 132 106 122 Z M150 122 C170 84 206 78 212 100 C216 122 190 132 150 122 Z"/>
	 <rect ${K} fill="url(#b)" x="100" y="96" width="56" height="66" rx="20"/><rect fill="#fff" opacity=".6" x="112" y="106" width="14" height="30" rx="7"/>`,
	`<circle ${K} fill="#e58a00" cx="128" cy="134" r="110"/><circle fill="#ffd23e" cx="128" cy="124" r="104"/><circle fill="#f5a81c" cx="128" cy="124" r="80"/><circle fill="#ffc72e" cx="128" cy="130" r="76"/>
	 <path fill="#fff3b0" stroke="#d98200" stroke-width="7" stroke-linejoin="round" d="M128 74 L144 110 L183 114 L154 140 L162 178 L128 158 L94 178 L102 140 L73 114 L112 110 Z"/>
	 <path fill="none" stroke="#fff" stroke-width="12" stroke-linecap="round" opacity=".8" d="M42 104 A92 92 0 0 1 88 44"/>`,
	`<path ${K} fill="#fff" d="M250 40 L8 40 L66 128 L8 216 L250 216 Z"/>`,
	`<path ${K} fill="#8d98ab" d="M36 132 h184 a16 16 0 0 1 16 16 v56 a16 16 0 0 1 -16 16 h-184 a16 16 0 0 1 -16 -16 v-56 a16 16 0 0 1 16 -16 Z"/>
	 <path ${K} fill="#c9d2e0" d="M78 140 C78 100 92 96 92 72 A36 36 0 0 1 164 72 C164 96 178 100 178 140 Z"/><circle ${K} fill="#5b6478" cx="128" cy="74" r="15"/><rect fill="#fff" opacity=".55" x="38" y="146" width="180" height="12" rx="6"/>`,
	`<defs><radialGradient id="g"><stop stop-color="#fff"/><stop offset=".35" stop-color="#fff" stop-opacity=".55"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient></defs><circle fill="url(#g)" cx="128" cy="128" r="126"/>`,
	`<path fill="#fff" d="M40 -10 L128 226 L216 -10 Z"/><path ${K} fill="none" d="M44 -10 L128 226 L212 -10"/>`,
	`<path stroke="#0c0a18" stroke-width="22" stroke-linejoin="round" fill="#fff" d="M128 26 L160 92 L232 102 L180 153 L193 226 L128 191 L63 226 L76 153 L24 102 L96 92 Z"/>`, "",
];
const html = `<body style="margin:0;width:1024px;height:512px;font-size:0">${cells.map((c, i) => `<svg style="position:absolute;left:${i % 4 * 256}px;top:${(i >> 2) * 256}px" width="256" height="256" viewBox="0 0 256 256">${c}</svg>`).join("")}`;
const page = path.join(os.tmpdir(), "shapes.html");
fs.writeFileSync(page, html);
execFileSync("node", [path.join(os.homedir(), ".claude/skills/roblox-ui/scripts/icons.js"), "shot", page, path.join(__dirname, "shapes.png"), "1024", "512"], { stdio: "inherit" });
