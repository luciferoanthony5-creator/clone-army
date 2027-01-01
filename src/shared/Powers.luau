--!strict
-- The player classes ("styles" in the code and in saves), their moves, and the finishing moves: every
-- number and name.
-- Damage is a multiple of the player's sword damage, so the sword upgrade helps every class.
local rgb = Color3.fromRGB

local Powers = {}

-- The five player classes, each with the weapon it is bought by. Nobody starts with one: a beaten camp (Journey.luau)
-- puts it in the shop, and `price` coins buy it.
-- What each carries is in Gear.luau. attack: the plain hit (range in studs).
-- far: it shoots, so it has no row of linked hits. armour: the share of all damage it takes.
Powers.Styles = {
	Sword = {
		order = 1,
		name = "Swordsman",
		weapon = "Long Sword",
		price = 100, -- two or three of the first camps
		line = "Fast linked cuts",
		icon = "slash",
		hot = rgb(255, 214, 236),
		glow = rgb(255, 110, 180),
		attack = { mult = 1, range = 11, cooldown = 0.42 },
		moves = { "DashCut", "CutStorm" },
	},
	Archer = {
		order = 2,
		name = "Archer",
		weapon = "Long Bow",
		price = 250,
		line = "Quick arrows from far away",
		icon = "archer",
		far = true,
		hot = rgb(236, 255, 190),
		glow = rgb(70, 190, 90),
		attack = { mult = 0.8, range = 44, cooldown = 0.45 },
		moves = { "PowerShot", "ArrowRain" },
	},
	Giant = {
		order = 3,
		name = "Giant",
		weapon = "Giant Strength",
		price = 500,
		line = "Slow. Hits make you grow!",
		icon = "fist",
		tall = 1.25, -- already before it grows
		hot = rgb(255, 226, 120),
		glow = rgb(255, 146, 50),
		attack = { mult = 1.9, range = 13, cooldown = 0.7 },
		moves = { "Stomp", "BigFist" },
	},
	Tank = {
		order = 4,
		name = "Tank",
		weapon = "War Hammer",
		price = 1200,
		line = "Takes a third less damage",
		icon = "tank",
		armour = 0.67,
		hot = rgb(255, 240, 170),
		glow = rgb(96, 140, 190),
		attack = { mult = 1.2, range = 11, cooldown = 0.55 },
		moves = { "ShieldBash", "IronWall" },
	},
	Wizard = {
		order = 5,
		name = "Wizard",
		weapon = "Magic Staff",
		price = 3000,
		line = "Strong magic on many at once",
		icon = "star",
		far = true,
		hot = rgb(226, 246, 255),
		glow = rgb(150, 110, 255),
		attack = { mult = 0.85, range = 48, cooldown = 0.5 },
		moves = { "StarDrop", "MagicRing" },
	},
} :: { [string]: any }

-- shape: "through" back and forth through one guard, "self" round the player, "front" a circle ahead,
-- "aim" a circle where the player points, "line" everything on a line ahead. It strikes `times` times, `every` seconds, after `delay`.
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
		launch = 32,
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
		ahead = 9,
		launch = 24,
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
		launch = 30,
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
	PowerShot = {
		name = "Power shot",
		icon = "meteor",
		cooldown = 3,
		mult = 2.6,
		shape = "line", -- one arrow that flies through all of them
		long = 60,
		radius = 4,
		push = 6,
		delay = 0.35,
		colors = { rgb(190, 240, 90), rgb(60, 160, 40) },
		pattern = "stripes",
	},
	ArrowRain = {
		name = "Arrow rain",
		icon = "archer",
		cooldown = 6,
		mult = 0.8,
		shape = "aim",
		reach = 52,
		radius = 15,
		times = 6,
		every = 0.25,
		delay = 0.6,
		colors = { rgb(90, 226, 170), rgb(16, 132, 104) },
		pattern = "dots",
	},
	ShieldBash = {
		name = "Shield bash",
		icon = "wave",
		cooldown = 3,
		mult = 2.4,
		shape = "front",
		ahead = 8,
		radius = 10,
		push = 14,
		launch = 22,
		delay = 0.22,
		colors = { rgb(150, 190, 235), rgb(52, 92, 160) },
		pattern = "burst",
	},
	IronWall = {
		name = "Iron wall",
		icon = "crown",
		cooldown = 9,
		mult = 1.6,
		shape = "self",
		radius = 16,
		push = 8,
		delay = 0.4,
		wall = 4, -- seconds in which almost nothing gets through to the player
		through = 0.25,
		colors = { rgb(255, 220, 110), rgb(196, 124, 20) },
		pattern = "hatch",
	},
} :: { [string]: any }

