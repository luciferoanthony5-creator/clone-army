--!strict
-- Every number a designer would want to change. Rules.luau turns these into prices and stats.
local Config = {}

Config.StartCoins = 60 -- exactly three clones

-- Clone types. Same income for all; type only decides how a clone fights.
Config.Kinds = {
	Brawler = {
		order = 1,
		price = 20,
		hp = 60,
		damage = 9,
		range = 5,
		rate = 0.9,
		speed = 21,
		row = 1,
		unlock = 0,
	},
	Archer = {
		order = 2,
		price = 60,
		hp = 40,
		damage = 12,
		range = 30,
		rate = 1.3,
		speed = 21,
		row = 2,
		unlock = 2,
	},
	Tank = {
		order = 3,
		price = 150,
		hp = 190,
		damage = 7,
		range = 5,
		rate = 1.1,
		speed = 20,
		row = 0,
		unlock = 3,
	},
}

-- A mutation is one number: it multiplies health, damage and income, never speed.
Config.Mutations = {
	Normal = { mult = 1, color = Color3.fromRGB(235, 235, 235) },
	Slimy = { mult = 1.5, color = Color3.fromRGB(110, 230, 90) },
	Golden = { mult = 2, color = Color3.fromRGB(255, 200, 50) },
	Frozen = { mult = 3, color = Color3.fromRGB(120, 215, 255) },
	Lava = { mult = 4, color = Color3.fromRGB(255, 95, 30) },
	Galaxy = { mult = 6, color = Color3.fromRGB(165, 90, 255) },
}

-- Camps by level. `pods` lists what the frozen pod can hold; the camp's sign shows which it is
-- before anyone fights for it, so nothing is a hidden roll.
Config.Camps = {
	{
		name = "Lookout",
		style = "WarCamp",
		guards = 3,
		hp = 45,
		damage = 5,
		clear = 40,
		kill = 4,
		pods = { "Normal", "Slimy" },
		kinds = { "Brawler" },
	},
	{
		name = "Outpost",
		style = "WarCamp",
		guards = 6,
		hp = 110,
		damage = 8,
		clear = 120,
		kill = 8,
		pods = { "Slimy", "Golden" },
		kinds = { "Brawler", "Archer" },
	},
	{
		name = "Barracks",
		style = "StoneFort",
		guards = 7,
		hp = 270,
		damage = 16,
		clear = 350,
		kill = 18,
		pods = { "Golden", "Frozen" },
		kinds = { "Archer", "Tank" },
	},
	{
		name = "Fortress",
		style = "StoneFort",
		guards = 9,
		hp = 450,
		damage = 21,
		clear = 1000,
		kill = 40,
		pods = { "Frozen", "Lava" },
		kinds = { "Brawler", "Archer", "Tank" },
	},
	{
		name = "Beast Crater",
		style = "CopyFactory",
		guards = 8,
		hp = 500,
		damage = 24,
		clear = 4000,
		kill = 80,
		pods = { "Galaxy" },
		kinds = { "Tank" },
		boss = { hp = 6500, damage = 60, scale = 2.6 },
	},
}

-- The beasts of the crater take turns. Big moves are marked on the ground before they land.
Config.Beasts = { "Old Kaboom", "King Gloop", "Wind-Up Rex" }
Config.BeastOrder = { "stomp", "breath", "stars" }
Config.BeastRest = 3.5 -- seconds of ordinary biting between big moves
Config.BeastMoves = {
	stomp = { windup = 1.3, radius = 24, damage = 70, toPlayer = 35 },
	breath = { windup = 1.4, radius = 50, wide = 0.5, damage = 90, toPlayer = 45 }, -- wide: half its angle
	stars = { windup = 1.7, radius = 8, count = 6, damage = 90, toPlayer = 45 },
}

Config.CampReset = 45 -- seconds after its pod is taken home, or after the clear if left behind
Config.CampAggro = 34
Config.CampLeash = 60
Config.Chasers = 3
Config.ChaserSpeed = 17
Config.GuardSpeed = 18

