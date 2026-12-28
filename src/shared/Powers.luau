--!strict
-- Fighting styles, their moves, the finishing moves and the loot box: every number and name.
-- Damage is a multiple of the player's sword damage, so the sword upgrade helps every style.
local rgb = Color3.fromRGB

local Powers = {}

-- unlock: the camp level to beat first. attack: the plain hit (range in studs).
Powers.Styles = {
	Sword = {
		order = 1,
		name = "Sword Hero",
		line = "Fast and close",
		icon = "slash",
		unlock = 0,
		hot = rgb(255, 214, 236),
		glow = rgb(255, 110, 180),
		attack = { mult = 1, range = 11, cooldown = 0.42 },
		moves = { "DashCut", "CutStorm" },
	},
	Giant = {
		order = 2,
		name = "Giant",
		line = "Slow. Hits make you grow!",
		icon = "fist",
		unlock = 2,
		hot = rgb(255, 226, 120),
		glow = rgb(110, 214, 80),
		attack = { mult = 1.9, range = 13, cooldown = 0.7 },
		moves = { "Stomp", "BigFist" },
	},
	Wizard = {
		order = 3,
		name = "Star Wizard",
		line = "Fights from far away",
		icon = "star",
		unlock = 3,
		hot = rgb(226, 246, 255),
		glow = rgb(150, 110, 255),
		attack = { mult = 0.85, range = 48, cooldown = 0.5 },
		moves = { "StarDrop", "MagicRing" },
	},
} :: { [string]: any }

-- shape: "through" back and forth through one guard, "self" round the player, "front" a circle ahead,
-- "aim" a circle where the player points. It strikes `times` times, `every` seconds, after `delay`.
Powers.Moves = {
	DashCut = {
		name = "Dash cut",
		icon = "slash",
		cooldown = 3,
		mult = 0.4, -- for each pass
		shape = "through",
		reach = 38, -- to the guard it picks; with nobody there it is one dash ahead
		long = 28,
		radius = 7, -- round that guard, wherever it is by then
		out = 11, -- how far past the guard each pass goes
		turn = 165, -- degrees between one end and the next: almost straight back, so all cross the guard
		charge = 0.18,
		times = 6,
		every = 0.13, -- one after the other, so each one is seen and heard
		colors = { rgb(255, 143, 192), rgb(224, 36, 111) },
		pattern = "burst",
	},
	CutStorm = {
		name = "Cut storm",
		icon = "slashes",
		cooldown = 5,
		mult = 0.9,
		shape = "self",
		radius = 16,
		times = 5,
		every = 0.14,
		delay = 0.05,
		colors = { rgb(255, 122, 92), rgb(216, 30, 44) },
		pattern = "stripes",
	},
	Stomp = {
		name = "Stomp",
		icon = "slam",
		cooldown = 3,
		mult = 2.2,
		shape = "self",
		radius = 18,
		push = 5,
		delay = 0.45,
		colors = { rgb(142, 228, 106), rgb(36, 154, 60) },
		pattern = "burst",
	},
	BigFist = {
		name = "Big fist",
		icon = "fist",
		cooldown = 5,
		mult = 4,
		shape = "front",
		ahead = 14,
		radius = 12,
		delay = 0.6,
		colors = { rgb(255, 160, 90), rgb(201, 80, 26) },
		pattern = "dots",
	},
	StarDrop = {
		name = "Star drop",
		icon = "meteor",
		cooldown = 3,
		mult = 2.8,
		shape = "aim",
		reach = 58,
		radius = 12,
		delay = 0.6,
		colors = { rgb(108, 200, 255), rgb(31, 95, 230) },
		pattern = "dots",
	},
	MagicRing = {
		name = "Magic ring",
		icon = "swirl",
		cooldown = 6,
		mult = 0.75,
		shape = "aim",
		reach = 48,
		radius = 16,
		times = 7,
		every = 0.4,
		delay = 0.3,
		colors = { rgb(199, 155, 255), rgb(106, 43, 217) },
		pattern = "burst",
	},
} :: { [string]: any }

