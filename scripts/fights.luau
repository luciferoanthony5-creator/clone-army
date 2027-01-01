-- Who beats which camp: the game's own fight code (server/Army, server/Beasts), played far faster than life, many times over.
-- In Edit mode: node scripts/st.js lua Edit scripts/fights.luau. Config.Camps is balanced with it; scripts/trial.luau checks it in Play.
-- A player here stands in the fight and hits as `Skill` says: no model of a person, but the same for every row.
local Storage = game.ReplicatedStorage
local TUNE = nil -- { [level] = { hp =, damage =, heal =, guards =, boss = {...} } } tries numbers without changing the game
local TRIES = 12
local HERO = nil -- instead of Config.Hero
local ONLY = nil -- a level
local box = Instance.new("Folder")
box.Name = "FightLab"
box.Parent = game.ServerStorage
local ok, answer = pcall(function()
	local shared = Storage.Shared:Clone() shared.Parent = box
	local clock = { now = 1000, later = {} }
	local function module(name, source, parent)
		local m = Instance.new("ModuleScript") m.Name = name m.Source = source m.Parent = parent return m
	end
	module("Lab", "return {}", box)
	local lab = require(box.Lab)
	lab.os = { clock = function() return clock.now end }
	lab.task = { delay = function(s, f, ...) table.insert(clock.later, { at = clock.now + s, f = f, with = table.pack(...) }) end }
	shared.Wire.Source = "local quiet = { FireAllClients = function() end, FireClient = function() end }\nreturn { PerPacket = 60, pack = function() end, get = function() return quiet end }"
	local head = "local lab = require(game.ServerStorage.FightLab.Lab) local os, task = lab.os, lab.task local script = { Parent = game.ServerStorage.FightLab }\n"
	for _, name in { "Army", "Beasts" } do
		local source = game.ServerScriptService:FindFirstChild(name, true).Source
		module(name, head .. source:gsub("ReplicatedStorage%.Shared", "script.Parent.Shared"), box)
	end
	local Config, Rules, Powers = require(shared.Config), require(shared.Rules), require(shared.Powers)
	for level, each in TUNE or {} do
		for key, value in each do
			if key == "boss" then for k, v in value do Config.Camps[level].boss[k] = v end else Config.Camps[level][key] = value end
		end
	end
	local Army = require(box.Army) require(box.Beasts) Army.start()
	HERO = HERO or Config.Hero or 1
	-- how much of the damage to the enemies is the players' own
	local own, all, hitting = 0, 0, false
	local hurt = Army.hurt
	Army.hurt = function(unit, damage, by)
		if not unit.owner and not unit.dead then
			local real = math.min(damage, unit.hp)
			all += real
			if hitting then own += real end
		end
		return hurt(unit, damage, by)
	end

	-- clones: { mutation = how many }. evade: the share of blows a player gets out of. moves: what moves add to plain hits.
	local OX, OZ = -1000, 0 -- on dry land, far from the sea
	for _, place in Config.Places do if place.level == 1 then OX, OZ = place.x, place.z break end end
	local function fight(level, side)
		table.clear(Army.units) table.clear(Army.leaders) table.clear(clock.later)
		clock.now += 1000
		local camp, info = { x = OX, z = OZ, level = level, hitAt = {} }, Config.Camps[level]
		local beast = info.boss and (side.beast or Config.LastBeast)
		local own = beast and Config.BeastGuards[beast]
		for index = 1, info.guards do
			local kind = if own then own.kinds[math.random(#own.kinds)] else info.kinds[math.random(#info.kinds)]
			local angle = math.pi * 2 * index / info.guards
			local stats = Rules.guardStats(level, if own then own.like else kind, beast)
			Army.add({ kind = kind, level = level, camp = camp, x = OX + math.cos(angle) * (8 + level), z = OZ + math.sin(angle) * (8 + level), hp = stats.hp, damage = stats.damage, heal = stats.heal, speed = Config.GuardSpeed })
		end
		if beast then local stats = Rules.bossStats(beast) Army.add({ kind = "Brawler", level = level, camp = camp, boss = true, beast = beast, scale = info.boss.scale, x = OX, z = OZ + 6, hp = stats.hp, damage = stats.damage, heal = stats.heal, rate = 1.6, speed = Config.GuardSpeed }) end
		local people = {}
		for index = 1, side.players or 1 do
			local profile = Rules.newProfile()
			for name, l in side.levels do profile.levels[name] = l end
			profile.xp = 0 for l = 1, (side.level or 1) - 1 do profile.xp += Rules.xpFor(l) end
			local me = { UserId = index, SetAttribute = function() end }
			local person = { me = me, hp = Rules.health(profile), most = Rules.health(profile), dead = false, cool = 0, step = 0, damage = Rules.swordDamage(profile) * (if side.fists then Powers.Fists.mult else 1) * (side.moves or 1), evade = side.evade or 0.4 }
			people[me] = person
			Army.leaders[me] = { player = me, x = OX + (index - 2) * 5, z = OZ + 30, dirX = 0, dirZ = -1, order = "charge", alive = true, up = 0, peak = 0, peakAt = 0 }
			if index == 1 or side.all then
				for mut, many in side.clones or {} do
					for n = 1, many do
						local kinds = side.kinds or { "Brawler" }
						local clone = { id = n, kind = kinds[n % #kinds + 1], mut = mut, job = "army" }
						local hp, damage = Rules.cloneStats(profile, clone)
						Army.add({ owner = me, kind = clone.kind, mut = mut, hp = hp, damage = damage, x = OX + math.random(-12, 12), z = OZ + 34 + math.random(0, 10) })
					end
				end
			end
		end
		Army.onPlayerHit = function(player, damage)
			local person = people[player]
			if not person.dead and math.random() > person.evade then
				person.hp -= damage
				if person.hp <= 0 then person.dead = true Army.leaders[player].alive = false end
			end
		end
		local dt, began = 0.1, clock.now
		while clock.now - began < 240 do
			clock.now += dt
			for index = #clock.later, 1, -1 do
				local each = clock.later[index]
				if each.at <= clock.now then table.remove(clock.later, index) each.f(table.unpack(each.with, 1, each.with.n)) end
			end
			Army.step(dt)
			local foes, living, clones = 0, 0, 0
			for _, unit in Army.units do if unit.owner then clones += 1 else foes += 1 end end
			if foes == 0 then return true, clock.now - began, clones end
			for player, person in people do
				if person.dead then continue end
				living += 1
				local leader, best, far = Army.leaders[player], nil, 1e9
				for _, unit in Army.units do
					if not unit.owner then
						local d = Army.distance(unit.x, unit.z, leader.x, leader.z) - (if unit.boss then 8 else 0) - (1 - unit.hp / unit.maxHp) * 12 -- finishes what is hurt
						if d < far then best, far = unit, d end
					end
				end
				if not best then continue end -- someone else has just beaten the last one
				local dx, dz = best.x - leader.x, best.z - leader.z
				local away = math.max(math.sqrt(dx * dx + dz * dz), 0.1)
				if away > 7 then leader.x += dx / away * math.min(Config.WalkSpeed * dt, away - 6) leader.z += dz / away * math.min(Config.WalkSpeed * dt, away - 6) end
				person.cool -= dt
				if person.cool <= 0 and away < 14 then
					person.step = person.step % Powers.Combo.hits + 1
					person.cool = Rules.comboWait(person.step, Config.Sword.cooldown) + 0.08 -- nobody is perfect
					hitting = true
					for _, unit in Army.inFront(player, dx / away, dz / away, Config.Sword.range) do
						Army.hurt(unit, HERO * person.damage * (if person.step == Powers.Combo.hits then Powers.Combo.last else 1), player)
					end
					hitting = false
				end
			end
			if living == 0 then return false, clock.now - began, clones end
		end
		return false, 240, 0
	end

	local function gear(level) -- what the path names up to that level
		local levels = {}
		for l = 1, level do for _, need in require(shared.Journey).chapter(l).ready do levels[need.upgrade] = math.max(levels[need.upgrade] or 0, need.level) end end
		return levels
	end
	local function with(base, more) local new = table.clone(base) for k, v in more do new[k] = v end return new end
	local kinds = { "Brawler", "Archer", "Tank" }
	local M = 1.5 -- a weapon's moves
	-- want: the share of fights that should be won, at least (">") or at most ("<")
	local ROWS = {
		{ 1, "alone", ">0.6", { levels = {}, fists = true } },
		{ 1, "alone, a master at dodging", ">0.9", { levels = {}, fists = true, moves = 1.9, evade = 0.97 } },
		{ 1, "1 clone", ">0.9", { levels = {}, fists = true, clones = { Normal = 1 } } },
		{ 1, "the 2 first clones", ">0.9", { levels = {}, fists = true, clones = { Normal = 2 } } },
		{ 2, "no upgrades, sword, 5 clones", "<0.1", { levels = {}, level = 2, moves = M, clones = { Normal = 3, Slimy = 1, Golden = 1 } } },
		{ 2, "alone, an average player", "<0.05", { levels = gear(2), level = 3, moves = M } },
		{ 2, "alone, good at dodging", "<0.7", { levels = gear(2), level = 3, moves = M, evade = 0.75 } },
		{ 2, "upgraded, 6 clones", ">0.9", { levels = gear(2), level = 3, moves = M, clones = { Normal = 2, Slimy = 3, Golden = 1 } } },
		{ 3, "gear of level 2, 6 clones", "<0.1", { levels = gear(2), level = 5, moves = M, kinds = { "Brawler", "Archer" }, clones = { Slimy = 2, Golden = 4 } } },
		{ 3, "alone, an average player", "<0.05", { levels = gear(3), level = 6, moves = M } },
		{ 3, "alone, good at dodging", "<0.7", { levels = gear(3), level = 6, moves = M, evade = 0.75 } },
		{ 3, "upgraded, 8 clones", ">0.9", { levels = gear(3), level = 6, moves = M, kinds = { "Brawler", "Archer" }, clones = { Slimy = 3, Golden = 5 } } },
		{ 4, "gear of level 3, 8 clones", "<0.1", { levels = gear(3), level = 9, moves = M, kinds = kinds, clones = { Golden = 3, Frozen = 5 } } },
		{ 4, "alone, an average player", "<0.05", { levels = gear(4), level = 10, moves = M } },
		{ 4, "alone, good at dodging", "<0.7", { levels = gear(4), level = 10, moves = M, evade = 0.75 } },
		{ 4, "upgraded, 12 clones", ">0.9", { levels = gear(4), level = 10, moves = M, kinds = kinds, clones = { Golden = 6, Frozen = 6 } } },
		{ 5, "Gloop: gear of level 4, 12 clones", "<0.3", { beast = "King Gloop", levels = gear(4), level = 12, moves = M, kinds = kinds, clones = { Golden = 2, Frozen = 10 } } },
		{ 3, "what one has by then, 8 clones", ">0.5", { levels = gear(3), level = 6, moves = M, kinds = { "Brawler", "Archer" }, clones = { Normal = 2, Slimy = 3, Golden = 3 } } },
		{ 4, "what one has by then, 12 clones", ">0.5", { levels = gear(4), level = 10, moves = M, kinds = kinds, clones = { Normal = 3, Slimy = 4, Golden = 4, Frozen = 1 } } },
		{ 5, "Gloop: what one has by then, 18", ">0.5", { beast = "King Gloop", levels = gear(5), level = 15, moves = M, kinds = kinds, clones = { Normal = 5, Slimy = 4, Golden = 4, Frozen = 3, Lava = 2 } } },
		{ 5, "Bonejaw: a better one, 18", ">0.5", { beast = "Bonejaw", levels = gear(5), level = 16, moves = M, kinds = kinds, clones = { Slimy = 2, Golden = 5, Frozen = 5, Lava = 6 } } },
		{ 5, "crater: what one has by then, 18", "<0.1", { levels = gear(5), level = 15, moves = M, kinds = kinds, clones = { Normal = 5, Slimy = 4, Golden = 4, Frozen = 3, Lava = 2 } } },
		{ 5, "Gloop: 15 clones", ">0.7", { beast = "King Gloop", levels = with(gear(5), { Army = 5 }), level = 15, moves = M, kinds = kinds, clones = { Frozen = 9, Lava = 6 } } },
		{ 5, "Bonejaw: 18 clones", ">0.9", { beast = "Bonejaw", levels = gear(5), level = 17, moves = M, kinds = kinds, clones = { Frozen = 9, Lava = 9 } } },
		{ 5, "gear of level 4, 12 clones", "<0.02", { levels = gear(4), level = 15, moves = M, kinds = kinds, clones = { Frozen = 6, Lava = 6 } } },
		{ 5, "upgraded, but 15 clones", "<0.1", { levels = with(gear(5), { Army = 5 }), level = 17, moves = M, kinds = kinds, clones = { Frozen = 7, Lava = 8 } } },
		{ 5, "15 clones, all Lava", "<0.35", { levels = with(gear(5), { Army = 5 }), level = 17, moves = M, kinds = kinds, clones = { Lava = 15 } } },
		{ 5, "upgraded, 18 clones", ">0.45", { levels = gear(5), level = 17, moves = M, kinds = kinds, clones = { Frozen = 9, Lava = 9 } } },
		{ 5, "18 Frozen clones, trained two steps more", ">0.5", { levels = with(gear(5), { Training = 7 }), level = 17, moves = M, kinds = kinds, clones = { Frozen = 18 } } },
		{ 5, "upgraded, 18 clones, all Lava", ">0.95", { levels = gear(5), level = 17, moves = M, kinds = kinds, clones = { Lava = 18 } } },
		{ 5, "alone, upgraded", "<0.02", { levels = gear(5), level = 17, moves = M, evade = 0.75 } },
		{ 5, "alone, everything best, level 50", "<0.05", { levels = { Sword = 15, Health = 14 }, level = 50, moves = M, evade = 0.75 } },
		{ 5, "2 upgraded players, no clones", "<0.2", { levels = gear(5), level = 20, moves = M, evade = 0.65, players = 2 } },
		{ 5, "3 upgraded players, no clones", "<1.01", { levels = gear(5), level = 20, moves = M, evade = 0.65, players = 3 } },
		{ 5, "4 upgraded players, no clones", ">0.6", { levels = gear(5), level = 20, moves = M, evade = 0.65, players = 4 } },
		{ 5, "one with 9 clones and 2 friends", ">0.6", { levels = gear(5), level = 17, moves = M, evade = 0.55, players = 3, kinds = kinds, clones = { Frozen = 4, Lava = 5 } } },
	}
	local out, began = {}, os.clock()
	for _, row in ROWS do
		if ONLY and ONLY ~= row[1] then continue end
		local won, seconds, left = 0, 0, 0
		own, all = 0, 0
		for _ = 1, TRIES do
			local good, took, clones = fight(row[1], row[4])
			seconds += took
			if good then won += 1 left += clones end
		end
		local share, want = won / TRIES, tonumber(row[3]:sub(2))
		local fine = if row[3]:sub(1, 1) == ">" then share >= want else share <= want
		table.insert(out, string.format("%s level %d, %-36s won %3.0f%% (want %s), %3.0f s, %.1f clones left, players did %.0f%%", if fine then "ok " else "BAD", row[1], row[2], share * 100, row[3], seconds / TRIES, left / math.max(won, 1), own / math.max(all, 1) * 100))
		task.wait()
	end
	table.insert(out, string.format("%.0f s", os.clock() - began))
	return table.concat(out, "\n")
end)
box:Destroy()
return if ok then answer else "FAILED " .. tostring(answer)
