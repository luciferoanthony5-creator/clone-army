--!strict
-- Every number a designer would want to change. Rules.luau turns these into prices and stats.
local Layout = require(script.Parent.Layout)

local Config = {}

-- Test versions are Studio and every place but the live one, such as a private copy published for
-- playtesters. Everyone in them has the tester menu and commands.
Config.LivePlace = 109896577977666
function Config.isTest(): boolean
	return game:GetService("RunService"):IsStudio() or game.PlaceId ~= Config.LivePlace
end

-- In the live game only its owner and the user ids listed here are testers. A tester plays on a
-- separate test save, so free coins never touch their real one.
Config.Testers = {} :: { number }
function Config.isNamedTester(userId: number): boolean
	return (game.CreatorType == Enum.CreatorType.User and userId == game.CreatorId)
		or table.find(Config.Testers, userId) ~= nil
end
function Config.isTester(player: Player): boolean
	return Config.isTest() or Config.isNamedTester(player.UserId)
end

Config.StartCoins = 0 -- a new player starts alone; coins come only from fighting (owner, 2027-01-01)
Config.Party = 3 -- soldiers who come along: with the player a party of four

-- Soldiers: copies of the player who fight as their kind does. `hp` and `blow` are shares of what a player of the same
-- strength has: health, and damage a second with plain hits. See Rules.cloneStats.
Config.Kinds = {
	Brawler = {
		order = 1,
		name = "Fighter",
		price = 200,
		hp = 1,
		blow = 1,
		range = 5,
		rate = 0.9,
		speed = 21,
		row = 1,
	},
	Archer = {
		order = 2,
		name = "Archer",
		price = 400,
		hp = 0.7,
		blow = 0.9,
		range = 30,
		rate = 1.3,
		speed = 21,
		row = 2,
	},
	Tank = {
		order = 3,
		name = "Tank",
		price = 800,
		hp = 1.6,
		blow = 0.6,
		range = 5,
		rate = 1.1,
		speed = 20,
		row = 0,
	},
}
Config.Train = 0.5 -- a step of a soldier's training costs this share of the same step for the player

-- Rare soldiers. `mult` multiplies health and damage: a small edge, so that who is trained matters more than who is rare.
Config.Mutations = {
	Normal = { mult = 1, color = Color3.fromRGB(235, 235, 235) },
	Slimy = { mult = 1.1, color = Color3.fromRGB(110, 230, 90) },
	Golden = { mult = 1.15, color = Color3.fromRGB(255, 200, 50) },
	Frozen = { mult = 1.2, color = Color3.fromRGB(120, 215, 255) },
	Lava = { mult = 1.25, color = Color3.fromRGB(255, 95, 30) },
	Galaxy = { mult = 1.35, color = Color3.fromRGB(165, 90, 255) },
}

-- Camps by level. `heal`: health each guard wins back every second of a fight, shared out among the players who
-- fight there: whoever hits too weakly never gets one down. Only the last camp has it (owner, 2027-01-01: balance
-- by damage, not health); before it, hard hits are what stop a player who comes too early or without clones.
-- Balanced with scripts/fights.luau. `pods` lists what the frozen pod can hold; the camp's sign shows which it is
-- before anyone fights for it, so nothing is a hidden roll.
-- `folk` says who stands guard there (client/Bodies.luau has their looks).
Config.Camps = {
	{
		name = "Raider Tents",
		folk = "Raider",
		style = "RaiderTents",
		guards = 3,
		hp = 370,
		damage = 2,
		heal = 0,
		clear = 40,
		kill = 4,
		pods = { "Normal", "Slimy" },
		kinds = { "Brawler" },
	},
	{
		name = "Log Fort",
		folk = "Raider",
		style = "LogFort",
		guards = 7, -- fresh clones lose here: upgrades and an egg or two come first
		hp = 210,
		damage = 21,
		heal = 0,
		clear = 120,
		kill = 8,
		pods = { "Slimy", "Golden" },
		kinds = { "Brawler", "Archer" },
	},
	{
		name = "Rock Towers",
		folk = "Dark",
		style = "RockTowers",
		guards = 7,
		hp = 300,
		damage = 32,
		heal = 0,
		clear = 350,
		kill = 18,
		pods = { "Golden", "Frozen" },
		kinds = { "Archer", "Tank" },
	},
	{
		name = "Troll Tents",
		folk = "Troll",
		style = "TrollTents",
		guards = 9,
		hp = 750,
		damage = 65,
		heal = 0,
		clear = 1000,
		kill = 40,
		pods = { "Frozen", "Lava" },
		kinds = { "Brawler", "Archer", "Tank" },
	},
	{
		name = "Beast Crater",
		folk = "Dark",
		style = "VolcanoThrone", -- each beast has its own, see BeastPlaces
		guards = 8,
		hp = 500,
		damage = 24,
		heal = 110,
		clear = 4000,
		kill = 80,
		pods = { "Galaxy" },
		kinds = { "Tank" },
		boss = { hp = 27000, damage = 60, heal = 1500, scale = 2.6 },
	},
}