-- Plain hits with a weapon or a fist are linked: each starts where the last one ended, and the last
-- of the row hits harder and throws its target. `rest` keeps the damage a second as it was.
Powers.Combo = {
	hits = 4,
	keep = 0.75, -- seconds after the waiting time in which the next hit still belongs to the row
	last = 1.6, -- how much harder the last one hits
	rest = 1.67, -- and how much longer the wait after it is
	land = 0.2, -- until the last one lands: the body winds up first
	push = 9, -- studs a guard flies
	stun = 0.6, -- seconds it then needs to get up
	throw = 62, -- the speed at which a player is thrown
}

-- Plain hits of a special kind. mult: times the damage of a plain hit. reach: times its range.
-- wait: times its waiting time. launch: the speed at which it throws a guard up. narrow: how straight
-- ahead the target must be (a cosine). radius: it hits all round.
-- up, stab: the fourth of a row while walking back or forward. heavy: the button was held.
-- dash, leap: out of a dash or a run. slam: from high up. spike: the fourth in the air.
Powers.Hits = {
	up = { mult = 1.4, reach = 1.1, launch = 50, wait = 1.3 },
	stab = { mult = 1.7, reach = 1.6, narrow = 0.8, push = 14, wait = 1.67 },
	heavy = { mult = 2.6, reach = 1.25, launch = 46, wait = 1.2 },
	dash = { mult = 1.3, reach = 1.3, push = 5, wait = 1.2 },
	leap = { mult = 1.5, reach = 1.25, push = 7, wait = 1.6 },
	slam = { mult = 1.7, radius = 11, launch = 26, wait = 1.6 },
	air = { mult = 1, reach = 1.2, wait = 1 },
	spike = { mult = 1.8, reach = 1.2, spike = true, wait = 1.67 },
} :: { [string]: any }
Powers.Heavy = { hold = 0.28, full = 0.72 } -- seconds until a held button gathers, and until it is full

-- The air. Guards fall slower than players, so there is time to follow them.
Powers.Air = {
	gravity = 70,
	lift = 21, -- the speed a hit in the air gives both: each one ends a little higher than the last
	spike = -95,
	bounce = 34, -- off the ground after a spike, once
	hurl = 24, -- studs a Giant throws the one it grabs at the end of a row in the air
	hurlMult = 1.3,
	most = 8, -- hits on one guard before it can no longer be kept up
	rise = 0.35, -- seconds a guard needs to get up
	reach = 9, -- how much higher or lower than the player a blade still meets
	rivals = 3, -- throws a player takes in a row before they break free
	free = 2.5, -- and for how long they cannot be thrown then
	jump = 50, -- the second jump; one until the next landing (owner, 2026-12-31)
	energy = 16,
	kick = 40, -- off a wall
}

-- A slow class lifts harder, or whoever it keeps up would be back on the ground before its next hit.
function Powers.airLift(cooldown: number): number
	return math.max(Powers.Air.lift, Powers.Air.gravity * cooldown * 0.53)
end

-- Defence. perfect, dodge: seconds after the key in which a blow is turned away altogether.
Powers.Guard = {
	back = 2, -- an arrow turned back hits the archer this many times as hard
	perfect = 0.25,
	again = 0.6, -- a block sooner than this after the last one is never perfect
	keeps = 0.7, -- the share of the damage a block takes away
	marks = 0.5, -- and of a boss's big move
	holds = 0.6, -- blocked damage, as a share of the full health, until the guard breaks
	broken = 1.8,
	refill = 0.25, -- of it each second
	dodge = 0.3,
	stun = 1.3,
	counter = 1.8, -- the next hit after a perfect block or dodge
	counterFor = 2.5,
}
Powers.Crit = { chance = 0.1, mult = 1.6 } -- never against players
Powers.Streak = { keep = 3, most = 50, gain = 0.5 } -- a long row of hits charges the finishing move faster
Powers.Broken = { parts = 4, seconds = 1.6, mult = 1.25 } -- a boss loses a part of its bar and reels
Powers.Crash = 0.3 -- of the hit again, for a guard thrown against a wall or another guard

