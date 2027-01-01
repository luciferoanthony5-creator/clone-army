--!strict
-- Checks of the pure rules and the wire format. Set the attribute RunTests on
-- ServerScriptService and press Play, or run scripts/test.luau in Edit mode.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Journey = require(ReplicatedStorage.Shared.Journey)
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
	["a whole army needs a while to beat a player, one clone hits as before"] = function()
		local taken = Rules.armyDamage(9, 800, 0, 0, 100)
		check(taken == 9 * Config.Duel.share)
		for _, health in { 100, 800 } do
			local now, left, at, lost = 100, 0, 0, 0
			while lost < health and now < 200 do -- 18 Galaxy clones, each about once a second
				now += 1 / 18
				local hit, rest = Rules.armyDamage(190, health, left, at, now)
				if hit >= 1 then
					lost, left, at = lost + hit, rest, now
				end
			end
			check(now - 100 > 10 and now - 100 < 14, `{health} health last {now - 100} s`)
		end
	end,
	["someone thrown up comes down again, and bounces once after a spike"] = function()
		local air = Powers.Air
		local arc = { at = 10, from = 0, speed = 44, bounce = 0 }
		local lasts = Rules.arcTime(arc)
		check(lasts > 1 and lasts < 1.6, `in the air for {lasts} s`)
		check(Rules.arcHeight(arc, 10 + lasts / 2) > 12)
		check(Rules.arcHeight(arc, 10 + lasts + 0.01) == 0 and Rules.arcHeight(nil, 5) == 0)
		local down = { at = 0, from = 12, speed = air.spike, bounce = air.bounce }
		local whole = Rules.arcTime(down)
		local first = whole - 2 * air.bounce / air.gravity
		check(first > 0 and first < 0.2 and Rules.arcHeight(down, first) < 0.01)
		check(Rules.arcHeight(down, first + air.bounce / air.gravity) > 7)
		check(Rules.arcHeight(down, whole + 0.01) == 0)
	end,
	["each hit in the air ends higher than the last"] = function()
		local high, now = 6, 0
		for _ = 1, 3 do
			local arc = { at = now, from = high, speed = Powers.Air.lift, bounce = 0 }
			now += Powers.Styles.Sword.attack.cooldown
			local after = Rules.arcHeight(arc, now)
			check(after > high + 1 and after < high + 5, `{high} to {after}`)
			high = after
		end
	end,
	["a block takes most of a blow until the guard breaks"] = function()
		local damage, guard = Rules.blocked(20, 100, 1)
		check(math.abs(damage - 20 * (1 - Powers.Guard.keeps)) < 0.01 and guard < 1 and guard > 0)
		local count = 0
		repeat
			damage, guard = Rules.blocked(20, 100, guard)
			count += 1
		until guard <= 0 or count > 9
		check(count < 5 and damage == 20, "a broken guard stops nothing")
		check(Rules.blocked(20, 100, 1, true) > Rules.blocked(20, 100, 1), "a boss's big move")
	end,
	["energy pays for some dashes or moves in a row, comes back, and never goes over the top"] = function()
		local energy = Powers.Energy
		check(Rules.energy(0, 1) == energy.refill and Rules.energy(energy.most, 9) == energy.most)
		check(Rules.energy(50, -3) == 50, "a clock that jumps back takes nothing")
		local dashes = energy.most // Powers.Dash.energy
		check(dashes >= 4 and dashes <= 8, dashes)
		check(
			energy.moves[1] + energy.moves[2] + 2 * Powers.Dash.energy <= energy.most,
			"both moves and a way out"
		)
	end,
	["holding the button is not much better than tapping it"] = function()
		local wait = Powers.Styles.Sword.attack.cooldown
		local combo, hits = Powers.Combo, Powers.Hits
		local tapped = (combo.hits - 1 + combo.last) / (wait * (combo.hits - 1 + combo.rest))
		local held = hits.heavy.mult / (Powers.Heavy.full + 0.2)
		check(held < tapped * 1.25, `{held} against {tapped}`)
		for name, hit in hits do
			check(hit.mult / (wait * hit.wait) < tapped * 2.2, name)
		end
	end,
	["the camera shake is saved like the volumes"] = function()
		local profile = Rules.newProfile()
		check(Rules.setVolume(profile, "Shake", 0.3))
		Rules.repair(profile)
		check(profile.volume.Shake == 0.3)
		profile.volume = { Music = 0.5, Effects = 1 } :: any -- a save from before
		Rules.repair(profile)
		check(profile.volume.Shake == 1 and profile.volume.Music == 0.5)
	end,
	["in the live game only the owner and named testers get the test tools"] = function()
		check(Config.isNamedTester(game.CreatorId))
		check(not Config.isNamedTester(1) and not Config.isNamedTester(0))
	end,
	["a new player starts alone and without coins"] = function()
		local profile = Rules.newProfile()
		check(profile.coins == 0 and #profile.clones == 0)
		check(not Rules.buyClone(profile, "Brawler") and not Rules.buyUpgrade(profile, "Sword"))
		Rules.repair(profile)
		check(profile.coins == 0)
	end,
	["a boat is needed for the camps that count across the sea, and clones keep out of the water"] = function()
		for level = 1, #Config.Camps do
			check(Rules.overSea(level) == (level >= 4), level)
		end
		local profile = Rules.newProfile()
		profile.best, profile.step, profile.coins = 3, "done", 0
		for _, need in (Journey.chapter(4) :: Journey.Chapter).ready do
			profile.levels[need.upgrade] = need.level
		end
		check(string.find(Rules.nextStep(profile), "boat"), Rules.nextStep(profile))
		profile.coins = Config.BoatPrice
		check(not string.find(Rules.nextStep(profile), "boat"))
		check(
			Config.BoatPrice * 2 < Config.Camps[4].clear,
			"a camp over there pays for the way there and back"
		)
		for index, dock in Rules.docks() do
			local other = Rules.docks()[if index % 2 == 1 then index + 1 else index - 1]
			local tip, middle = dock.at + dock.way * Config.Dock, dock.at:Lerp(other.at, 0.5)
			check(Rules.dry(tip.X, tip.Z) and not Rules.dry(middle.X, middle.Z), index)
			check(Rules.landOf(dock.at.X, dock.at.Z) ~= Rules.landOf(other.at.X, other.at.Z))
		end
		for _, home in Config.Homes do
			check(Rules.dry(home.x, home.z) and Rules.landOf(home.x, home.z) == 0)
		end
		for _, place in Config.Places do
			check(Rules.dry(place.x, place.z), `camp at {place.x}, {place.z} in the sea`)
		end
	end,
	["every camp is tougher than the one before, and only the last beast counts"] = function()
		local last = { hp = 0, damage = 0, heal = 0 }
		for level = 1, #Config.Camps do
			local now = Rules.guardStats(level, "Brawler")
			check(now.hp > last.hp and now.damage > last.damage and now.heal > last.heal, level)
			last = now
		end
		local counting = 0
		for _, name in Config.Beasts do
			counting += if Rules.counts(name) then 1 else 0
			check(Rules.bossStats(name).hp <= Rules.bossStats(Config.LastBeast).hp, name)
		end
		check(counting == 1 and Rules.counts(nil))
		check(Rules.bossHeal(0, 1) == 1 and Rules.bossHeal(99, 9) == Config.BossHeal.least)
		check(
			Rules.bossHeal(18, 1) < Rules.bossHeal(15, 1)
				and Rules.bossHeal(0, 4) <= Rules.bossHeal(15, 1)
		)
	end,
	["locked types cannot be bought"] = function()
		local profile = Rules.newProfile()
		profile.coins = 1e6
		check(not Rules.buyClone(profile, "Tank"))
		profile.best = 3
		check(Rules.buyClone(profile, "Tank"))
		check(not Rules.buyClone(profile, "Nonsense"))
	end,
	["three soldiers come along, the others stay at home, and a full camp refuses without charge"] = function()
		local profile = Rules.newProfile()
		profile.coins, profile.levels.Army = 1e6, 3
		for _ = 1, 5 do
			check(Rules.buyClone(profile, "Brawler"))
		end
		check(Rules.count(profile, "army") == Config.Party and Rules.count(profile, "home") == 2)
		local coins = profile.coins
		check(not Rules.buyClone(profile, "Brawler") and profile.coins == coins)
	end,
	["whoever comes along takes the place of the weakest"] = function()
		local profile = Rules.newProfile()
		profile.levels.Army = 3
		for _ = 1, 5 do
			Rules.addClone(profile, "Brawler", "Normal")
		end
		profile.clones[1].sword, profile.clones[3].sword = 4, 4
		check(Rules.setJob(profile, 5, "army"))
		check(Rules.count(profile, "army") == Config.Party and profile.clones[2].job == "home")
		check(Rules.setJob(profile, 1, "home") and Rules.count(profile, "army") == 2)
		check(not Rules.setJob(profile, 99, "army") and not Rules.setJob(profile, 1, "king"))
	end,
	["a soldier is equal to the player on joining, then each grows alone"] = function()
		local profile = Rules.newProfile()
		profile.xp, profile.levels.Sword, profile.levels.Health = Rules.xpFor(7), 5, 4
		local clone = check(Rules.addClone(profile, "Brawler", "Normal"))
		local hp, blow = Rules.cloneStats(clone)
		check(hp == Rules.health(profile) and Rules.level(clone) == 7)
		local mine = Rules.swordDamage(profile) * Config.Hero / Config.Sword.cooldown
		check(math.abs(blow / Config.Kinds.Brawler.rate - mine) < 0.01, "the same damage a second")
		profile.xp = Rules.xpFor(9)
		check(Rules.level(clone) == 7, "the player alone has learned")
		Rules.addXp(clone, Rules.xpFor(10))
		check(Rules.level(clone) >= 10 and Rules.level(profile) == 9)
		local rare = check(Rules.addClone(profile, "Brawler", "Galaxy"))
		check(Rules.cloneStats(rare) < Rules.health(profile) * 1.5, "rare is an edge, not an army")
	end,
	["training costs coins, lifts the weaker side, and ends"] = function()
		local profile = Rules.newProfile()
		local clone = check(Rules.addClone(profile, "Tank", "Normal"))
		check(not Rules.train(profile, clone.id), "no coins")
		profile.coins = 1e9
		local steps = 0
		while Rules.train(profile, clone.id) do
			steps += 1
			check(steps < 100 and math.abs(clone.sword - clone.health) <= 1)
		end
		check(steps == Config.Upgrades.Sword.max + Config.Upgrades.Health.max)
		check(not Rules.train(profile, 99))
	end,
	["a save from the time of armies keeps every clone and gets coins back"] = function()
		local saved: any = Rules.newProfile()
		saved.coins, saved.best = 10, 3
		saved.levels = { Army = 2, Work = 2, Training = 1, Sword = 4, Health = 4 }
		for id = 1, 9 do
			local mut, job =
				if id > 6 then "Golden" else "Normal", if id < 9 then "army" else "work"
			saved.clones[id] = { id = id, kind = "Brawler", mut = mut, job = job }
		end
		check(Rules.refund(saved) == 70 + 154 + 110 and saved.coins == 344)
		check(Rules.refund(saved) == 0 and saved.coins == 344, "only once")
		Rules.repair(saved)
		Rules.fitParty(saved)
		check(#saved.clones == 9 and saved.levels.Work == nil)
		check(Rules.count(saved, "army") == Config.Party and Rules.count(saved, "home") == 6)
		check(
			saved.clones[7].job == "army" and saved.clones[8].job == "army",
			"the best come along"
		)
		check(saved.clones[1].sword == 4 and not Rules.addClone(saved, "Brawler", "Normal"))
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
		check(profile.levels.Army == Config.Upgrades.Army.max and Rules.room(profile) == 8)
		check(not Rules.buyUpgrade(profile, "Army") and not Rules.buyUpgrade(profile, "Nope"))
	end,
	["buying and selling never makes money, and one clone always stays"] = function()
		local profile = Rules.newProfile()
		profile.coins, profile.best = 10000, 1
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
		profile.coins, profile.best = -5, 1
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
	["styles and finishing moves unlock, and a save cannot hold what it has not"] = function()
		local profile = Rules.newProfile()
		for name in Powers.Styles do
			check(not Rules.hasStyle(profile, name), name .. " is not there from the start")
		end
		check(not Rules.hasUlt(profile, "SkyCut") and not Rules.hasUlt(profile, "BlackSun"))
		check(not Rules.hasStyle(profile, 3) and not Rules.hasUlt(profile, "Nope"))
		profile.style, profile.ult = "Wizard", "BlackSun"
		Rules.repair(profile)
		check(not Rules.armed(profile) and not Rules.hasUlt(profile, profile.ult))
		check(profile.power == 0)
		profile.power = 500 -- a full finishing move is the most a save can hold
		profile.best, profile.ults = 4, { BlackSun = true }
		profile.classes = { Wizard = true, Giant = true }
		profile.style, profile.ult = "Wizard", "BlackSun"
		Rules.repair(profile)
		check(profile.style == "Wizard" and profile.ult == "BlackSun" and profile.power == 100)
		check(Rules.hasUlt(profile, "GiantYou") and Rules.hasUlt(profile, "StarFall"))
		profile.ults = {}
		check(not Rules.hasUlt(profile, "BlackSun"))
		profile.best = 5
		check(Rules.hasUlt(profile, "BlackSun"), "beating the crater gives it")
		for name, style in Powers.Styles do
			check(#style.moves == 2 and Powers.Moves[style.moves[1]], name)
		end
	end,
	["the journey gives everything once, in order, and names each next step"] = function()
		local given = {}
		for index, chapter in Journey.Chapters do
			check(chapter.level == index - 1 and #chapter.unlocks > 0)
			for _, unlock in chapter.unlocks do
				local id = unlock.kind .. unlock.name
				check(not given[id], id .. " twice")
				given[id] = true
			end
			for _, need in chapter.ready do
				local upgrade = (Config.Upgrades :: any)[need.upgrade]
				check(upgrade and need.level <= upgrade.max, need.upgrade)
				local before = if index > 1 then Journey.Chapters[index - 1].ready else {}
				for _, old in before do
					check(old.upgrade ~= need.upgrade or old.level <= need.level, "never back")
				end
			end
		end
		check(#Journey.Chapters == #Config.Camps + 1)
		for name in Powers.Styles do
			check(given["class" .. name], name)
		end
		for kind in Config.Kinds :: any do
			check(given["clone" .. kind], kind)
		end
		for name, ult in Powers.Ults do
			check(given["ult" .. name] or Powers.Styles[ult.style], name)
		end
		-- whoever follows the words gets through all of it
		local profile, guard = Rules.newProfile(), 0
		profile.step = "done"
		profile.coins = Config.BoatPrice
		while profile.best < #Config.Camps do
			guard += 1
			check(guard < 100)
			local need = Journey.missing(profile.levels, profile.best + 1)
			local words = Rules.nextStep(profile)
			if need then
				check(
					string.find(words, (Config.Upgrades :: any)[need.upgrade].name, 1, true),
					words
				)
				profile.levels[need.upgrade] += 1
			else
				check(string.find(words, "Beat", 1, true), words)
				profile.best += 1
			end
		end
		check(string.find(Rules.nextStep(profile), "Every upgrade"))
	end,
	["weapons come from the shop: first the camp, then the coins"] = function()
		local profile = Rules.newProfile()
		profile.coins = 1e6
		for name, style in Powers.Styles do
			local level = Journey.levelOf("class", name) :: number
			check(level > 0 and style.price > 0, name)
			profile.best = level - 1
			check(not Rules.buyStyle(profile, name), name .. " before its camp")
			profile.best, profile.coins = level, style.price - 1
			check(not Rules.buyStyle(profile, name), name .. " without the coins")
			profile.coins = style.price
			check(Rules.buyStyle(profile, name) and profile.coins == 0, name)
			check(Rules.armed(profile) and profile.style == name)
			check(Rules.hasUlt(profile, profile.ult), "its finishing move is ready to use")
			profile.coins = 1e6
			check(not Rules.buyStyle(profile, name) and profile.coins == 1e6, "never twice")
		end
		check(not Rules.buyStyle(profile, "Nope") and not Rules.buyStyle(profile, 3))
		local first = Rules.newProfile()
		first.best, first.step, first.coins = 1, "quest", Powers.Styles.Sword.price
		for _ = 1, 3 do
			Rules.addClone(first, "Brawler", "Normal")
		end
		check(
			Rules.goal(first, false) == "shop",
			"the ribbon says when the first one can be bought"
		)
		Rules.buyStyle(first, "Sword")
		check(Rules.goal(first, false) ~= "shop")
	end,
	["hands hold a weapon, fists or nothing"] = function()
		local profile = Rules.newProfile()
		check(Rules.handFor(profile, "weapon") == "fists", "no weapon to draw")
		check(Rules.handFor(profile, "empty") == "empty")
		Rules.giveStyle(profile, "Sword")
		for _, hand in { "weapon", "fists", "empty" } do
			check(Rules.handFor(profile, hand) == hand, hand)
		end
		check(Rules.handFor(profile, 7) == "fists" and Rules.handFor(profile, nil) == "fists")
		Rules.giveStyle(profile, "Giant")
		check(Rules.handFor(profile, "fists") == "weapon", "the Giant's fists are its weapon")
		check(Rules.handFor(profile, "empty") == "empty")
	end,
	["saves from before the shop keep every weapon they had"] = function()
		local had = { Sword = 0, Archer = 1, Giant = 2, Tank = 3, Wizard = 4 }
		for best = 0, #Config.Camps do
			local saved: any = Rules.newProfile()
			saved.best, saved.shop, saved.classes, saved.style = best, nil, nil, "Sword"
			for _ = 1, 2 do -- and only once
				Rules.keepClasses(saved)
				Rules.keepWeapons(saved)
				Rules.repair(saved)
			end
			for name, level in had do
				check(Rules.hasStyle(saved, name) == (best >= level), `{name} at {best}`)
			end
			check(Rules.armed(saved) and saved.style == "Sword" and saved.ult == "SkyCut")
		end
		local new: any = Rules.newProfile()
		Rules.keepWeapons(new)
		check(not Rules.armed(new), "a new player earns them")
	end,
	["whoever had the Wizard before the journey keeps it"] = function()
		local old: any = { best = 3 }
		Rules.keepClasses(old)
		check(old.classes.Wizard and old.journey == 1)
		local profile = Rules.newProfile()
		Rules.keepWeapons(old)
		profile.best, profile.classes, profile.style = 3, old.classes, "Wizard"
		Rules.repair(profile)
		check(profile.style == "Wizard" and Rules.hasUlt(profile, "StarFall"))
		local fresh: any = Rules.newProfile()
		fresh.best = 3
		Rules.keepClasses(fresh)
		check(not Rules.hasStyle(fresh, "Wizard"), "new players get it after level 4")
		local low: any = { best = 2 }
		Rules.keepClasses(low)
		check(low.classes == nil)
	end,
	["a raid costs three crates, then one, and its record is kept"] = function()
		local profile = Rules.newProfile()
		profile.best, profile.step, profile.classes.Sword = Config.Raid.key, "done", true
		check(Rules.goal(profile, true, 1) == "home", "a small crate goes home")
		check(Rules.goal(profile, true, Config.Raid.key) == "gate")
		check(Rules.raidPrice(profile, "King Gloop") == 3)
		Rules.raidWon(profile, "King Gloop", 300.7)
		Rules.raidWon(profile, "King Gloop", 400)
		Rules.repair(profile)
		local record = profile.raids["King Gloop"]
		check(record.wins == 2 and record.best == 300)
		check(Rules.raidPrice(profile, "King Gloop") == 1)
		check(Rules.goal(profile, true, Config.Raid.key) == "home", "the way to it is shown once")
	end,
	["raids lie on dry land of their own, where positions can still be sent"] = function()
		local z = Config.Deep + 350
		check(Rules.inRaid(z) and Rules.inRaid(-z) and not Rules.inRaid(Config.Deep))
		check(
			Rules.dry(0, z)
				and Rules.landOf(0, z) == Rules.landOf(900, -z)
				and Rules.landOf(0, z) ~= 0
		)
		check(z + Config.Raid.boss < 2700)
		for _, room in Config.Raid.rooms do
			check(
				math.sqrt(Config.Raid.long ^ 2 + Config.Raid.wide ^ 2) / 2 < Config.CampLeash
					and #room > 0
			)
		end
	end,
	["the goal walks through the loop"] = function()
		local profile = Rules.newProfile()
		local goal, _, level = Rules.goal(profile, false)
		check(goal == "camp" and level == 1, "alone to the first camp")
		profile.best = 1
		check(Rules.goal(profile, false) == "camp", "its crate")
		check(Rules.goal(profile, true) == "home")
		profile.best = 5
		profile.step = "done"
		check(select(3, Rules.goal(profile, false)) == 5)
	end,
	["the guide stops after the first cage and returns for the first egg"] = function()
		local profile = Rules.newProfile()
		Rules.giveStyle(profile, "Sword") -- else the shop comes first
		profile.coins = 1000
		Rules.addClone(profile, "Brawler", "Normal")
		check(not Rules.startQuest(profile), "no quest before a camp is beaten")
		check(not Rules.questDid(profile) and profile.did.camps == 0)
		profile.best = 1
		check(Rules.goal(profile, false) == "camp") -- its cage
		check(Rules.startQuest(profile) and not Rules.startQuest(profile))
		check(Rules.goal(profile, false) == "none")
		for _ = 2, Config.Quest.camps do
			check(not Rules.questDid(profile))
		end
		profile.coins = 0
		check(Rules.questDid(profile) and not Rules.questDid(profile))
		check(profile.coins == Config.Egg.price, "the reward buys exactly one egg")
		check(Rules.goal(profile, false) == "egg")
		check(Rules.buyEgg(profile, 0, 0) and profile.coins == 0)
		local goal, words = Rules.goal(profile, false)
		check(goal == "none" and profile.step == "done")
		check(string.find(words, "Log Fort"), "from here on it names the next step: " .. words)
		check(not Rules.buyEgg(profile, 0, 0))
	end,
	["experience makes levels, levels make stronger, and older saves only gain"] = function()
		local profile, rule = Rules.newProfile(), Config.Level
		check(Rules.level(profile) == 1)
		check(
			Rules.addXp(profile, rule.guard[1] * 3 + rule.clear[1]) == 2,
			"the first camp gives a level"
		)
		check(Rules.swordDamage(profile) > 5 and Rules.health(profile) > 100)
		for level = 1, rule.most do
			profile.xp = Rules.xpFor(level)
			local now, part = Rules.level(profile)
			check(now == level and (part == 0 or level == rule.most), level)
		end
		check(
			not Rules.addXp(profile, 1e9) and Rules.level(profile) == rule.most,
			"not past the top"
		)
		check(#rule.guard == #Config.Camps and #rule.clear == #Config.Camps)
		local saved: any = Rules.newProfile()
		saved.xp, saved.best, saved.levels.Sword = nil, 3, 4
		local plain = Rules.strengthAt("Sword", 4)
		Rules.startXp(saved)
		Rules.repair(saved)
		check(Rules.level(saved) == 10 and Rules.swordDamage(saved) > plain)
		saved.xp = 20
		Rules.startXp(saved)
		check(saved.xp == 20, "only once")
	end,
	["use of a weapon opens its second move, and older saves keep theirs"] = function()
		local profile, rule = Rules.newProfile(), Powers.Mastery
		Rules.giveStyle(profile, "Sword")
		check(Rules.hasMove(profile, 1) and not Rules.hasMove(profile, 2))
		for _ = 1, rule.hits[rule.second] - 1 do
			Rules.useWeapon(profile)
		end
		check(not Rules.hasMove(profile, 2) and Rules.useWeapon(profile) == rule.second)
		check(Rules.hasMove(profile, 2) and Rules.moveCost(profile, 2) == Powers.Energy.moves[2])
		for _ = 1, rule.hits[#rule.hits] * 2 do
			Rules.useWeapon(profile)
		end
		check(
			Rules.mastery(profile, "Sword") == #rule.hits
				and profile.mastery.Sword == rule.hits[#rule.hits]
		)
		check(Rules.moveCost(profile, 2) < Powers.Energy.moves[2], "a master pays less")
		for best = 0, #Config.Camps do -- every class an older save has keeps both moves
			local saved: any = Rules.newProfile()
			saved.best, saved.mastery, saved.shop = best, nil, nil
			Rules.keepWeapons(saved)
			Rules.startMastery(saved)
			Rules.repair(saved)
			for name in Powers.Styles do
				saved.style = name
				check(Rules.hasMove(saved, 2) == Rules.hasStyle(saved, name), name)
			end
		end
		local new: any = Rules.newProfile()
		Rules.startMastery(new)
		check(not Rules.hasMove(new, 2), "a new player learns it")
	end,
	["health grows with its upgrade, also in an older save"] = function()
		local profile = Rules.newProfile()
		check(Rules.health(profile) == Config.Health.first[1])
		profile.coins = 1e6
		check(Rules.buyUpgrade(profile, "Health"))
		check(Rules.health(profile) == Config.Health.first[2])
		profile.levels.Health = nil :: any
		Rules.repair(profile)
		check(Rules.health(profile) == Config.Health.first[1])
	end,
	["a new player starts weak, and older saves keep their strength"] = function()
		local profile = Rules.newProfile()
		check(Rules.swordDamage(profile) == 5 and Rules.health(profile) == 100)
		local spent, last = 0, 0
		profile.coins = 1e9
		for _, name in { "Sword", "Health" } do
			last = 0
			while Rules.upgradePrice(profile, name) do
				local price = Rules.upgradePrice(profile, name) :: number
				check(price > last, `{name} costs {price} after {last}`)
				last = price
				if Rules.strengthAt(name, profile.levels[name]) < (Config :: any)[name].full then
					spent += price
				end
				local before = Rules.strengthAt(name, profile.levels[name])
				check(Rules.buyUpgrade(profile, name))
				check(Rules.strengthAt(name, profile.levels[name]) > before)
			end
		end
		check(spent > 300 and spent < 500, `the first steps cost {spent}`)
		check(Rules.swordDamage(profile) == 84 and Rules.health(profile) == 800)
		for level = 0, 10 do -- what a save from before had at each level
			local saved: any = Rules.newProfile()
			saved.scale, saved.levels.Sword, saved.levels.Health = nil, level, level
			for _ = 1, 2 do -- only once
				Rules.rescale(saved)
				Rules.repair(saved)
			end
			check(Rules.swordDamage(saved) == 14 + 7 * level)
			check(Rules.health(saved) == 200 + 60 * level)
		end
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
			check(profile.did.camps == 0)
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
		for _ = 1, 2 do
			Rules.addClone(profile, "Brawler", "Normal")
		end
		profile.coins = 1e6
		for _ = 1, 2 do
			local got = check(Rules.buyEgg(profile, 0, 0))
			check(got.out == "Normal Brawler" and #profile.clones == 2)
		end
		local before = profile.coins
		local got = check(Rules.buyEgg(profile, 0, 0)) -- full of soldiers just as rare
		check(not got.out and got.coins > 0 and profile.coins < before and #profile.clones == 2)
	end,
	["the shop hub is the only safe place, and no hit on a player is too hard"] = function()
		check(Rules.inTown(Config.Town.x, Config.Town.z + 50))
		for _, home in Config.Homes do
			check(not Rules.inTown(home.x, home.z))
		end
		check(Rules.duelDamage(14, 200) == 14 * Config.Duel.share)
		check(Rules.duelDamage(1e6, 200) == 200 * Config.Duel.most)
		check(Rules.duelDamage(1e6, 200, true) == 200 * Config.Duel.mostUlt)
	end,
	["in the arena everybody is equally strong, and no clone gets in"] = function()
		local arena = Config.Arena
		check(Rules.inArena(arena.x, arena.z + arena.r - 1))
		check(not Rules.inArena(arena.x, arena.z - arena.r - 1))
		check(not Rules.inTown(arena.x - arena.r, arena.z))
		for _, home in Config.Homes do
			check(not Rules.inArena(home.x, home.z, arena.wall + 50), "too near a home")
		end
		for _, strong in { 5, 14, 220 } do -- a new player and one who has everything
			check(Rules.arenaDamage(strong, strong, 100) == 100 * arena.hit)
			check(Rules.arenaDamage(strong * 100, strong, 1700) == 1700 * Config.Duel.most)
			check(Rules.arenaDamage(strong * 100, strong, 1700, true) == 1700 * Config.Duel.mostUlt)
		end
		for _, off in { { 0, 0 }, { 5, 9 }, { -43, 2 }, { 55, 0 } } do
			local x, z = Rules.outOfArena(arena.x + off[1], arena.z + off[2])
			check(not Rules.inArena(x, z, arena.wall - 0.1), "a clone in the arena")
		end
		local x, z = Rules.outOfArena(0, 0)
		check(x == 0 and z == 0, "moved a clone that is far away")
	end,
	["weapons meet only in time, in reach and in front"] = function()
		local swing = { at = 10, x = 0, z = 0, dx = 0, dz = 1, reach = 11 }
		check(Rules.meets(swing, 0, 9, 10.1) and Rules.meets(swing, 5, 8, 10.1))
		check(not Rules.meets(swing, 0, 9, 10.5), "too late")
		check(not Rules.meets(swing, 0, 20, 10.1), "too far")
		check(not Rules.meets(swing, 0, -9, 10.1), "behind")
		check(not Rules.meets(nil, 0, 0, 10))
	end,
	["danger marks cover what they show"] = function()
		local circle = { x = 10, z = 0, r = 8 }
		check(Rules.inMark(circle, 17, 0) and not Rules.inMark(circle, 19, 0))
		local fan = { x = 0, z = 0, r = 50, dx = 0, dz = 1, wide = 0.5 }
		check(Rules.inMark(fan, 0, 45) and Rules.inMark(fan, 10, 30))
		check(not Rules.inMark(fan, 30, 30) and not Rules.inMark(fan, 0, -20))
		check(not Rules.inMark(fan, 0, 51))
		local strip = { x = 0, z = 0, r = 40, dx = 1, dz = 0, across = 9 }
		check(Rules.inMark(strip, 38, 8) and not Rules.inMark(strip, 38, 10))
		check(not Rules.inMark(strip, -10, 0) and not Rules.inMark(strip, 41, 0))
		local ring = { x = 0, z = 0, r = 36, inner = 15 }
		check(Rules.inMark(ring, 20, 0) and not Rules.inMark(ring, 10, 0))
		local seen = {}
		for _, name in Config.Beasts do
			check(#Config.BeastMoves[name] >= 3, name)
			for _, move in Config.BeastMoves[name] do
				check(not seen[move.name], "two bosses share " .. move.name)
				seen[move.name] = true
			end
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
	["the arrow leads every home to every camp and back without climbing or swimming"] = function()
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
		local began = os.clock()
		local function walk(from: Vector3, to: Vector3): number
			local at, steps = from, 0
			local height = Land.walk(at.X, at.Z)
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
				local now = Land.walk(at.X, at.Z)
				check(
					(now - height) / (at - before).Magnitude < steepest,
					`too steep at {at} from {from} to {to}`
				)
				height = now
				for _, place in places do
					if (place.frame.Position * flat - at).Magnitude > place.radius * 1.5 + 9 then
						continue
					end
					local a = place.frame:PointToObjectSpace(before)
					local b = place.frame:PointToObjectSpace(at)
					local r = place.radius
					local was = math.max(math.abs(a.X), math.abs(a.Z)) < r
					if was ~= (math.max(math.abs(b.X), math.abs(b.Z)) < r) then
						local open = b.Z > 0 and math.abs(b.X) < r * 0.5
						check(open, `through a wall at {at} from {from} to {to}`)
					end
				end
				for _, barrier in Config.Barriers do
					if Rules.gapTo(barrier, at.X, at.Z) < -6 then
						local half = if barrier.kind == "water" then Config.Bridge.half else 25
						check(
							Rules.trailGap(barrier, at.X, at.Z) < half,
							`through {barrier.name} at {at} from {from} to {to}`
						)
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
					if #problems >= 5 then
						continue -- lost walks are slow, and these say enough
					elseif os.clock() - began > 50 then
						table.insert(problems, `too slow: stopped at place {index}`)
						break
					end
					local ok, problem = pcall(walk, trip[1], trip[2])
					if not ok then
						table.insert(problems, tostring(problem))
					end
				end
			end
		end
		check(#problems == 0, table.concat(problems, "\n"))
	end,
	["easy camps lie before the first mountains, near every home, and nothing overlaps"] = function()
		local taken = {}
		for _, home in Config.Homes do
			local best = math.huge
			for _, place in Config.Places do
				if place.level == 1 then
					local far = (Rules.placeAt(place) - Vector3.new(home.x, 8, home.z)).Magnitude
					best = math.min(best, far)
				end
			end
			check(best > 110 and best < 680, "easy camp at " .. best)
			table.insert(taken, { at = Vector3.new(home.x, 0, home.z), r = 47 })
		end
		local town = Config.Town
		table.insert(taken, { at = Vector3.new(town.x, 0, town.z), r = Config.TownSize })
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
	["mountains cannot be climbed beside their trails"] = function()
		for _, barrier in Config.Barriers do
			if barrier.kind == "mountain" and barrier.line then
				for z = -Config.Deep, Config.Deep, 20 do
					local steepest, last = 0, nil
					local middle = 0 -- of the range at this height of the map
					while Rules.sideOf(barrier, middle, z) < 0 do
						middle += 8
					end
					while Rules.sideOf(barrier, middle, z) > 0 do
						middle -= 8
					end
					if
						Rules.gapTo(Config.Sea, middle - 60, z) < 90
						or Rules.gapTo(Config.Sea, middle + 60, z) < 90
					then
						continue -- cliffs over the water
					end
					for x = middle - 190, middle + 190, 4 do
						local h = Land.at(x, z)
						steepest = math.max(steepest, if last then (h - last) / 4 else 0)
						last = h
					end
					local near = math.huge
					for x = middle - 100, middle + 100, 10 do
						near = math.min(near, Rules.trailGap(barrier, x, z))
					end
					check(
						near < 60 or steepest > math.tan(math.rad(Config.SteepestWalk)),
						`{barrier.name} can be climbed at z {z}: {steepest}`
					)
				end
			end
		end
	end,
	["every bridge meets the ground at both ends"] = function()
		for _, barrier in Config.Barriers do
			if barrier.kind ~= "water" then
				continue
			end
			for _, trail in barrier.trails do
				for _, tip in { trail[1], trail[#trail] } do
					local step = barrier.water + Config.Bridge.over - Land.at(tip[1], tip[2])
					check(step > -1 and step < 2, `{barrier.name}: a step of {step} at {tip[1]}`)
				end
			end
		end
	end,
	["a boat can sail from every dock to every other, and the border lies in the water"] = function()
		for a, dock in Rules.docks() do
			local out = Config.Dock + Config.Boat.long / 2 + 5
			local start = dock.at + dock.way * out
			local angle = math.atan2(-dock.way.X, -dock.way.Z)
			check(Rules.boatRoom(start.X, start.Z, angle) > 0, `no berth at dock {a}`)
			local across = Rules.docks()[if a % 2 == 1 then a + 1 else a - 1]
			local goal = across.at + across.way * (out + 8)
			for share = 0, 1, 0.01 do
				local at = start:Lerp(goal, share)
				check(Rules.boatRoom(at.X, at.Z, angle) > 0, `dock {a}: aground at {at}`)
			end
			check(
				Rules.landing(start, across.at - across.way * 50)
					== across.at + across.way * Config.Dock
			)
		end
		for x = -Config.Wide, Config.Wide, 40 do
			for _, z in { -Config.Deep, Config.Deep } do
				check(Rules.gapTo(Config.Sea, x, z) < 0, `land at the border: {x}, {z}`)
			end
		end
		for z = -Config.Deep, Config.Deep, 40 do
			for _, x in { -Config.Wide, Config.Wide } do
				check(Rules.gapTo(Config.Sea, x, z) < 0, `land at the border: {x}, {z}`)
			end
		end
	end,
	["plain hits come in rows of four, and the last costs no damage a second"] = function()
		local wait = Config.Sword.cooldown
		check(Rules.comboNext(0, 1e9, wait) == 1)
		check(Rules.comboNext(1, wait, wait) == 2 and Rules.comboNext(3, wait, wait) == 4)
		check(Rules.comboNext(4, wait, wait) == 1, "a new row after the last")
		check(Rules.comboNext(2, wait + Powers.Combo.keep + 0.1, wait) == 1, "too late")
		local damage, seconds = 0, 0
		for step = 1, Powers.Combo.hits do
			damage += if step == Powers.Combo.hits then Powers.Combo.last else 1
			seconds += Rules.comboWait(step, wait)
		end
		local before = 1 / wait
		check(math.abs(damage / seconds / before - 1) < 0.03, "stronger or weaker than before")
	end,
	["unit packets survive the trip"] = function()
		local list = {
			{ id = 65000, x = -270.5, z = -715.25, hp = 0.5, anim = 1, hits = 37 },
			{ id = 1, x = 2560, z = 60, hp = 1, anim = 0, hits = 0 },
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