-- Each beast lives in its own place. Big moves are marked on the ground before they land.
Config.Beasts = { "Old Kaboom", "King Gloop", "Bonejaw" }
Config.BeastPlaces = {
	["Old Kaboom"] = "VolcanoThrone",
	["King Gloop"] = "JungleRuin",
	["Bonejaw"] = "FrozenBowl",
}
-- Guards heal this many times as fast against one player without a clone at their side: no skill makes up for an army.
Config.AloneHeal = 2.5
-- A boss heals less the more stand against it: not at all with `crowd` fighters, and never less than `least` of it.
-- So the size of an army matters, not only its strength; a player who helps counts as `friend` clones.
Config.BossHeal = { crowd = 22, least = 0.2, friend = 6 }
-- Only this one ends the journey (owner, 2027-01-01). The others are weaker by `share` (health, damage, healing and
-- the coins for it) and have cages of their own, so the strongest clones are not got before the last fight.
Config.LastBeast = "Old Kaboom"
Config.BeastPower = {
	["Old Kaboom"] = { share = 1 },
	["King Gloop"] = { share = 0.45, pods = { "Lava" } },
	["Bonejaw"] = { share = 0.75, pods = { "Lava" } },
} :: { [string]: { share: number, pods: { string }? } }
-- Who stands beside a beast, where it is not the usual guards of its level. `like`: all of them are
-- as tough and hit as hard as this kind, so the fight is not easier than at the other beasts.
Config.BeastGuards = {
	["Old Kaboom"] = {
		folk = "Golem",
		kinds = { "Tank", "Tank", "Brawler", "Archer" },
		like = "Tank",
		-- half of them on each side: this far from the middle, at these angles from the front.
		-- In the usual ring he stands over them and hides them.
		apart = 22,
		angles = { 48, 72, 96, 120 },
	},
}
-- Raids (see server/Dungeon). A beast listed here waits behind its gate instead of in the open.
-- prize: the kind of soldier in its egg, for everybody who took part.
Config.Dungeons =
	{
		["King Gloop"] = { hp = 100000, damage = 45, prize = "Lava", coins = 2500, xp = 1500 },
	} :: { [string]: { hp: number, damage: number, prize: string, coins: number, xp: number } }
