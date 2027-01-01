-- How long a player needs for everything, playing normally: python scripts/pace.py
-- Plays the real rules (Rules, Journey, Config) in Edit mode, second by second in thought: a player who
-- keeps to the journey, buys the next upgrade it names, runs to the best camp they can beat, fights,
-- and carries the cage home. Distances are the real ones; the fights follow times measured in Play.
local shared = game.ReplicatedStorage.Shared:Clone() -- fresh copies, so edits just synced count
shared.Parent = game.ServerStorage
local ok, answer = pcall(function()
	local Config, Journey, Powers, Rules = require(shared.Config), require(shared.Journey), require(shared.Powers), require(shared.Rules)
	local HOURS = 12

	-- for each home: how far the camps of each level are, the nearest first
	local homes = {}
	for index, home in Config.Homes do
		local camps = {}
		for _, place in Config.Places do
			if not Rules.counts(place.beast) then
				camps[place.beast] = { math.sqrt((home.x - place.x) ^ 2 + (home.z - place.z) ^ 2) * 1.15 }
				continue
			end
			camps[place.level] = camps[place.level] or {}
			table.insert(camps[place.level], math.sqrt((home.x - place.x) ^ 2 + (home.z - place.z) ^ 2) * 1.15) -- roads bend
		end
		for _, list in camps do table.sort(list) end
		homes[index] = camps
	end

	local function play(seed)
		local random = Random.new(seed)
		local camps = homes[(seed - 1) % #homes + 1]
		-- a player looks around, misses and takes detours: 10% extra for a good one, 60% for a slow one
		local Spare = 1.1 + 0.5 * random:NextNumber()
		local Shop = 1.5 + 4 * (Spare - 1.1) -- seconds for each purchase at the stands
		local profile, now, log, seen = Rules.newProfile(), 0, {}, {}
		local runs = {}
		local function got(kind, name, price)
			local id = kind .. "|" .. name
			if not seen[id] then
				seen[id] = true
				table.insert(log, { kind = kind, name = name, price = price or 0, at = now })
			end
		end
		local function pass(seconds)
			now += seconds
			profile.coins += Rules.income(profile) * seconds
		end
		local function muts()
			for _, clone in profile.clones do got("Mutation", clone.mut) end
			for _, clone in profile.clones do if clone.mut ~= "Normal" then got("Special clone", clone.mut .. " " .. clone.kind) end end
		end
		-- the strongest fight; the others work
		local function sort()
			table.sort(profile.clones, function(a, b)
				return Config.Mutations[a.mut].mult > Config.Mutations[b.mut].mult
			end)
			local army = Rules.slots(profile, "army")
			-- a new player puts one to work early
			if #profile.clones > 2 and #profile.clones <= army then army = #profile.clones - 1 end
			for index, clone in profile.clones do clone.job = if index <= army then "army" else "work" end
		end
		local function unlocks(level)
			for _, unlock in Journey.chapter(level).unlocks do
				got(if unlock.kind == "class" then "In the shop" elseif unlock.kind == "ult" then "Finishing move" else "Clone type", Journey.nameOf(unlock))
			end
		end
		-- seconds to beat a camp, or nil when it would be lost
		local function fight(level, beast)
			local camp, share = Config.Camps[level], if beast then Config.BeastPower[beast].share else 1
			local hp, damage = 0, 0
			for _, clone in profile.clones do
				if clone.job == "army" then
					local h, d = Rules.cloneStats(profile, clone)
					hp += h
					damage += d / Config.Kinds[clone.kind].rate
				end
			end
			-- hits and moves with a weapon; fists have no moves
			damage += Rules.swordDamage(profile) * Config.Hero * (if Rules.armed(profile) then 3 else Powers.Fists.mult / Powers.Fists.cooldown)
			local theirs, hurt = camp.guards * camp.hp, camp.guards * camp.damage * 0.75
			if camp.boss then
				theirs += camp.boss.hp
				hurt += camp.boss.damage * 2.5 -- its big moves
			end
			-- what they win back: those that are being hit at the same time (compare with scripts/fights.luau)
			local heal = camp.heal * math.min(camp.guards * 0.5, 3.5) + (if camp.boss then camp.boss.heal * Rules.bossHeal(Rules.count(profile, "army"), 1) else 0)
			theirs *= share hurt *= share heal *= share
			if damage <= heal * 1.02 then return nil end
			local seconds = theirs / (damage - heal)
			-- they fall one by one, so on average half of them still hit back
			local lost = hurt * seconds * 0.55
			if lost > (hp + Rules.health(profile) * 0.7) * 0.8 then return nil end
			return seconds * 1.1 + 2
		end
		local function addClone(kind, mut)
			local clone = Rules.addClone(profile, kind, mut)
			if not clone then
				-- no room: a stronger one takes the place of the weakest, which is sold
				local weak, at = nil, nil
				for index, each in profile.clones do
					if not weak or Config.Mutations[each.mut].mult < Config.Mutations[weak.mut].mult then weak, at = each, index end
				end
				if Config.Mutations[mut].mult > Config.Mutations[weak.mut].mult then
					profile.coins += Rules.sellValue(weak)
					table.remove(profile.clones, at)
					Rules.addClone(profile, kind, mut)
				else
					profile.coins += Rules.sellValue({ id = 0, kind = kind, mut = mut, job = "army" }) * 2
				end
			end
			muts()
		end
		local function buy(name)
			local price = Rules.upgradePrice(profile, name)
			if price and profile.coins >= price and Rules.buyUpgrade(profile, name) then
				got("Upgrade", `{Config.Upgrades[name].name} {profile.levels[name]}`, price)
				pass(Shop)
				return true
			end
			return false
		end
		-- A weapon is bought when it is in the shop: the first at once, a further one when it costs at most half of the
		-- coins, so that it never holds up the path.
		local function buyWeapon()
			for name, style in Powers.Styles do
				local enough = profile.coins * (if Rules.armed(profile) then 0.5 else 1) >= style.price
				if enough and (Rules.armed(profile) or name == "Sword") and Rules.buyStyle(profile, name) then
					got("Weapon", style.weapon, style.price)
					for _, move in style.moves do got("Move", Powers.Moves[move].name) end
					for _, ult in Powers.Ults do if ult.style == name then got("Finishing move", ult.name) end end
					pass(Shop)
				end
			end
		end
		local function shop()
			buyWeapon()
			for _ = 1, 60 do
				local did = false
				-- room is filled first: every clone fights or earns
				if Rules.freeJob(profile) then
					for _, kind in { "Tank", "Archer", "Brawler" } do
						local price = Rules.clonePrice(profile, kind)
						if Rules.unlocked(profile, kind) and profile.coins >= price and price < 60 + profile.coins * 0.4 then
							Rules.buyClone(profile, kind)
							got("Clone", kind, Config.Kinds[kind].price)
							pass(1.5)
							did = true
							break
						end
					end
				end
				local need = Journey.missing(profile.levels, math.min(profile.best + 1, #Config.Camps))
				if need then
					did = buy(need.upgrade) or did
				else -- past the advice: the cheapest
					local best, least = nil, math.huge
					for name in Config.Upgrades do
						local price = Rules.upgradePrice(profile, name)
						if price and price < least then best, least = name, price end
					end
					if best then did = buy(best) or did end
				end
				sort()
				if not did then break end
			end
		end

		pass(25) -- finding out how to move and where the machine is
		unlocks(0)
		for _ = 1, Config.FirstClones do
			Rules.buyClone(profile, "Brawler")
			pass(2)
		end
		got("Clone", "Brawler", 20)
		got("Mutation", "Normal")
		sort()
		local turn, lost, done = 0, 0, false
		local early = {} -- by level: seconds in which the path says "go" and the fight would be lost
		while now < HOURS * 3600 and not done do
			if profile.step == "egg" then -- the arrow leads there before anything else is bought
				Rules.buyEgg(profile, random:NextNumber(), random:NextNumber())
				got("Egg", "First mystery egg", Config.Egg.price)
				pass(8)
				muts()
			end
			shop()
			sort()
			local level = nil
			for try = math.min(profile.best + 1, #Config.Camps), 1, -1 do
				-- someone who keeps to the path first buys what it names
				if (try <= profile.best or not Journey.missing(profile.levels, try)) and (not Rules.overSea(try) or profile.coins >= Config.BoatPrice) and fight(try) then level = try break end
			end
			local beast = nil
			if profile.best >= 4 and level ~= 5 then
				for _, name in { "Bonejaw", "King Gloop" } do
					if fight(5, name) and (name == "King Gloop" or profile.coins >= Config.BoatPrice) then level, beast = 5, name break end
				end
			end
			if not level then
				pass(10)
				lost += 1
				if lost > 400 then break end
				continue
			end
			local next_ = profile.best + 1
			if next_ <= #Config.Camps and level < next_ and not Journey.missing(profile.levels, next_) then
				early[next_] = early[next_] or now
			elseif level == next_ and early[next_] then
				early[next_] = now - early[next_]
			end
			turn += 1
			local list = camps[beast or level]
			local far = list[(turn - 1) % math.min(#list, 3) + 1]
			pass(far / Config.RunSpeed * Spare)
			local boats = if Rules.overSea(level) and beast ~= "King Gloop" then 2 else 0
			profile.coins -= boats * Config.BoatPrice -- there and back; the camp pays before the way back
			pass((fight(level, beast) :: number) * Spare)
			local camp = Config.Camps[level]
			profile.coins += camp.clear * (if beast then Config.BeastPower[beast].share else 1) + camp.guards * camp.kill + (if camp.boss then camp.kill * 10 else 0)
			runs[level] = (runs[level] or 0) + 1
			if beast then got("Boss", beast) elseif level > profile.best then
				profile.best = level
				got("Camp", camp.name)
				unlocks(level)
			end
			Rules.questDid(profile)
			if profile.step == "egg" then got("Quest", "First quest") end
			pass(far / Config.CarryFree * Spare + 2)
			profile.pods += 1
			addClone(camp.kinds[random:NextInteger(1, #camp.kinds)], if beast then "Lava" else camp.pods[random:NextInteger(1, #camp.pods)])
			if Rules.startQuest(profile) then
				got("Quest", "First cage home")
				pass(15) -- the army window for the first time: the third clone goes to work
			end
			done = true
			for name, upgrade in Config.Upgrades do
				if profile.levels[name] < upgrade.max then done = false end
			end
			for name in Powers.Styles do if not Rules.hasStyle(profile, name) then done = false end end
			local galaxy = 0
			sort()
			for _, clone in profile.clones do if clone.job == "army" and clone.mut == "Galaxy" then galaxy += 1 end end
			if galaxy < Rules.slots(profile, "army") then done = false end
			if galaxy >= 18 then got("Goal", "18 Galaxy fighters") end
		end
		got("Goal", if done then "Everything" else "NOT EVERYTHING")
		return log, runs, early
	end

	-- several players, and for each thing the middle one of their times
	local times, order, tries = {}, {}, 40
	local all, soon = {}, {}
	for seed = 1, tries do
		local log, runs, early = play(seed)
		for level, seconds in early do
			soon[`level {level}`] = (soon[`level {level}`] or 0) + seconds / tries
		end
		all[seed] = runs
		for _, each in log do
			local id = each.kind .. "|" .. each.name
			if not times[id] then
				times[id] = { kind = each.kind, name = each.name, price = each.price, list = {} }
				table.insert(order, times[id])
			end
			table.insert(times[id].list, each.at)
		end
	end
	local out = {}
	for _, each in order do
		table.sort(each.list)
		local n = #each.list
		table.insert(out, { kind = each.kind, name = each.name, price = each.price, fast = each.list[math.max(1, math.floor(n * 0.1))], middle = each.list[math.ceil(n / 2)], slow = each.list[math.ceil(n * 0.9)], share = n / tries })
	end
	table.sort(out, function(a, b) return a.middle < b.middle end)
	-- what each thing gives and where it comes from, in words
	local about = {}
	local function start(level) return if level == 0 then "from the start" else "beat level " .. level end
	local weapons = {}
	for name, style in Powers.Styles do
		local camp = start(Journey.levelOf("class", name))
		about["Weapon|" .. style.weapon] = { style.line, `{camp}, then buy it in the shop` }
		about["In the shop|" .. style.weapon] = { `can be bought from now on, {style.price} coins`, camp }
		local moves, ult = {}, ""
		for _, id in style.moves do table.insert(moves, Powers.Moves[id].name) end
		for _, each in Powers.Ults do if each.style == name then ult = each.name end end
		weapons[style.order] = { weapon = style.weapon, class = style.name, line = style.line, level = Journey.levelOf("class", name), price = style.price, mult = style.attack.mult, cooldown = style.attack.cooldown, range = style.attack.range, moves = moves, ult = ult }
	end
	local fists = { weapon = "Fists", class = "everybody", line = "Free, from the start", level = 0, price = 0, mult = Powers.Fists.mult, cooldown = Powers.Fists.cooldown, range = Powers.Fists.range, moves = {}, ult = "" }
	for name, upgrade in Config.Upgrades do
		for level = 1, upgrade.max do
			local value = if upgrade.values then upgrade.values[level + 1] .. " places" elseif name == "Training" then `clones +{level * Config.TrainingStep * 100}% health and damage` elseif name == "Sword" then Rules.strengthAt(name, level) .. " damage a hit" else Rules.strengthAt(name, level) .. " health"
			about[`Upgrade|{upgrade.name} {level}`] = { value, "coins, at home or in town" }
		end
	end
	for kind, info in Config.Kinds do
		about["Clone|" .. kind] = { `{info.hp} health, {info.damage} damage`, "coins; +20% for each clone you have beyond three" }
		about[`Clone type|{kind} clones`] = { "can be bought from now on", start(Journey.levelOf("clone", kind)) }
	end
	local from = {}
	for level, camp in Config.Camps do
		about["Camp|" .. camp.name] = { `{camp.clear} coins each time`, `level {level}: {camp.guards} guards` .. (if camp.boss then " and a boss" else "") }
		for _, mut in camp.pods do from[mut] = (if from[mut] then from[mut] .. ", " else "cage in level ") .. level end
	end
	for _, odd in Config.Egg.odds do from[odd.mut] = (if from[odd.mut] then from[odd.mut] .. "; " else "") .. `egg {odd.chance}%` end
	for mut, info in Config.Mutations do
		about["Mutation|" .. mut] = { `x{info.mult} health, damage and coins`, from[mut] or "" }
		for kind in Config.Kinds do about[`Special clone|{mut} {kind}`] = { `x{info.mult} health, damage and coins`, from[mut] or "" } end
	end
	for name, ult in Powers.Ults do about["Finishing move|" .. ult.name] = { ult.line, if ult.style then "comes with the " .. Powers.Styles[ult.style].weapon else "beat level 5" } end
	for _, style in Powers.Styles do
		for _, move in style.moves do about["Move|" .. Powers.Moves[move].name] = { `ready again after {Powers.Moves[move].cooldown} s`, "comes with the " .. style.weapon .. (if move == style.moves[2] then ", at mastery " .. Powers.Mastery.second else "") } end
	end
	about["Egg|First mystery egg"] = { "a random special clone", `{Config.Egg.price} coins; the quest pays the first` }
	about["Quest|First quest"] = { `{Config.Quest.reward} coins, for the egg`, `beat {Config.Quest.camps} camps` }
	for name, power in Config.BeastPower do about["Boss|" .. name] = { if power.pods then "a Lava cage and coins" else "", `a boss with {math.round(power.share * 100)}% of the crater's strength` } end
	local chapters = {}
	for _, chapter in Journey.Chapters do
		local needs = {}
		for _, need in chapter.ready do table.insert(needs, `{Config.Upgrades[need.upgrade].name} {need.level}`) end
		table.insert(chapters, { level = chapter.level, camp = if chapter.level > 0 then Config.Camps[chapter.level].name else "The start", gives = Journey.words(chapter.level), needs = table.concat(needs, ", ") })
	end
	-- what a player on the normal path may never get: clones only an egg gives, and which beast they meet
	local extra = {}
	for _, odd in Config.Egg.odds do
		for kind in Config.Kinds do
			if not times[`Special clone|{odd.mut} {kind}`] then
				table.insert(extra, { kind = "Special clone", name = `{odd.mut} {kind}`, gives = about[`Special clone|{odd.mut} {kind}`][1], how = `an egg ({odd.chance}%, then one of the kinds you have)`, price = Config.Egg.price, level = Journey.levelOf("clone", kind) })
			end
		end
	end
	for _, name in Config.Beasts do
		if not times["Boss|" .. name] and name ~= Config.LastBeast then table.insert(extra, { kind = "Boss", name = name, gives = "a Galaxy cage and the crater's coins", how = "one of the level 5 places", level = 4 }) end
	end
	return game:GetService("HttpService"):JSONEncode({ weapons = weapons, fists = fists, extra = extra, items = out, camps = homes[1], runs = all[1], early = soon, about = about, chapters = chapters })
end)
shared:Destroy()
return if ok then answer else "FAILED " .. tostring(answer)
