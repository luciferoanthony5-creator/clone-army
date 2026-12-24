--!strict
-- Checks of the pure rules and the wire format. Set the attribute RunTests on
-- ServerScriptService and press Play, or run scripts/test.luau in Edit mode.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Wire = require(ReplicatedStorage.Shared.Wire)

local Tests = {}

local function check<T>(value: T, message: string?): T
	return assert(value, message or "check failed")
end

local CASES: { [string]: () -> () } = {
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
		check(not Rules.setJob(profile, 6, "army"), "army should be full")
		check(Rules.setJob(profile, 1, "work"))
		check(Rules.setJob(profile, 6, "army"))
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
		check(select(3, Rules.goal(profile, false)) == 5)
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

function Tests.run(): string
	local passed, failed = 0, {}
	for name, case in CASES do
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