Config.Raid = {
	players = 4,
	wait = 15, -- seconds at the gate for friends to join
	key = 3, -- eggs of camps from this level on open a gate
	first = 3, -- so many the first time, later `again`
	again = 1,
	near = 30,
	up = 5, -- so often a player gets up again, at the door of the room
	seconds = 45, -- from the fall of the beast until the place falls in
	most = 8, -- raids at the same time
	level = 3, -- its enemies are measured by the guards of this level
	high = 20,
	long = 80,
	wide = 64,
	boss = 86, -- the last room, both ways
	gap = 18,
	out = 70,
	pay = 0.35, -- the share of coins and experience an enemy in here brings: there are so many of them
	hp = 1.35, -- all enemies but the beast: this times what the waves say. Long fights, softer blows:
	damage = 0.7, -- a raid takes 10 to 15 minutes (owner, 2027-01-01)
	between = 2, -- seconds from one wave to the next
	-- Each room has waves, each wave groups of enemies. hp and damage: times those of a guard.
	rooms = {
		{
			name = "The Gate",
			waves = {
				{ { kind = "Brawler", folk = "Raider", count = 8, hp = 1.6, damage = 0.5 } },
				{ { kind = "Brawler", folk = "Raider", count = 10, hp = 1.6, damage = 0.5 } },
				{
					{ kind = "Brawler", folk = "Raider", count = 10, hp = 1.6, damage = 0.5 },
					{ kind = "Archer", folk = "Raider", count = 2, hp = 1.5, damage = 0.6 },
				},
				{ { kind = "Brawler", folk = "Raider", count = 14, hp = 1.8, damage = 0.5 } },
			},
		},
		{
			name = "The Archers",
			waves = {
				{
					{ kind = "Brawler", folk = "Raider", count = 8, hp = 1.8, damage = 0.6 },
					{ kind = "Archer", folk = "Raider", count = 3, hp = 2, damage = 0.7 },
				},
				{ { kind = "Archer", folk = "Raider", count = 6, hp = 2, damage = 0.7 } },
				{
					{ kind = "Tank", folk = "Raider", count = 3, hp = 3, damage = 0.8 },
					{ kind = "Archer", folk = "Raider", count = 5, hp = 2, damage = 0.7 },
				},
				{
					{ kind = "Tank", folk = "Raider", count = 4, hp = 3, damage = 0.8 },
					{ kind = "Archer", folk = "Raider", count = 7, hp = 2, damage = 0.7 },
				},
			},
		},
		{
			name = "The Knights",
			waves = {
				{ { kind = "Brawler", folk = "Raider", count = 10, hp = 1.8, damage = 0.6 } },
				{ { kind = "Brawler", folk = "Dark", count = 8, hp = 2.4, damage = 0.8 } },
				{
					{ kind = "Tank", folk = "Dark", count = 4, hp = 3.2, damage = 0.9 },
					{ kind = "Brawler", folk = "Dark", count = 4, hp = 2.4, damage = 0.8 },
				},
				{
					{ kind = "Tank", folk = "Dark", count = 4, hp = 3.2, damage = 0.9 },
					{ kind = "Brawler", folk = "Dark", count = 6, hp = 2.4, damage = 0.8 },
				},
			},
		},
		{
			name = "The Captain",
			waves = {
				{ { kind = "Archer", folk = "Dark", count = 6, hp = 2.2, damage = 0.8 } },
				{
					{ kind = "Brawler", folk = "Dark", count = 8, hp = 2.2, damage = 0.8 },
					{ kind = "Archer", folk = "Dark", count = 3, hp = 2, damage = 0.8 },
				},
				{
					{ kind = "Tank", folk = "Dark", count = 1, hp = 22, damage = 1.9, scale = 1.8 },
					{ kind = "Archer", folk = "Dark", count = 4, hp = 2.4, damage = 0.8 },
				},
			},
		},
		{
			name = "The Troll Pit",
			waves = {
				{ { kind = "Brawler", folk = "Raider", count = 12, hp = 1.8, damage = 0.6 } },
				{
					{
						kind = "Tank",
						folk = "Troll",
						count = 4,
						hp = 3.6,
						damage = 1.3,
						scale = 1.3,
					},
				},
				{
					{
						kind = "Tank",
						folk = "Troll",
						count = 3,
						hp = 3.6,
						damage = 1.3,
						scale = 1.3,
					},
					{ kind = "Brawler", folk = "Raider", count = 8, hp = 1.6, damage = 0.6 },
				},
				{
					{
						kind = "Tank",
						folk = "Troll",
						count = 6,
						hp = 3.6,
						damage = 1.3,
						scale = 1.3,
					},
				},
			},
		},
		{
			name = "The Ambush",
			waves = {
				{ { kind = "Brawler", folk = "Raider", count = 12, hp = 1.6, damage = 0.6 } },
				{ { kind = "Archer", folk = "Dark", count = 7, hp = 2.4, damage = 0.8 } },
				{ { kind = "Brawler", folk = "Dark", count = 8, hp = 2.4, damage = 0.9 } },
				{
					{
						kind = "Tank",
						folk = "Troll",
						count = 2,
						hp = 3.6,
						damage = 1.3,
						scale = 1.3,
					},
					{ kind = "Archer", folk = "Dark", count = 5, hp = 2.4, damage = 0.8 },
				},
			},
		},
		{
			name = "The Guard Hall",
			waves = {
				{ { kind = "Brawler", folk = "Dark", count = 9, hp = 2.4, damage = 0.8 } },
				{
					{ kind = "Tank", folk = "Dark", count = 5, hp = 3.4, damage = 1 },
					{ kind = "Archer", folk = "Dark", count = 3, hp = 2.4, damage = 0.9 },
				},
				{ { kind = "Brawler", folk = "Dark", count = 10, hp = 2.6, damage = 0.9 } },
				{
					{ kind = "Tank", folk = "Dark", count = 4, hp = 3.4, damage = 1 },
					{ kind = "Brawler", folk = "Dark", count = 5, hp = 2.6, damage = 0.9 },
					{ kind = "Archer", folk = "Dark", count = 3, hp = 2.4, damage = 0.9 },
				},
			},
		},
		{
			name = "The Twins",
			waves = {
				{
					{ kind = "Tank", folk = "Dark", count = 4, hp = 3.4, damage = 1 },
					{ kind = "Archer", folk = "Dark", count = 4, hp = 2.4, damage = 0.8 },
				},
				{
					{ kind = "Brawler", folk = "Dark", count = 8, hp = 2.4, damage = 0.9 },
					{
						kind = "Tank",
						folk = "Troll",
						count = 2,
						hp = 3.6,
						damage = 1.3,
						scale = 1.3,
					},
				},
				{
					{
						kind = "Tank",
						folk = "Troll",
						count = 2,
						hp = 18,
						damage = 1.8,
						scale = 1.9,
					},
				},
			},
		},
	} :: {
		{
			name: string,
			waves: {
				{
					{
						kind: string,
						folk: string,
						count: number,
						hp: number,
						damage: number,
						scale: number?,
					}
				}
			},
		}
	},
}
Config.BeastRest = 3.5 -- seconds of ordinary biting between big moves
-- Each beast has its own moves, in turn. shape: "circle" round itself, "fan" before it, "line" it runs
-- along, "cracks" that run out from it in several lines, "leap" onto someone, "ring" that is safe close to it, "rain" where people stand.
-- wide: half the angle of a fan. across: half the width of a line. travel: seconds it is under way.
Config.BeastMoves = {
	["Old Kaboom"] = {
		{ name = "stomp", shape = "circle", windup = 1.3, radius = 24, damage = 70, toPlayer = 35 },
		{
			name = "rush",
			shape = "line",
			windup = 1.3,
			radius = 40,
			across = 9,
			travel = 0.6,
			damage = 90,
			toPlayer = 45,
		},
		{
			name = "erupt",
			shape = "rain",
			windup = 1.7,
			radius = 8,
			count = 7,
			damage = 90,
			toPlayer = 45,
		},
		{
			name = "breath",
			shape = "fan",
			windup = 1.4,
			radius = 50,
			wide = 0.5,
			damage = 90,
			toPlayer = 45,
		},
	},
	["King Gloop"] = {
		{
			name = "leap",
			shape = "leap",
			windup = 1.6,
			radius = 18,
			reach = 38,
			travel = 0.85,
			damage = 90,
			toPlayer = 45,
		},
		{
			name = "ripple",
			shape = "ring",
			windup = 1.5,
			radius = 36,
			inner = 15,
			damage = 70,
			toPlayer = 35,
		},
		{
			name = "spit",
			shape = "rain",
			windup = 1.5,
			radius = 9,
			count = 5,
			damage = 90,
			toPlayer = 45,
		},
	},
	["Bonejaw"] = {
		{
			name = "sweep",
			shape = "circle",
			windup = 1.2,
			radius = 27,
			damage = 70,
			toPlayer = 35,
		},
		{
			name = "pounce",
			shape = "leap",
			windup = 1.4,
			radius = 13,
			reach = 40,
			travel = 0.55,
			damage = 110,
			toPlayer = 55,
		},
		{
			name = "split",
			shape = "cracks",
			windup = 1.5,
			radius = 44,
			across = 4.5,
			count = 6,
			damage = 90,
			toPlayer = 45,
		},
	},
} :: { [string]: { any } }