Config.Upgrades = {
	Army = {
		name = "Bigger army",
		price = 90,
		growth = 2.3,
		max = 6,
		values = { 4, 6, 8, 10, 12, 15, 18 },
	},
	Work = {
		name = "More workers",
		price = 70,
		growth = 2.2,
		max = 5,
		values = { 3, 5, 7, 9, 12, 15 },
	},
	Training = { name = "Stronger clones", price = 110, growth = 2, max = 10 },
	Sword = { name = "Better sword", price = 80, growth = 2, max = 10 },
}
Config.TrainingStep = 0.25
Config.IncomePerWorker = 1 -- coins each second, times the mutation

Config.WalkSpeed = 22
Config.CarrySpeed = 14
Config.SteepestWalk = 58 -- degrees; mountain sides are steeper, so the passes matter
Config.CarryHits = 3 -- hits before the pod is dropped
Config.DropSeconds = 15 -- a dropped pod can be grabbed again this long
Config.RecoverSeconds = 10 -- a knocked-out clone is back this soon

Config.Sword = { damage = 14, step = 7, range = 11, cooldown = 0.42 }
Config.FollowRange = 26 -- while following, clones fight whatever comes this close to you
Config.ChargeRange = 85

Config.Tick = 0.1

-- The island, in studs, seen from above with -Z up. Homes and easy camps are scattered over the
-- wide meadow outside; three rings of mountains, each with a few passes, guard harder land the
-- further in you go. Angles are degrees clockwise from -Z.
Config.HomeSize = 66
Config.IslandRadius = 850
Config.Homes = { -- each looks at the middle of the island
	{ x = -690, z = 60 },
	{ x = -480, z = 540 },
	{ x = 130, z = 690 },
	{ x = 600, z = 400 },
	{ x = 500, z = -500 },
	{ x = -360, z = -580 },
}
Config.Lands = {
	{ name = "Sunny Meadow", y = 8 },
	{ name = "Autumn Woods", y = 24 },
	{ name = "Red Canyon", y = 26 },
	{ name = "Frozen Peaks", y = 60 },
	{ name = "The Crater", y = 34 },
}
Config.Canyons = { { 332, 398 }, { 105, 168 }, { 220, 272 } } -- the rest of that ring is woods
Config.Walls = { -- outside in; passes are the angles where one can be crossed
	{ radius = 455, tall = 62, passes = { 5, 70, 140, 195, 245, 300 } },
	{ radius = 285, tall = 72, passes = { 35, 160, 272 } },
	{ radius = 148, tall = 60, passes = { 30, 140, 265 } },
}
Config.Places =
	{ -- every camp; `face` turns its open front (snow forts look along their ring, to a pass)
		{ level = 1, x = -560, z = -60 },
		{ level = 1, x = -360, z = 430 },
		{ level = 1, x = 230, z = 540 },
		{ level = 1, x = 500, z = 255 },
		{ level = 1, x = 560, z = -340 },
		{ level = 1, x = -230, z = -500 },
		{ level = 1, x = -640, z = 310 },
		{ level = 1, x = 370, z = 640 },
		{ level = 1, x = 705, z = -60 },
		{ level = 1, x = 90, z = -630 },
		{ level = 1, x = -600, z = -330 },
		{ level = 2, angle = 92, far = 372 },
		{ level = 2, angle = 50, far = 368 },
		{ level = 2, angle = 320, far = 372 },
		{ level = 2, angle = 288, far = 368 },
		{ level = 2, angle = 209, far = 370 },
		{ level = 2, angle = 180, far = 372 },
		{ level = 3, angle = 347, far = 370 },
		{ level = 3, angle = 20, far = 372 },
		{ level = 3, angle = 232, far = 370 },
		{ level = 3, angle = 120, far = 370 },
		{ level = 4, angle = 0, far = 216, face = 90 },
		{ level = 4, angle = 240, far = 216, face = 330 },
		{ level = 4, angle = 115, far = 216, face = 205 },
		{ level = 5, angle = 0, far = 0, face = 140 },
	} :: { any }
