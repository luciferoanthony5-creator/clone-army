--!strict
-- Checks of the pure rules and the wire format. Set the attribute RunTests on
-- ServerScriptService and press Play, or run scripts/test.luau in Edit mode.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Paths = require(ReplicatedStorage.Shared.Paths)
local Powers = require(ReplicatedStorage.Shared.Powers)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Wire = require(ReplicatedStorage.Shared.Wire)

local Land = require(game:GetService("ServerScriptService").Server.Land)

local Tests = {}
-- The long walk test can be shared out: part `Part` of `Parts` takes every so many-th camp.
Tests.Part, Tests.Parts = 1, 1

local function check<T>(value: T, message: string?): T
	return assert(value, message or "check failed")
end

local CASES: { [string]: () -> () } = {
	["in the live game only the owner and named testers get the test tools"] = function()
		check(Config.isNamedTester(game.CreatorId))
		check(not Config.isNamedTester(1) and not Config.isNamedTester(0))
	end,
	["the starting coins buy exactly three clones"] = function()
		local profile = Rules.newProfile()
		for _ = 1, 3 do
			check(Rules.buyClone(profile, "Brawler"))
		end
		check(profile.coins == 0, "coins left: " .. profile.coins)
		check(not Rules.buyClone(profile, "Brawler"))
		check(#profile.clones == 3)
	end,
	["locked types cannot be bought"] = function()
		local profile = Rules.newProfile()
		profile.coins = 1e6
		check(not Rules.buyClone(profile, "Tank"))
		profile.best = 3
		check(Rules.buyClone(profile, "Tank"))
		check(not Rules.buyClone(profile, "Nonsense"))
	end,
	["clones fill the army, then work, then are refused without charge"] = function()
		local profile = Rules.newProfile()
		profile.coins = 1e6
		for _ = 1, 7 do
			check(Rules.buyClone(profile, "Brawler"))
		end
		check(Rules.count(profile, "army") == 4 and Rules.count(profile, "work") == 3)
		local coins = profile.coins
		check(not Rules.buyClone(profile, "Brawler") and profile.coins == coins)
	end,
	["jobs respect the slots"] = function()
		local profile = Rules.newProfile()
		profile.coins = 1e6
		for _ = 1, 6 do
			Rules.buyClone(profile, "Brawler")
		end
		profile.clones[2].mut = "Golden"
		check(Rules.setJob(profile, 6, "army"), "a full army makes room")
		check(Rules.count(profile, "army") == 4 and profile.clones[2].job == "army")
		check(Rules.setJob(profile, 2, "work"))
		check(not Rules.setJob(profile, 3, "work"), "work should be full")
		check(not Rules.setJob(profile, 99, "army"))
		check(not Rules.setJob(profile, 1, "king"))
	end,
	["mutations multiply income and strength"] = function()
		local profile = Rules.newProfile()
		local clone = check(Rules.addClone(profile, "Brawler", "Golden"))
		clone.job = "work"
		check(Rules.income(profile) == 2)
		local hp, damage = Rules.cloneStats(profile, clone)
		check(hp == 120 and damage == 18)
	end,
	["upgrades cost more each time and stop at the top"] = function()
		local profile = Rules.newProfile()
		profile.coins = 1e12
		local last = 0
		while Rules.upgradePrice(profile, "Army") do
			local price = Rules.upgradePrice(profile, "Army") :: number
			check(price > last)
			last = price
			check(Rules.buyUpgrade(profile, "Army"))
		end
		check(
			profile.levels.Army == Config.Upgrades.Army.max and Rules.slots(profile, "army") == 18
		)
		check(not Rules.buyUpgrade(profile, "Army") and not Rules.buyUpgrade(profile, "Nope"))
	end,
	["buying and selling never makes money, and one clone always stays"] = function()
		local profile = Rules.newProfile()
		profile.coins = 1000
		Rules.buyClone(profile, "Brawler")
		check(not Rules.sell(profile, 1))
		for _ = 1, 5 do
			local before = profile.coins
			local clone = check(Rules.buyClone(profile, "Brawler"))
			check(Rules.sell(profile, clone.id))
			check(profile.coins < before)
		end
	end,
	["a damaged save is repaired"] = function()
		local profile = Rules.newProfile()
		profile.clones = { { id = 9, kind = "Dragon", mut = "Odd", job = "army" } }
		profile.levels = { Army = 99 } :: any
		profile.coins = -5
		Rules.repair(profile)
		check(profile.clones[1].kind == "Brawler" and profile.clones[1].mut == "Normal")
		check(profile.levels.Army == Config.Upgrades.Army.max and profile.levels.Sword == 0)
		check(profile.coins == 0 and profile.nextId == 10)
	end,
	["volumes are kept in range, and older saves get them"] = function()
		local profile = Rules.newProfile()
		check(profile.volume.Music == 1 and profile.volume.Effects == 1)
		check(Rules.setVolume(profile, "Music", 0.35) and profile.volume.Music == 0.35)
		check(Rules.setVolume(profile, "Effects", 9) and profile.volume.Effects == 1)
		check(not Rules.setVolume(profile, "Music", 0 / 0))
		check(not Rules.setVolume(profile, "Music", "loud"))
		check(not Rules.setVolume(profile, "Speech", 1) and not Rules.setVolume(profile, nil, 1))
		Rules.repair(profile)
		check(profile.volume.Music == 0.35, "a good save keeps its volume")
		profile.volume = nil :: any
		Rules.repair(profile)
		check(profile.volume.Music == 1 and profile.volume.Effects == 1)
	end,
	["boxes cost coins, keep to their odds and never go dry for long"] = function()
		local profile = Rules.newProfile()
		check(not Rules.buyBox(profile, 0) and profile.coins == Config.StartCoins)
		profile.coins = 1e7
		local total, seen, tries = 0, {}, 20000
		for _, each in Rules.boxOdds() do
			total += each.chance
			check(not Powers.Ults[each.name].style, each.name)
		end
		check(math.abs(total - 100) < 1e-6, "odds add up to " .. total)
		for try = 1, tries do -- evenly spread rolls find each one as often as promised
			profile.dry = 0
			local got = check(Rules.buyBox(profile, (try - 0.5) / tries))
			seen[got.ult] = (seen[got.ult] or 0) + 1
			check(got.back == if got.new then 0 else Powers.Box.back)
		end
		for _, each in Rules.boxOdds() do
			check(math.abs(seen[each.name] / tries * 100 - each.chance) < 0.1, each.name)
		end
		check(profile.coins >= 0 and Powers.Box.back < Powers.Box.price)
		local unlucky = Rules.newProfile() -- always the same roll, yet it finds everything
		for _ = 1, #Rules.boxOdds() * Powers.Box.sure do
			Rules.openBox(unlucky, 0)
		end
		for _, each in Rules.boxOdds() do
			check(unlucky.ults[each.name], each.name)
		end
	end,
	["styles and finishing moves unlock, and a save cannot hold what it has not"] = function()
		local profile = Rules.newProfile()
		check(Rules.hasStyle(profile, "Sword") and not Rules.hasStyle(profile, "Giant"))
		check(Rules.hasUlt(profile, "SkyCut") and not Rules.hasUlt(profile, "BlackSun"))
		check(not Rules.hasStyle(profile, 3) and not Rules.hasUlt(profile, "Nope"))
		profile.style, profile.ult = "Wizard", "BlackSun"
		Rules.repair(profile)
		check(profile.style == "Sword" and profile.ult == "SkyCut")
		check(profile.power == 0)
		profile.power = 500 -- a full finishing move is the most a save can hold
		profile.best, profile.ults = 3, { BlackSun = true }
		profile.style, profile.ult = "Wizard", "BlackSun"
		Rules.repair(profile)
		check(profile.style == "Wizard" and profile.ult == "BlackSun" and profile.power == 100)
		check(Rules.hasUlt(profile, "GiantYou") and Rules.hasUlt(profile, "StarFall"))
		for name, style in Powers.Styles do
			check(#style.moves == 2 and Powers.Moves[style.moves[1]], name)
		end
	end,
	["the goal walks through the loop"] = function()
		local profile = Rules.newProfile()
		check(Rules.goal(profile, false) == "machine")
		for _ = 1, 3 do
			Rules.buyClone(profile, "Brawler")
		end
		local goal, _, level = Rules.goal(profile, false)
		check(goal == "camp" and level == 1)
		check(Rules.goal(profile, true) == "home")
		profile.best = 5
		profile.step = "done"
		check(select(3, Rules.goal(profile, false)) == 5)
	end,
	["the guide stops after the first cage and returns for the first egg"] = function()
		local profile = Rules.newProfile()
		profile.coins = 1000
		for _ = 1, 3 do
			Rules.buyClone(profile, "Brawler")
		end
		check(not Rules.startQuest(profile), "no quest before a camp is beaten")
		check(not Rules.questDid(profile, "camps") and profile.did.camps == 0)
		profile.best = 1
		check(Rules.goal(profile, false) == "camp") -- its cage
		check(Rules.startQuest(profile) and not Rules.startQuest(profile))
		check(Rules.goal(profile, false) == "none")
		for _ = 1, 5 do -- more of one thing does not replace the other
			check(not Rules.questDid(profile, "upgrades"))
		end
		check(not Rules.questDid(profile, "camps"))
		profile.coins = 0
		check(Rules.questDid(profile, "camps") and not Rules.questDid(profile, "camps"))
		check(profile.coins == Config.Egg.price, "the reward buys exactly one egg")
		check(Rules.goal(profile, false) == "egg")
		check(Rules.buyEgg(profile, 0, 0) and profile.coins == 0)
		local goal, words = Rules.goal(profile, false)
		check(goal == "none" and words == "" and profile.step == "done")
		check(not Rules.buyEgg(profile, 0, 0))
	end,
	["the guide shows once how a strong worker becomes a fighter"] = function()
		local profile = Rules.newProfile()
		for _ = 1, 5 do
			Rules.addClone(profile, "Brawler", "Normal")
		end
		profile.best, profile.step = 1, "quest"
		check(Rules.goal(profile, false) == "none", "equal clones need no change")
		local clone = check(Rules.addClone(profile, "Brawler", "Slimy"))
		check(clone.job == "work" and Rules.goal(profile, false) == "swap")
		check(Rules.goal(profile, true) == "home")
		check(Rules.setJob(profile, clone.id, "army") and clone.job == "army")
		check(Rules.goal(profile, false) == "none")
		check(Rules.setJob(profile, clone.id, "work") and not Rules.shouldFight(profile))
	end,
	["health grows with its upgrade, also in an older save"] = function()
		local profile = Rules.newProfile()
		check(Rules.health(profile) == Config.Health.start)
		profile.coins = 1e6
		check(Rules.buyUpgrade(profile, "Health"))
		check(Rules.health(profile) == Config.Health.start + Config.Health.step)
		profile.levels.Health = nil :: any
		Rules.repair(profile)
		check(Rules.health(profile) == Config.Health.start)
	end,
	["every pass of a dash cut goes through the guard"] = function()
		local move = Powers.Moves.DashCut
		local from = Vector3.new(14, 0, -9)
		for pass = 1, move.times do
			local a = Powers.passEnd(from, pass - 1, move.out)
			local b = Powers.passEnd(from, pass, move.out)
			check(((a + b) / 2).Magnitude < 2, `pass {pass} misses`)
			check((a - b).Magnitude > move.out * 1.8, `pass {pass} is short`)
		end
	end,
	["saves from before the quest go on where they were"] = function()
		for _, each in { { 0, 0, "first" }, { 1, 0, "first" }, { 1, 2, "quest" }, { 3, 9, "done" } } do
			local profile = Rules.newProfile()
			profile.best, profile.pods = each[1] :: number, each[2] :: number
			profile.did = nil :: any
			Rules.repair(profile)
			check(profile.step == each[3], `{each[1]} {each[2]} {profile.step}`)
			check(profile.did.camps == 0 and profile.did.upgrades == 0)
		end
	end,
	["eggs keep to their odds and never make the army weaker"] = function()
		local total, seen, tries = 0, {}, 2000
		for _, each in Config.Egg.odds do
			total += each.chance
		end
		check(total == 100, "odds add up to " .. total)
		for try = 1, tries do
			local profile = Rules.newProfile()
			profile.coins = Config.Egg.price
			local got = check(Rules.buyEgg(profile, (try - 0.5) / tries, 0.99))
			check(got.kind == "Brawler", "only unlocked types hatch")
			seen[got.mut] = (seen[got.mut] or 0) + 1
		end
		for _, each in Config.Egg.odds do
			check(math.abs(seen[each.mut] / tries * 100 - each.chance) < 0.1, each.mut)
		end
		local profile = Rules.newProfile()
		for _ = 1, 7 do
			Rules.addClone(profile, "Brawler", "Normal")
		end
		profile.coins = 1e6
		local got = check(Rules.buyEgg(profile, 0, 0))
		check(got.out == "Normal Brawler" and #profile.clones == 7)
		check(Rules.count(profile, "army") == 4 and Rules.count(profile, "work") == 3)
		for _ = 1, 9 do
			check(Rules.buyEgg(profile, 0, 0))
		end
		local before = profile.coins
		got = check(Rules.buyEgg(profile, 0, 0)) -- full of clones just as good
		check(not got.out and got.coins > 0 and profile.coins < before and #profile.clones == 7)
		for _, clone in profile.clones do
			check(clone.mut == "Slimy")
		end
		check(Rules.count(profile, "army") == 4)
	end,
	["danger marks cover what they show"] = function()
		local circle = { x = 10, z = 0, r = 8 }
		check(Rules.inMark(circle, 17, 0) and not Rules.inMark(circle, 19, 0))
		local fan = { x = 0, z = 0, r = 50, dx = 0, dz = 1, wide = 0.5 }
		check(Rules.inMark(fan, 0, 45) and Rules.inMark(fan, 10, 30))
		check(not Rules.inMark(fan, 30, 30) and not Rules.inMark(fan, 0, -20))
		check(not Rules.inMark(fan, 0, 51))
		for _, name in Config.BeastOrder do
			check((Config.BeastMoves :: any)[name], name)
		end
	end,
	["the arrow uses the front gate"] = function()
		local gate, pod = Vector3.new(0, 0, 37), Vector3.new(0, 0, -13)
		local home, field = Vector3.new(-270, 0, 360), Vector3.new(-100, 0, 90)
		check(Rules.throughGate(pod, home, 29) == gate) -- on the way out
		check(Rules.throughGate(gate, home, 29) == home) -- outside again
		check(Rules.throughGate(field, pod, 29) == gate) -- on the way in
		check(Rules.throughGate(gate, pod, 29) == pod) -- lined up with the opening
		check(Rules.throughGate(field, home, 29) == home) -- nothing to do with this camp
	end,
	["the arrow leads every home to every camp and back without crossing a mountain"] = function()
		local flat = Vector3.new(1, 0, 1)
		local spots, places = {}, {}
		local map = workspace:FindFirstChild("Map") :: any
		for _, home in map.Homes:GetChildren() do
			local at = home:GetPivot()
			table.insert(spots, at.Position * flat)
			local frame = at * CFrame.Angles(0, math.pi, 0)
			table.insert(places, { frame = frame, radius = Config.HomeSize / 2 })
		end
		for _, camp in map.Camps:GetChildren() do
			local radius = Rules.campRadius(camp:GetAttribute("Level"))
			table.insert(places, { frame = camp:GetPivot(), radius = radius })
		end
		local problems: { string } = {}
		local steepest = math.tan(math.rad(Config.SteepestWalk - 6))
		local function walk(from: Vector3, to: Vector3): number
			local at, steps = from, 0
			local height = Land.at(at.X, at.Z)
			while (at - to).Magnitude > 12 do
				steps += 1
				check(steps < 700, `lost at {at} on the way from {from} to {to}`)
				local way = Paths.guide(at, to, places) - at
				local before = at
				-- the arrow is worked out four times a second, about eight studs of running
				at += Vector3.new(way.X, 0, way.Z).Unit * math.min(
					8,
					Vector3.new(way.X, 0, way.Z).Magnitude + 1
				)
				local now = Land.at(at.X, at.Z)
				check(
					(now - height) / (at - before).Magnitude < steepest,
					`too steep at {at} from {from} to {to}`
				)
				height = now
				for _, place in places do
					local a = place.frame:PointToObjectSpace(before)
					local b = place.frame:PointToObjectSpace(at)
					local r = place.radius
					local was = math.max(math.abs(a.X), math.abs(a.Z)) < r
					if was ~= (math.max(math.abs(b.X), math.abs(b.Z)) < r) then
						local open = b.Z > 0 and math.abs(b.X) < r * 0.5
						check(open, `through a wall at {at} from {from} to {to}`)
					end
				end
				for _, wall in Config.Walls do
					if math.abs(Rules.loopGap(wall, at.X, at.Z)) < 14 then
						local open = false
						for _, pass in wall.passes do
							open = open or Rules.besidePass(wall, pass, at.X, at.Z) < 24
						end
						check(open, `over the mountains at {at} from {from} to {to}`)
					end
				end
			end
			return steps
		end
		for index, place in Config.Places do
			if index % Tests.Parts ~= Tests.Part - 1 then
				continue
			end
			local at = Rules.placeAt(place) * Vector3.new(1, 0, 1)
			for _, home in spots do
				for _, trip in { { home, at }, { at, home } } do
					local ok, problem = pcall(walk, trip[1], trip[2])
					if not ok and #problems < 8 then
						table.insert(problems, tostring(problem))
					end
				end
			end
		end
		check(#problems == 0, table.concat(problems, "\n"))
	end,
	["every home has an easy camp close by, and nothing overlaps"] = function()
		local taken = {}
		for _, home in Config.Homes do
			local best = math.huge
			for _, place in Config.Places do
				if place.level == 1 then
					local far = (Rules.placeAt(place) - Vector3.new(home.x, 8, home.z)).Magnitude
					best = math.min(best, far)
				end
			end
			check(best > 110 and best < 210, "easy camp at " .. best)
			table.insert(taken, { at = Vector3.new(home.x, 0, home.z), r = 47 })
		end
		for _, place in Config.Places do
			local at = Rules.placeAt(place) * Vector3.new(1, 0, 1)
			table.insert(taken, { at = at, r = Rules.campRadius(place.level) })
		end
		for a, one in taken do
			for b = a + 1, #taken do
				local two = taken[b]
				check((one.at - two.at).Magnitude > one.r + two.r + 20, `{one.at} and {two.at}`)
			end
		end
	end,
	["unit packets survive the trip"] = function()
		local list = {
			{ id = 65000, x = -270.5, z = -715.25, hp = 0.5, anim = 1, hits = 37 },
			{ id = 1, x = 0, z = 60, hp = 1, anim = 0, hits = 0 },
		}
		local back = Wire.unpack(Wire.pack(list))
		check(#back == 2 and back[1].id == 65000 and back[1].x == -270.5 and back[1].z == -715.25)
		check(math.abs(back[1].hp - 0.5) < 0.01 and back[1].anim == 1 and back[1].hits == 5)
		check(buffer.len(Wire.pack(table.create(Wire.PerPacket, list[1]))) < 900)
	end,
}

-- `only`: run just the cases whose name has these words.
function Tests.run(only: string?): string
	local passed, failed = 0, {}
	for name, case in CASES do
		if only and not string.find(name, only, 1, true) then
			continue
		end
		local ok, problem = pcall(case)
		if ok then
			passed += 1
		else
			table.insert(failed, name .. ": " .. tostring(problem))
		end
	end
	local report = `{passed} passed, {#failed} failed {table.concat(failed, " | ")}`
	print("[Tests] " .. report)
	return report
end

return Tests