-- After the first cage the guide goes quiet and this quest starts. Its reward buys one egg.
Config.Quest = { camps = 3, reward = 150 }
-- Eggs cost coins, never Robux; the sign on the nest shows the odds (out of 100).
Config.Egg = {
	price = 150,
	hatch = 1.7, -- seconds it shakes
	odds = {
		{ mut = "Slimy", chance = 60 },
		{ mut = "Golden", chance = 30 },
		{ mut = "Frozen", chance = 9 },
		{ mut = "Lava", chance = 1 },
	},
}

Config.Tell = 0.35 -- seconds a guard raises its weapon before it strikes at a player
Config.CampReset = 45 -- seconds after its pod is taken home, or after the clear if left behind
Config.CampAggro = 34
Config.CampLeash = 60
Config.GuardSpeed = 18

Config.Upgrades = {
	Army = { -- how many soldiers one can own; Config.Party of them come along
		name = "More soldiers",
		price = 90,
		growth = 2.3,
		max = 6,
		values = { 2, 3, 4, 5, 6, 7, 8 },
	},
	-- `first`: the cheap steps of the first minutes; from there `price` and `growth` take over
	Sword = {
		name = "Stronger hits", -- with any weapon, and with fists
		first = { 30, 40, 50, 60, 70 },
		price = 80,
		growth = 2,
		max = 15,
	},
	Health = {
		name = "More health",
		first = { 25, 35, 45, 55 },
		price = 70,
		growth = 1.9,
		max = 14,
	},
}
-- A new player starts weak and is at `full` after about five minutes, when the `first` steps are
-- bought. Each later step adds `step`.
Config.Health = { first = { 100, 125, 150, 175 }, full = 200, step = 60 } -- the player's own; a level 5 guard hits for 24