-- Between homes ("H1"), passes ("P" .. wall .. "-" .. pass) and camps (their number above).
Config.Roads = {
	{ "H1", 1 },
	{ "H1", 7 },
	{ "H2", 2 },
	{ "H2", 7 },
	{ "H3", 3 },
	{ "H3", 8 },
	{ "H4", 4 },
	{ "H4", 8 },
	{ "H4", 9 },
	{ "H5", 5 },
	{ "H5", 10 },
	{ "H6", 6 },
	{ "H6", 11 },
	{ 1, 11 },
	{ 6, 10 },
	{ 5, 9 },
	{ 1, "P1-6" },
	{ 1, "P1-5" },
	{ 2, "P1-5" },
	{ 2, "P1-4" },
	{ 3, "P1-4" },
	{ 3, "P1-3" },
	{ 4, "P1-3" },
	{ 9, "P1-2" },
	{ 5, "P1-2" },
	{ 6, "P1-1" },
	{ 10, "P1-1" },
	{ "P1-2", 12 },
	{ "P1-2", 13 },
	{ "P1-1", 18 },
	{ "P1-1", 19 },
	{ "P1-6", 14 },
	{ "P1-6", 15 },
	{ "P1-5", 20 },
	{ "P1-4", 16 },
	{ "P1-4", 17 },
	{ "P1-3", 21 },
	{ 13, 19 },
	{ 14, 18 },
	{ 12, 21 },
	{ 16, 20 },
	{ "P2-1", 13 },
	{ "P2-1", 19 },
	{ "P2-2", 17 },
	{ "P2-2", 21 },
	{ "P2-3", 15 },
	{ "P2-3", 20 },
	{ "P2-1", 22 },
	{ "P2-2", 24 },
	{ "P2-3", 23 },
	{ "P3-1", 22 },
	{ "P3-2", 24 },
	{ "P3-3", 23 },
	{ "P3-1", 25 },
	{ "P3-2", 25 },
	{ "P3-3", 25 },
} :: { { any } }

