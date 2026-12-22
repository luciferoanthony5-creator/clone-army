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
		guards = 9,
		hp = 700,
		damage = 30,
		clear = 1000,
		kill = 40,
		pods = { "Frozen", "Lava" },
		kinds = { "Brawler", "Archer", "Tank" },
	},
	{
		name = "The First Copy",
		guards = 8,
		hp = 1100,
		damage = 42,
		clear = 4000,
		kill = 80,
		pods = { "Galaxy" },
		kinds = { "Tank" },
		boss = { hp = 16000, damage = 95, scale = 2.6 },
	},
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
Config.CarryHits = 3 -- hits before the pod is dropped
Config.DropSeconds = 15 -- a dropped pod can be grabbed again this long
Config.RecoverSeconds = 10 -- a knocked-out clone is back this soon

Config.Sword = { damage = 14, step = 7, range = 11, cooldown = 0.42 }
Config.FollowRange = 26 -- while following, clones fight whatever comes this close to you
Config.ChargeRange = 85

Config.Tick = 0.1

-- Layout of the valley, in studs. Homes face -Z; every row of camps is one level further out.
Config.Homes = 6
Config.HomeSpacing = 84
Config.HomeSize = 66
Config.Rows = {
	{ z = -120, camps = 6 },
	{ z = -240, camps = 5 },
	{ z = -365, camps = 4 },
	{ z = -500, camps = 2 },
	{ z = -650, camps = 1 },
}

-- Placeholders until the owner picks on the sound board (press B in Studio).
-- Each layer: { asset id, loudness (1 = normal), speed, delay }. Roblox's licensed libraries only.
Config.Sounds = {
	Clone = { { 9113917088, 0.9, 1.5, 0 }, { 9113263444, 1.1, 1, 0.45 } },
	Charge = { { 9114360647, 1.1, 1, 0 } },
	Follow = { { 9118113825, 0.5, 1, 0 } },
	Swing = { { 9126229280, 0.6, 1, 0 } },
	Hit = { { 9119746751, 0.9, 1, 0 } },
	Arrow = { { 9113166206, 0.4, 1.2, 0 } },
	KnockedOut = { { 9113480917, 0.9, 1, 0 } },
	Hurt = { { 9119747120, 0.9, 1, 0 } },
	Grab = { { 9114858605, 1, 1.2, 0 }, { 9114013719, 0.8, 1, 0.5 } },
	Drop = { { 9119198140, 0.8, 1, 0 } },
	Cleared = { { 1842130722, 1, 1, 0 } },
	Opened = { { 9114590269, 1, 1.1, 0 }, { 94590027038118, 1, 1, 0.35 } },
	Coins = { { 9113849435, 0.6, 1.2, 0 } },
	Upgraded = { { 9113157070, 0.7, 1, 0 }, { 9126073302, 0.7, 1, 0.2 } },
	No = { { 9119198150, 0.4, 1.5, 0 } },
} :: { [string]: { { number } } }
-- Measured with scripts/measure.luau: { where the recording is first heard in seconds, the volume
-- that makes them all equally loud }.
Config.SoundTrim = {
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
Config.Music = { Home = 1841134066, Battle = 1848132656 }

return Config