Config.WalkSpeed = 22
Config.RunSpeed = 34 -- with no guard near, so the long roads go by quickly
Config.CarryPace = 0.8 -- the share of their speed a player keeps with an egg. Nobody from the camp comes after it (owner, 2027-01-01)
Config.Danger = 80 -- a guard this close ends the running
Config.SteepestWalk = 58 -- degrees; mountain sides are steeper, so the passes matter
Config.CarryHits = 3 -- hits before the pod is dropped
Config.DropSeconds = 5 -- a dropped egg lies on the ground this long, for anybody; then it is back at its camp (owner, 2027-01-01)
Config.RecoverSeconds = 30 -- a knocked-out clone is back after this, so it misses the rest of the fight

-- Players fight players everywhere but in the town. `share` of the damage a guard would take, and
-- never more than `most` of the other's full health in one hit (`mostUlt` for a finishing move).
-- A whole army of clones takes at most `army` of it a second, so nobody falls at once.
-- fresh: seconds of peace after a start, or until the first attack. lasts: seconds after the last hit
-- during which the clones still fight the other side.
Config.Duel = { share = 0.45, army = 0.08, most = 0.3, mostUlt = 0.6, fresh = 5, lasts = 8 }
-- The arena beside the town (owner, 2026-12-31): players fight there without clones, and nothing is won,
-- lost or counted. Everybody is equally strong in it: a plain sword hit takes `hit` of the other's full health,
-- whatever the levels. The finishing move has a charge of its own there, `charge` for each hit that lands
-- (100 is full), so the one saved up outside is not spent. r: of the sand, inside the wall.
Config.Arena = { x = -1790, z = 80, r = 44, wall = 12, hit = 0.06, charge = 7 }
-- Two weapons that meet: how close in time the swings are, the wait before a hit on a player counts,
-- the rest before the next clash with a player or a guard, and the push apart.
Config.Clash = { window = 0.25, wait = 0.12, rest = 0.8, restGuard = 1.2, push = 42 }
-- The player is the main fighter, clones help (owner, 2027-01-01): a blow does this many times the damage to guards
-- and bosses, and the plain amount to players.
Config.Hero = 2
Config.Sword = { first = { 5, 6, 8, 10, 12 }, full = 14, step = 7, range = 11, cooldown = 0.42 }
-- The player's own level (owner, 2026-12-31: levels make you stronger). Beaten guards and camps give
-- experience; clones' kills count too. From level n to n + 1 it takes need * n ^ steep, and each level adds `gain`
-- of the damage and the health again. guard, clear: for each camp level. boss: as many guards.
Config.Level = {
	most = 50,
	need = 50,
	steep = 1.4,
	gain = 0.02,
	guard = { 10, 18, 30, 50, 80 },
	clear = { 30, 70, 130, 240, 400 },
	boss = 10,
}
Config.FollowRange = 26 -- while following, clones fight whatever comes this close to you
Config.ChargeRange = 85