Powers.Dash = {
	name = "Dash",
	icon = "dash",
	cooldown = 1.5,
	speed = 105,
	seconds = 0.2,
	colors = { rgb(95, 230, 224), rgb(12, 148, 184) },
	pattern = "stripes",
}

-- Power fills the finishing move, 0 to 100, and never by waiting. Playing one camp through (fight,
-- beat it, carry its cage home) gives about half; a boss fight about a quarter.
Powers.Gain = {
	attack = 0.7, -- for each second of hitting, so slow and fast styles charge alike
	move = 1.5,
	guard = 0.4, -- beaten by the player or their clones
	boss = 8,
	camp = 10,
	cage = 12,
}
Powers.Grow = { hit = 0.12, fade = 0.06, hold = 4, size = 0.6, damage = 0.5 } -- the Giant's growing

-- Where pass number `index` of a dash cut ends, seen from the guard; 0 is where the player came from.
function Powers.passEnd(from: Vector3, index: number, out: number): Vector3
	local flat = Vector3.new(from.X, 0, from.Z)
	local way = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
	return CFrame.Angles(0, math.rad(Powers.Moves.DashCut.turn * index), 0) * (way * out)
end

-- Finishing moves all hit equally hard and wide: a rarer one is a better show, not a stronger one.
Powers.Ult = { mult = 10, radius = 42, ahead = 16, windup = 2.2, length = 3.3 }
Powers.Ults = {
	SkyCut = {
		order = 1,
		name = "Sky Cut",
		line = "One cut across the whole sky",
		icon = "slashes",
		style = "Sword", -- comes with that style; the others come out of boxes
		rarity = "Uncommon",
	},
	GiantYou = {
		order = 2,
		name = "Giant You",
		line = "As tall as a castle. One stomp",
		icon = "slam",
		style = "Giant",
		rarity = "Uncommon",
	},
	StarFall = {
		order = 3,
		name = "Star Fall",
		line = "The sky falls on everyone",
		icon = "star",
		style = "Wizard",
		rarity = "Uncommon",
	},
	BubblePop = {
		order = 4,
		name = "Bubble Pop",
		line = "Up they float... POP!",
		icon = "bubbles",
		rarity = "Common",
	},
	CandyCrash = {
		order = 5,
		name = "Candy Crash",
		line = "A giant pinata lands on them",
		icon = "candy",
		rarity = "Common",
	},
	ThunderDrum = {
		order = 6,
		name = "Thunder Drum",
		line = "Three beats, three bolts",
		icon = "drum",
		rarity = "Uncommon",
	},
	CloneWave = {
		order = 7,
		name = "Clone Wave",
		line = "A wave made of you",
		icon = "wave",
		rarity = "Rare",
	},
	BlackSun = {
		order = 8,
		name = "Black Sun",
		line = "It eats the light, then bursts",
		icon = "eclipse",
		rarity = "Mythic",
		windup = 4.8, -- the longest film: the build-up is the show
		length = 6.4,
	},
} :: { [string]: any }

-- Seconds until a finishing move hits, and until its film is over.
function Powers.ultTime(name: string): (number, number)
	local own = Powers.Ults[name]
	return own.windup or Powers.Ult.windup, own.length or Powers.Ult.length
end

Powers.Rarity = {
	Common = {
		order = 1,
		chance = 55,
		colors = { rgb(196, 202, 214), rgb(118, 126, 146) },
		pattern = "dots",
	},
	Uncommon = {
		order = 2,
		chance = 28,
		colors = { rgb(140, 222, 255), rgb(44, 138, 236) },
		pattern = "stripes",
	},
	Rare = {
		order = 3,
		chance = 13,
		colors = { rgb(255, 224, 92), rgb(240, 138, 16) },
		pattern = "hatch",
	},
	Mythic = {
		order = 4,
		chance = 4,
		colors = { rgb(204, 120, 255), rgb(92, 22, 190) },
		pattern = "burst",
	},
} :: { [string]: any }

-- Boxes cost coins, never Robux (owner, 2026-12-27). The shop shows the odds. A finishing move the
-- player already has gives some coins back, and every `sure`th box in a row without a new one
-- holds a new one for certain.
Powers.Box = { price = 400, back = 150, sure = 5 }

return Powers