-- Picked by the owner on the sound board, except Swing, Hurt, Upgraded and No, which were never on it.
-- Each layer: { asset id, loudness (1 = normal), speed, delay, seconds to play or nil for all }.
-- Roblox's licensed libraries only.
Config.Sounds = {
	Clone = { { 9117848644, 1, 1, 0 } },
	Charge = { { 9042819203, 1, 1, 0 }, { 9114360647, 1, 1, 0.6 } },
	Follow = { { 9118113825, 0.5, 1, 0 } },
	Swing = { { 9126229280, 0.6, 1, 0 } },
	Hit = { { 9119746751, 0.9, 1, 0 } },
	Arrow = { { 9113163332, 0.4, 1, 0 } },
	KnockedOut = { { 9119198150, 0.7, 1, 0 } },
	Hurt = { { 9119747120, 0.9, 1, 0 } },
	Grab = { { 9114858605, 1, 1.2, 0, 1.2 }, { 9118113825, 0.9, 0.8, 0.4 } },
	Drop = { { 9119198140, 0.8, 1, 0 } },
	Cleared = { { 1842331985, 1, 1, 0 } },
	Opened = { { 9120801590, 0.8, 1, 0 }, { 9048764562, 1, 1, 0.3 } },
	Coins = { { 9120288772, 0.4, 2, 0, 0.1 }, { 9120288772, 0.4, 2.67, 0.08, 0.35 } },
	Upgraded = { { 9113157070, 0.7, 1, 0 }, { 9126073302, 0.7, 1, 0.2 } },
	No = { { 9119198150, 0.4, 1.5, 0 } },
	Click = { { "rbxasset://sounds/switch.wav", 0.3, 0.9, 0 } }, -- every button
} :: { [string]: { { any } } }
-- Measured with scripts/measure.luau: { where the recording is first heard in seconds, the volume
-- that makes them all equally loud }.
Config.SoundTrim = {
	[9048764562] = { 0.05, 0.71 },
	[9113849583] = { 0, 0.52 },
	[9117907161] = { 0.09, 0.59 },
	[9114618924] = { 0.09, 2.5 },
	[9114058995] = { 0.02, 2.5 },
	[9113760351] = { 0.02, 1.2 },
	[9120310476] = { 0, 0.89 },
	[1841221347] = { 0.07, 0.7 },
	[9117643235] = { 0.34, 1.22 },
	[9117849777] = { 0.28, 0.53 },
	[9039636406] = { 0.13, 0.52 },
	[9113421863] = { 0.13, 2.5 },
	[9126073302] = { 0.09, 2.05 },
	[9120801590] = { 0, 0.4 },
	[9120313118] = { 0, 1.02 },
	[9120288772] = { 0.09, 0.65 },
	[1846674862] = { 0, 0.46 },
	[1836039989] = { 0, 0.85 },
	[1836080007] = { 0.09, 0.85 },
	[1836712987] = { 0.47, 0.37 },
	[1838591168] = { 0, 0.63 },
	[1839431807] = { 0.68, 0.49 },
	[1839885864] = { 0.02, 0.42 },
	[1841134066] = { 0, 1.24 },
	[1841221346] = { 0, 0.41 },
	[1842130722] = { 0.11, 0.45 },
	[1842331985] = { 0.05, 0.93 },
	[1844278029] = { 0.09, 0.67 },
	[1845725180] = { 0.41, 0.99 },
	[1846883624] = { 0.05, 0.57 },
	[1846901578] = { 0.02, 0.71 },
	[1846942471] = { 0.02, 0.6 },
	[1847237409] = { 0.07, 0.55 },
	[1848132656] = { 0.11, 0.62 },
	[9042409054] = { 0.11, 0.83 },
	[9042819203] = { 0.02, 0.37 },
	[9043602056] = { 0.24, 0.74 },
	[9046171148] = { 0.19, 0.47 },
	[9113161406] = { 0, 0.31 },
	[9113161728] = { 0.02, 0.36 },
	[9113163332] = { 0.71, 0.6 },
	[9113166206] = { 0.88, 2.5 },
	[9113263444] = { 0, 0.37 },
	[9113263647] = { 0, 0.34 },
	[9113263649] = { 0, 0.37 },
	[9113263968] = { 0, 1.14 },
	[9113480915] = { 0.05, 0.73 },
	[9113480917] = { 0.09, 1.2 },
	[9113525391] = { 0.07, 0.62 },
	[9113849011] = { 0, 1.29 },
	[9113849435] = { 1.3, 2.5 },
	[9113849492] = { 0.11, 2.5 },
	[9113917088] = { 2.2, 0.99 },
	[9113917328] = { 2.09, 0.96 },
	[9114013719] = { 0.15, 1.5 },
	[9114349888] = { 0, 1.96 },
	[9114360486] = { 0.15, 2.5 },
	[9114360647] = { 0.22, 1.75 },
	[9114384420] = { 0, 2.28 },
	[9114590269] = { 0.26, 1.36 },
	[9114591515] = { 1.03, 0.27 },
	[9114592102] = { 0.71, 1.04 },
	[9114592510] = { 0.43, 1.78 },
	[9114858605] = { 0.22, 0.4 },
	[9114863539] = { 0.09, 1.18 },
	[9117261163] = { 0, 0.93 },
	[9117848644] = { 0.11, 0.53 },
	[9118113825] = { 0.07, 0.83 },
	[9118114086] = { 0.11, 0.68 },
	[9119072660] = { 0, 0.26 },
	[9119072674] = { 0, 0.42 },
	[9119198140] = { 0.09, 2.5 },
	[9119198150] = { 0.02, 2.5 },
	[9119577515] = { 0.19, 1.67 },
	[9119746751] = { 0, 0.39 },
	[9119747120] = { 0, 0.49 },
	[9119747138] = { 0.02, 0.44 },
	[9120974378] = { 0.47, 1.0 },
	[9125369608] = { 0.15, 1.04 },
	[9125508215] = { 0.37, 2.5 },
	[9125776474] = { 0, 1.28 },
	[9125905021] = { 0, 1.89 },
	[94590027038118] = { 0.07, 0.45 },
} :: { [number]: { number } }
-- Songs play in turn.
Config.Music = { Home = { 1841134066, 1836039989 }, Battle = { 9043602056 } }

return Config