Config.Tick = 0.1

-- The world, in studs, seen from above with -Z up: a journey from the homes and the town in the west to
-- the crater in the east. Mountains and rivers lie across the way and are crossed on trails and
-- bridges, the sea by boat. scripts/layout.py places everything and writes Layout.luau.
Config.HomeSize = 66
Config.TownSize = 60 -- from its middle to the edge of its paving
Config.Wide = Layout.Wide
Config.Deep = Layout.Deep
Config.Barriers = Layout.Barriers -- west to east; see Rules.gapTo
for _, barrier in Config.Barriers do
	if barrier.ocean then
		Config.Sea = barrier
	end
end
Config.Shore = Layout.Shore -- see Rules.shore
Config.Jungle = Layout.Jungle
Config.Town = Layout.Town
Config.Homes = Layout.Homes -- level clearings round the town: bases stood there until 2027-01-01
-- Everybody starts in the town. Counted from its middle, -Z is east: where one arrives, the trading post, and the
-- big nest where stolen eggs hatch.
Config.Arrive = Vector3.new(0, 0, -30)
Config.Post = Vector3.new(0, 0, 40)
Config.Nest = Vector3.new(-33, 0, -33)
Config.NestReach = 15
Config.Places = Layout.Places -- every camp; `face` turns its open front to the road
Config.Roads = Layout.Roads
Config.Lands = {
	{ name = "Sunny Meadow", y = 8 },
	{ name = "Autumn Woods", y = 24 },
	{ name = "Red Canyon", y = 26 },
	{ name = "Frozen Peaks", y = 60 },
	{ name = "The Crater", y = 34 },
	{ name = "Gloop's Jungle", y = 26 },
	{ name = "Cold Coast", y = 8 },
}
Config.Bridge = { half = 16, over = 4.3 } -- half its width, and how high it lies over the water
Config.SwimSpeed = 12 -- so a bridge or a boat is worth the walk
Config.Dock = 46 -- how far a dock reaches out from the shore
Config.BoatPrice = 200 -- for one crossing (owner, 2027-01-01: a new one each time)
Config.Lost = 30 -- seconds until clones that cannot get home over the sea are back there
Config.Boat = { speed = 48, back = 14, turn = 1.1, wide = 16, long = 38, deck = 2.6, alone = 60 } -- deck: over the water; alone: seconds until an empty one is put away

-- The model of the fist that the Giant's "Big fist" drops from the sky.
Config.Fist = "Fist1R"
-- The Wizard's staff (art/models/gear.py) is a new one after every `each` steps of "Stronger hits".
Config.Staffs = {
	each = 4,
	names = { "ember_root", "raw_crystal", "horned_skull", "storm_claw" },
}