-- Bare hands, for every class: the weapon hangs on the back meanwhile. Weaker than any weapon, so they are
-- a choice and never the best one.
Powers.Fists = { mult = 0.8, range = 11, cooldown = 0.42 }

-- What a player has in the hands. The weapon hangs on the back unless it is "weapon". "empty": nothing at all, and
-- nothing to hit with (owner, 2027-01-01).
export type Hand = "weapon" | "fists" | "empty"

-- The plain hit of a player, and the class whose way of hitting it has: fists hit as the Giant's do.
function Powers.plain(style: string, hand: Hand): (any, string)
	if hand ~= "weapon" and style ~= "Giant" then
		return Powers.Fists, "Giant"
	end
	return Powers.Styles[style].attack, style
end

-- Dashes and the moves on Q and E use it up; plain hits, blocks and finishing moves do not.
-- It fills up again all the time, also in a fight.
Powers.Energy = { most = 100, refill = 10, moves = { 15, 25 } } -- moves: the first and the second

Powers.Dash = {
	name = "Dash",
	icon = "dash",
	cooldown = 0.3, -- its energy is what limits it
	energy = 16,
	speed = 105,
	seconds = 0.2,
	glide = 0.4, -- in the air it lasts longer and slows down on the way
	glideSpeed = 92,
	glideEnd = 38,
	colors = { rgb(95, 230, 224), rgb(12, 148, 184) },
	pattern = "stripes",
}

-- Mastery of each class's weapon grows with every blow of it that lands; fists teach nothing. Nobody loses a
-- move by it: an older save keeps those of its classes (Rules.startMastery).
-- hits: how many each level takes, in all. second: the level that opens the move on E. cheap: the level from
-- which both moves cost only `share` of their energy.
Powers.Mastery = { hits = { 0, 12, 35, 110, 260 }, second = 3, cheap = 5, share = 0.67 }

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
Powers.Ult = { mult = 10, radius = 42, ahead = 16, least = 13, windup = 2.2, length = 3.3 }
Powers.Ults = {
	SkyCut = {
		order = 1,
		name = "Sky Cut",
		line = "One cut across the whole sky",
		icon = "slashes",
		style = "Sword", -- comes with that class
		rarity = "Uncommon",
	},
	ArrowStorm = {
		order = 2,
		name = "Arrow Storm",
		line = "A cloud of arrows, all at once",
		icon = "archer",
		style = "Archer",
		rarity = "Uncommon",
	},
	GiantYou = {
		order = 3,
		name = "Giant You",
		line = "As tall as a castle. One stomp",
		icon = "slam",
		style = "Giant",
		rarity = "Uncommon",
	},
	ShieldFall = {
		order = 4,
		name = "Shield Fall",
		line = "A shield as big as a house",
		icon = "tank",
		style = "Tank",
		rarity = "Uncommon",
	},
	StarFall = {
		order = 5,
		name = "Star Fall",
		line = "The sky falls on everyone",
		icon = "star",
		style = "Wizard",
		rarity = "Uncommon",
	},
	BlackSun = {
		order = 6,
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
		colors = { rgb(196, 202, 214), rgb(118, 126, 146) },
		pattern = "dots",
	},
	Uncommon = {
		order = 2,
		colors = { rgb(140, 222, 255), rgb(44, 138, 236) },
		pattern = "stripes",
	},
	Rare = {
		order = 3,
		colors = { rgb(255, 224, 92), rgb(240, 138, 16) },
		pattern = "hatch",
	},
	Mythic = {
		order = 4,
		colors = { rgb(204, 120, 255), rgb(92, 22, 190) },
		pattern = "burst",
	},
} :: { [string]: any }

return Powers