-- Measured with scripts/measure.luau: { where the recording is first heard in seconds, the volume
-- that makes them all equally loud }.
Config.SoundTrim = {
	[9114373663] = { 0.29, 2.2 },
	[9114374236] = { 0.14, 1.5 },
	[9114374796] = { 0.18, 2.7 },
	[9125881620] = { 0.9, 0.73 },
	[9116394545] = { 0, 6 },
	[9116394876] = { 0.13, 5.1 },
	[9113220110] = { 0.11, 1.2 },
	[9125484367] = { 0, 0.46 },
	[9113221411] = { 0.77, 5.8 },
	[9120769331] = { 0.17, 0.23 },
	[9125646918] = { 1.3, 6 },
	[9126073318] = { 0.11, 2.1 },
	[9113216700] = { 0.13, 0.46 },
	[9125842589] = { 0.13, 2.2 },
	[9116395089] = { 0, 6 },
	[9113551773] = { 0, 1 },
	[9118612665] = { 0.09, 0.32 },
	[9118598469] = { 0, 0.63 },
	[9113219397] = { 0.3, 1.4 },
	[9113154271] = { 0.54, 0.96 },
	[9119750698] = { 1.07, 2 },
	[9118587494] = { 0.21, 0.83 },
	[9118614718] = { 0.17, 0.31 },
	[9125672562] = { 0, 0.73 },
	[9113223222] = { 0.26, 2.4 },
	[9125647212] = { 1.39, 4.3 },
	[9125484743] = { 0, 0.33 },
	[9116673944] = { 0, 0.27 },
	[9125484511] = { 0, 0.35 },
	[9125869797] = { 0, 1.1 },
	[9114362625] = { 0, 1.3 },
	[9120728815] = { 0.09, 0.59 },
	[9116395085] = { 0, 6 },
	[9114630281] = { 0.07, 0.87 },
	[9118617342] = { 0.04, 0.22 },
	[9118598279] = { 0, 0.72 },
	[9118614058] = { 0.09, 0.34 },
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
	[9125648149] = { 0.07, 1.02 },
	[9119744896] = { 0.09, 0.29 },
	[9120086999] = { 0.13, 0.51 },
	[9113402337] = { 0, 2.5 },
	[9118308686] = { 0.13, 0.71 },
	[1836963388] = { 0, 0.65 },
	[9113797411] = { 0.07, 1.54 },
	[9114377713] = { 1.07, 0.94 },
	[9126025340] = { 0.02, 2.5 },
	[9114363540] = { 0, 0.81 },
	[9117886786] = { 0, 0.81 },
	[9125989548] = { 0.43, 0.97 },
	[9117882503] = { 0.92, 2.5 },
	[9113985445] = { 0.62, 1.09 },
	[9126009571] = { 0, 0.38 },
	[9118586709] = { 0.37, 1.84 },
	[1838612295] = { 0, 0.73 },
	[9119749145] = { 0, 0.55 },
	[9120718279] = { 0.34, 0.73 },
	[9125404320] = { 0.02, 0.65 },
	[9114224432] = { 0, 0.87 },
	[9113849651] = { 0, 0.71 },
	[9117264448] = { 0, 0.92 },
	[9116384485] = { 0.09, 0.37 },
	[9126013644] = { 0.09, 0.86 },
	[9120016037] = { 0.37, 0.61 },
	[9126102254] = { 0, 0.25 },
	[9114586667] = { 0.22, 0.27 },
	[9113985604] = { 0.05, 1.29 },
	[9120048719] = { 0.22, 0.27 },
	[9126073001] = { 0.09, 2.5 },
	[9039352479] = { 0.22, 1.71 },
	[9118981164] = { 0.24, 1.04 },
	[9119746592] = { 0.02, 0.29 },
	[9117241274] = { 0.05, 2.43 },
	[9113764312] = { 0.05, 0.29 },
	[9113343298] = { 0.02, 0.88 },
	[9119746108] = { 0.11, 0.68 },
	[9116892160] = { 0.68, 0.62 },
	[9119990452] = { 0.11, 1.42 },
	[9116406610] = { 0, 1.07 },
	[9116400132] = { 0.13, 0.97 },
	[9114523345] = { 0, 2.5 },
	[9047876673] = { 0.02, 1.58 },
	[1837768494] = { 0, 0.52 },
	[9116418035] = { 0.86, 2.17 },
	[9126068434] = { 0.19, 1.12 },
	[9120610532] = { 0.41, 1.09 },
	[9118044089] = { 0.26, 0.96 },
	[9113722325] = { 0, 1.06 },
	[9116303194] = { 0.13, 0.75 },
	[1837768323] = { 0.02, 0.94 },
	[9126102694] = { 0.17, 0.57 },
	[9114302479] = { 0.13, 1.3 },
	[9119751604] = { 0.17, 2.5 },
	[9120215898] = { 2.39, 2.5 },
	[1847032373] = { 0.17, 0.51 },
	[9119752176] = { 0.47, 2.07 },
	[9113704038] = { 0.17, 1.09 },
	[9114373678] = { 0, 2.5 },
	[9126283592] = { 0.17, 2.5 },
	[9119742466] = { 0.11, 2.5 },
	[9113157070] = { 0.54, 0.25 },
	[9126076030] = { 0, 1.35 },
	[9114583503] = { 0.09, 0.62 },
	[9117876706] = { 0.07, 0.51 },
	[9113987603] = { 0.6, 0.7 },
	[9048058406] = { 0.17, 0.89 },
	[9125640290] = { 0.02, 1.27 },
	[9116405618] = { 0.02, 0.86 },
	[9119717950] = { 0, 2.5 },
	[9125404769] = { 0, 0.55 },
	[9126173160] = { 0.32, 2.25 },
	[9116418512] = { 0.26, 0.85 },
	[9114630316] = { 0, 1.2 },
	[9125644661] = { 0.13, 1.23 },
	[9119447936] = { 0.92, 2.5 },
	[9116421550] = { 0, 0.55 },
	[9114025010] = { 0, 2.14 },
	[9119816710] = { 0.34, 1.41 },
	[9120749622] = { 0.09, 0.73 },
	[9126013382] = { 0.07, 0.9 },
	[9113980319] = { 0.17, 1.67 },
	[9114279239] = { 0.05, 2.12 },
	[9126229280] = { 0.09, 0.39 },
	[9113402209] = { 0, 1.64 },
	[9113537815] = { 0, 0.5 },
	[9126228631] = { 0.3, 0.47 },
	[9113438983] = { 0.02, 0.72 },
	[9114086455] = { 0, 0.5 },
	[9117297453] = { 0.3, 1.15 },
	[9114190253] = { 0, 1 },
	[9117883108] = { 0.32, 2.47 },
	[9114631765] = { 3.56, 2.5 },
	[9119669074] = { 0.28, 0.35 },
	[9126082854] = { 0, 1.01 },
	[9119751240] = { 0.43, 2.12 },
	[9113649171] = { 0, 0.49 },
	[9119750538] = { 0.15, 2.47 },
	[9113551995] = { 1.05, 0.51 },
	[1838627304] = { 0, 0.47 },
	[9117284446] = { 0.11, 1.07 },
	[9117969687] = { 0, 0.38 },
	[9116393976] = { 0, 0.75 },
	[9117969420] = { 0, 0.62 },
	[9126013302] = { 0.09, 2.5 },
	[9120705982] = { 0, 0.38 },
	[9114054547] = { 0.32, 2.5 },
	[9114630843] = { 0.22, 1.22 },
	[9114221862] = { 0.07, 1.33 },
	[9120709477] = { 0.19, 1.17 },
	[9113551983] = { 0, 0.8 },
	[9126229255] = { 0.05, 0.4 },
	[9125635426] = { 0.24, 1.02 },
	[9113856688] = { 0.02, 1.48 },
	[9119378807] = { 0, 2.5 },
	[9125629454] = { 0.37, 0.57 },
	[9113470178] = { 0.07, 0.51 },
	[9120611452] = { 0.13, 1.5 },
	[1847644836] = { 0.15, 0.36 },
	[9113263811] = { 0, 0.87 },
	[9116271521] = { 0.41, 0.74 },
	[9116168669] = { 0.05, 0.69 },
	[9119749931] = { 0, 1.57 },
	[9119717523] = { 0, 1.15 },
	[9114898840] = { 0.32, 2.25 },
	[9119713951] = { 0, 1.17 },
	[9113577899] = { 0.09, 0.79 },
	[9113524237] = { 0, 0.46 },
	[9116420454] = { 0.94, 2.5 },
} :: { [number]: { number } }

return Config
