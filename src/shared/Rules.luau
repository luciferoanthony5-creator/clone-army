--!strict
--!native
--!optimize 2
-- Pure rules: no instances, no services. Everything here is covered by server/Tests.luau.
local Config = require(script.Parent.Config)
local Journey = require(script.Parent.Journey)
local Powers = require(script.Parent.Powers)

-- A soldier. job: "army" (comes along) or "home". xp: their own, as a player's. sword, health: how many steps of those two
-- upgrades they have; equal to the player when they join, and trained on their own from then on.
export type Clone = {
	id: number,
	kind: string,
	mut: string,
	job: string,
	xp: number,
	sword: number,
	health: number,
}
export type Profile = {
	coins: number,
	clones: { Clone },
	nextId: number,
	levels: { [string]: number },
	best: number, -- highest camp level cleared
	pods: number, -- pods carried home
	volume: { [string]: number }, -- the Music and Effects sliders, 0 to 1
	style: string, -- a key of Powers.Styles
	ult: string, -- the chosen finishing move
	classes: { [string]: boolean }, -- classes a player had before the journey put them later
	ults: { [string]: boolean }, -- finishing moves given by testers, or found in the old loot boxes
	power: number, -- how full the finishing move is, 0 to 100
	step: string, -- "first" (guided to a cage), "quest", "egg" (guided to an egg), then "done"
	did: { [string]: number }, -- how far the quest is
	scale: number, -- see Rules.rescale
	taught: boolean, -- has changed who comes along once
	journey: number, -- see Rules.keepClasses
	shop: boolean, -- see Rules.keepWeapons
	xp: number, -- all experience so far; the level follows from it
	mastery: { [string]: number }, -- blows landed with the weapon of each class
	keys: number, -- crates brought to a gate
	raids: { [string]: { wins: number, best: number } }, -- by beast
}

local Rules = {}

function Rules.newProfile(): Profile
	return {
		coins = Config.StartCoins,
		clones = {},
		nextId = 1,
		levels = { Army = 0, Sword = 0, Health = 0 },
		best = 0,
		pods = 0,
		volume = { Music = 1, Effects = 1, Shake = 1 },
		style = "Sword",
		ult = "SkyCut",
		classes = {},
		ults = {},
		power = 0,
		step = "first",
		did = { camps = 0 },
		taught = false,
		scale = 2,
		journey = 1,
		shop = true,
		xp = 0,
		mastery = {},
		keys = 0,
		raids = {},
	}
end

-- All the experience it takes to reach a level.
function Rules.xpFor(level: number): number
	local rule, sum = Config.Level, 0
	for each = 1, level - 1 do
		sum += math.floor(rule.need * each ^ rule.steep / 10 + 0.5) * 10
	end
	return sum
end

-- The player's own level, and how far they are on the way to the next one, 0 to 1.
function Rules.level(profile: { xp: number }): (number, number)
	local level, from = 1, 0
	while level < Config.Level.most do
		local to = Rules.xpFor(level + 1)
		if profile.xp < to then
			return level, (profile.xp - from) / (to - from)
		end
		level, from = level + 1, to
	end
	return level, 1
end

-- Returns the new level if this was enough for one.
function Rules.addXp(profile: { xp: number }, xp: number): number?
	local before = Rules.level(profile)
	profile.xp = math.min(profile.xp + xp, Rules.xpFor(Config.Level.most))
	local now = Rules.level(profile)
	return if now > before then now else nil
end

local function levelBonus(profile: { xp: number }): number
	return 1 + (Rules.level(profile) - 1) * Config.Level.gain
end

-- A save from before there were levels starts at one that fits the camps it has beaten.
-- Must see the save before missing keys are filled in.
function Rules.startXp(saved: any)
	if saved.xp == nil then
		saved.xp = Rules.xpFor(1 + 3 * math.clamp(tonumber(saved.best) or 0, 0, #Config.Camps))
	end
end

-- How well the player handles the weapon of a class: its level, and how far they are to the next, 0 to 1.
function Rules.mastery(profile: Profile, style: string): (number, number)
	local steps, landed = Powers.Mastery.hits, profile.mastery[style] or 0
	for level = 2, #steps do
		if landed < steps[level] then
			return level - 1, (landed - steps[level - 1]) / (steps[level] - steps[level - 1])
		end
	end
	return #steps, 1
end

-- A blow of the weapon has landed. Returns the new level if this was enough for one.
function Rules.useWeapon(profile: Profile): number?
	local style = profile.style
	local before = Rules.mastery(profile, style)
	profile.mastery[style] =
		math.min((profile.mastery[style] or 0) + 1, Powers.Mastery.hits[#Powers.Mastery.hits])
	local now = Rules.mastery(profile, style)
	return if now > before then now else nil
end

-- Whether the move in this slot (1 or 2) is open.
function Rules.hasMove(profile: Profile, slot: number): boolean
	return slot ~= 2 or Rules.mastery(profile, profile.style) >= Powers.Mastery.second
end

function Rules.moveCost(profile: Profile, slot: number): number
	local rule = Powers.Mastery
	local share = if Rules.mastery(profile, profile.style) >= rule.cheap then rule.share else 1
	return math.floor(Powers.Energy.moves[slot] * share + 0.5)
end

-- New players used to start stronger. A save from then keeps its strength: it gets the first steps.
-- Must see the save before missing keys are filled in.
function Rules.rescale(saved: any)
	if saved.scale == 2 then
		return
	end
	saved.scale = 2
	if type(saved.levels) ~= "table" then
		saved.levels = {}
	end
	for _, name in { "Sword", "Health" } do
		local steps = #(Config.Upgrades :: any)[name].first
		saved.levels[name] = (tonumber(saved.levels[name]) or 0) + steps
	end
end

-- The Wizard used to come after level 3 and now comes after level 4. Whoever had it keeps it.
-- Must see the save before missing keys are filled in.
function Rules.keepClasses(saved: any)
	if saved.journey == 1 then
		return
	end
	saved.journey = 1
	if (tonumber(saved.best) or 0) >= 3 then
		saved.classes = { Wizard = true }
	end
end

-- Classes used to come by themselves, the sword from the start. A save from then keeps every one it had.
-- Must see the save before missing keys are filled in, and after keepClasses.
local BEFORE_SHOP = { Sword = 0, Archer = 1, Giant = 2, Tank = 3, Wizard = 4 } -- the camp level that gave it
function Rules.keepWeapons(saved: any)
	if saved.shop == true then
		return
	end
	saved.shop = true
	if type(saved.classes) ~= "table" then
		saved.classes = {}
	end
	for name, level in BEFORE_SHOP do
		if (tonumber(saved.best) or 0) >= level then
			saved.classes[name] = true
		end
	end
end

-- Both moves of a class used to be open at once. A save from then keeps them for every class it has.
-- Must see the save before missing keys are filled in, and after keepWeapons.
function Rules.startMastery(saved: any)
	if saved.mastery ~= nil then
		return
	end
	saved.mastery = {}
	local classes = if type(saved.classes) == "table" then saved.classes else {}
	for name in Powers.Styles do
		if classes[name] == true then
			saved.mastery[name] = Powers.Mastery.hits[Powers.Mastery.second]
		end
	end
end

-- Repairs a loaded save: unknown types and mutations fall back, numbers stay in range.
function Rules.repair(profile: Profile)
	profile.coins = math.max(0, math.floor(tonumber(profile.coins) or 0))
	profile.best = math.clamp(profile.best or 0, 0, #Config.Camps)
	for name, upgrade in Config.Upgrades :: any do
		profile.levels[name] = math.clamp(profile.levels[name] or 0, 0, upgrade.max)
	end
	local saved: any = profile.volume
	profile.volume = Rules.newProfile().volume
	if type(saved) == "table" then
		for name in profile.volume do
			Rules.setVolume(profile, name, saved[name])
		end
	end
	profile.ults = if type(profile.ults) == "table" then profile.ults else {}
	profile.classes = if type(profile.classes) == "table" then profile.classes else {}
	profile.power = math.clamp(tonumber(profile.power) or 0, 0, 100)
	profile.xp = math.max(0, tonumber(profile.xp) or 0)
	profile.mastery = if type(profile.mastery) == "table" then profile.mastery else {}
	for name, landed in profile.mastery do
		profile.mastery[name] = math.max(0, tonumber(landed) or 0)
	end
	profile.taught = profile.taught == true
	profile.keys = math.max(0, math.floor(tonumber(profile.keys) or 0))
	profile.raids = if type(profile.raids) == "table" then profile.raids else {}
	if type(profile.did) ~= "table" then
		profile.did = Rules.newProfile().did
	end
	for name in Rules.newProfile().did do
		profile.did[name] = math.max(0, tonumber(profile.did[name]) or 0)
	end
	if not table.find({ "first", "quest", "egg", "done" }, profile.step) then
		profile.step = "first"
	end
	if profile.step == "first" and profile.best > 0 then -- a save from before the quest
		if profile.best > 1 then
			profile.step = "done"
		elseif profile.pods > 0 then
			profile.step = "quest"
		end
	end
	if not Rules.hasStyle(profile, profile.style) then
		profile.style = "Sword" -- also of who has no weapon at all: see Rules.armed
		for name in Powers.Styles do
			if Rules.hasStyle(profile, name) then
				profile.style = name
			end
		end
	end
	Rules.fitUlt(profile)
	for _, clone in profile.clones do
		if not (Config.Kinds :: any)[clone.kind] then
			clone.kind = "Brawler"
		end
		if not (Config.Mutations :: any)[clone.mut] then
			clone.mut = "Normal"
		end
		profile.nextId = math.max(profile.nextId, clone.id + 1)
		-- a clone from before soldiers had a strength of their own is as strong as the player
		clone.xp = math.max(0, tonumber(clone.xp) or profile.xp)
		clone.sword =
			math.clamp(tonumber(clone.sword) or profile.levels.Sword, 0, Config.Upgrades.Sword.max)
		clone.health = math.clamp(
			tonumber(clone.health) or profile.levels.Health,
			0,
			Config.Upgrades.Health.max
		)
		if clone.job ~= "army" then
			clone.job = "home"
		end
	end
end

-- Coins back for upgrades that are gone. Must see the save before missing keys are filled in and others taken out.
function Rules.refund(saved: any): number
	local back = 0
	for name, gone in Config.Gone do
		local level = type(saved.levels) == "table" and tonumber(saved.levels[name]) or 0
		for step = 0, level - 1 do
			back += math.floor(gone.price * gone.growth ^ step)
		end
		if type(saved.levels) == "table" then
			saved.levels[name] = nil
		end
	end
	saved.coins = (tonumber(saved.coins) or 0) + back
	return back
end

-- Returns whether it was a known slider and a real number.
function Rules.setVolume(profile: Profile, name: any, value: any): boolean
	if type(name) ~= "string" or not profile.volume[name] then
		return false
	elseif type(value) ~= "number" or value ~= value then
		return false
	end
	profile.volume[name] = math.clamp(value, 0, 1)
	return true
end

-- How many soldiers there is room for. A save from the time of armies may hold more; nobody is taken away.
function Rules.room(profile: Profile): number
	return Config.Upgrades.Army.values[profile.levels.Army + 1]
end

function Rules.count(profile: Profile, job: string): number
	local n = 0
	for _, clone in profile.clones do
		if clone.job == job then
			n += 1
		end
	end
	return n
end

-- Each further soldier costs more.
function Rules.clonePrice(profile: Profile, kind: string): number
	return math.floor((Config.Kinds :: any)[kind].price * 1.4 ^ math.max(0, #profile.clones - 1))
end

function Rules.unlocked(profile: Profile, kind: string): boolean
	return profile.best >= (Journey.levelOf("clone", kind) or 0)
end

-- A new soldier is as strong as the player is now (owner, 2027-01-01). Nil when there is no room.
function Rules.addClone(profile: Profile, kind: string, mut: string): Clone?
	if #profile.clones >= Rules.room(profile) then
		return nil
	end
	local clone: Clone = {
		id = profile.nextId,
		kind = kind,
		mut = mut,
		job = if Rules.count(profile, "army") < Config.Party then "army" else "home",
		xp = profile.xp,
		sword = profile.levels.Sword,
		health = profile.levels.Health,
	}
	profile.nextId += 1
	table.insert(profile.clones, clone)
	return clone
end

function Rules.buyClone(profile: Profile, kind: string): (Clone?, string?)
	if not (Config.Kinds :: any)[kind] then
		return nil, "No such soldier"
	end
	if not Rules.unlocked(profile, kind) then
		return nil, `Beat a level {Journey.levelOf("clone", kind)} camp first`
	end
	local price = Rules.clonePrice(profile, kind)
	if profile.coins < price then
		return nil, `You need {price} coins`
	end
	local clone = Rules.addClone(profile, kind, "Normal")
	if not clone then
		return nil, "No room! Get More soldiers in the shop"
	end
	profile.coins -= price
	return clone
end

function Rules.upgradePrice(profile: Profile, name: string): number?
	local upgrade = (Config.Upgrades :: any)[name]
	return if upgrade then Rules.stepPrice(name, profile.levels[name]) else nil
end

-- What the step after `level` costs, or nil after the last.
function Rules.stepPrice(name: string, level: number): number?
	local upgrade = (Config.Upgrades :: any)[name]
	if level >= upgrade.max then
		return nil
	end
	local first = upgrade.first or {}
	return first[level + 1] or math.floor(upgrade.price * upgrade.growth ^ (level - #first))
end

function Rules.buyUpgrade(profile: Profile, name: string): (boolean, string?)
	if not (Config.Upgrades :: any)[name] then
		return false, "No such upgrade"
	end
	local price = Rules.upgradePrice(profile, name)
	if not price then
		return false, "Already the best"
	end
	if profile.coins < price then
		return false, `You need {price} coins`
	end
	profile.coins -= price
	profile.levels[name] += 1
	return true
end

-- How strong a soldier is next to others: what they do a second, and how long they last.
function Rules.might(clone: Clone): number
	local hp, damage = Rules.cloneStats(clone)
	return hp * damage / (Config.Kinds :: any)[clone.kind].rate
end

local function weakest(profile: Profile, job: string?): Clone?
	local found: Clone?, least = nil, math.huge
	for _, clone in profile.clones do
		local might = if not job or clone.job == job then Rules.might(clone) else math.huge
		if might < least then
			found, least = clone, might
		end
	end
	return found
end

-- From the time of armies: the best three come along, everybody else stays at home.
function Rules.fitParty(profile: Profile)
	while Rules.count(profile, "army") > Config.Party do
		(weakest(profile, "army") :: Clone).job = "home"
	end
end

-- Takes a soldier along or leaves them at home. In a full party the weakest gives up the place.
function Rules.setJob(profile: Profile, id: number, job: string): (boolean, string?)
	if job ~= "army" and job ~= "home" then
		return false, "No such job"
	end
	for _, clone in profile.clones do
		if clone.id == id then
			if clone.job == job then
				return true
			end
			if job == "army" and Rules.count(profile, "army") >= Config.Party then
				(weakest(profile, "army") :: Clone).job = "home"
			end
			clone.job = job
			profile.taught = true
			return true
		end
	end
	return false, "No such soldier"
end

-- The next step of a soldier's training: the one of their two sides that is behind. Nil when both are at their best.
function Rules.trainStep(clone: Clone): (string?, number?)
	local name, level = "Sword", clone.sword
	if
		clone.sword >= Config.Upgrades.Sword.max
		or (clone.health < clone.sword and clone.health < Config.Upgrades.Health.max)
	then
		name, level = "Health", clone.health
	end
	local price = Rules.stepPrice(name, level)
	if not price then
		return nil, nil
	end
	return name, math.ceil(price * Config.Train)
end

function Rules.train(profile: Profile, id: number): (boolean, string?)
	for _, clone in profile.clones do
		if clone.id == id then
			local name, price = Rules.trainStep(clone)
			if not name or not price then
				return false, "Already the best"
			elseif profile.coins < price then
				return false, `You need {price} coins`
			end
			profile.coins -= price
			if name == "Sword" then
				clone.sword += 1
			else
				clone.health += 1
			end
			return true
		end
	end
	return false, "No such soldier"
end

-- Letting a soldier go pays back a part of what a new one costs.
function Rules.sell(profile: Profile, id: number): (number?, string?)
	if #profile.clones <= 1 then
		return nil, "Keep at least one soldier"
	end
	for index, clone in profile.clones do
		if clone.id == id then
			table.remove(profile.clones, index)
			local value = Rules.sellValue(clone)
			profile.coins += value
			return value
		end
	end
	return nil, "No such soldier"
end

function Rules.sellValue(clone: { kind: string, mut: string }): number
	local mult = (Config.Mutations :: any)[clone.mut].mult
	return math.floor((Config.Kinds :: any)[clone.kind].price * mult * 0.3)
end

export type Foe = { hp: number, damage: number, heal: number }
-- A guard of a camp level. Types keep their shape: tanks tougher and gentler, archers frailer.
function Rules.guardStats(level: number, kind: string, beast: string?): Foe
	local camp = (Config.Camps :: any)[level]
	local share = if beast then Config.BeastPower[beast].share else 1
	return {
		hp = camp.hp * (if kind == "Tank" then 1.5 elseif kind == "Archer" then 0.7 else 1) * share,
		damage = camp.damage * (if kind == "Tank" then 0.8 else 1) * share,
		heal = camp.heal * share,
	}
end

function Rules.bossStats(beast: string): Foe
	local boss, share = (Config.Camps :: any)[#Config.Camps].boss, Config.BeastPower[beast].share
	return { hp = boss.hp * share, damage = boss.damage * share, heal = boss.heal * share }
end

-- The share of its healing a boss has left against so many clones and players.
function Rules.bossHeal(clones: number, players: number): number
	local rule = Config.BossHeal
	local fighters = clones + rule.friend * math.max(players - 1, 0)
	return math.max(rule.least, 1 - fighters / rule.crowd)
end

-- Whether beating it is a step of the journey: of the beasts only the last one is.
function Rules.counts(beast: string?): boolean
	return beast == nil or beast == Config.LastBeast
end

local function strength(
	of: { first: { number }, full: number, step: number },
	level: number
): number
	return of.first[level + 1] or of.full + of.step * (level - #of.first)
end

-- What an upgrade gives at a level: sword damage or health.
function Rules.strengthAt(name: string, level: number): number
	return strength(if name == "Sword" then Config.Sword else Config.Health, level)
end

-- The same in words, for the stands and the shop.
function Rules.upgradeValue(name: string, level: number): string
	local upgrade = (Config.Upgrades :: any)[name]
	if upgrade.values then
		return tostring(upgrade.values[math.min(level + 1, #upgrade.values)])
	end
	return tostring(Rules.strengthAt(name, level))
end

function Rules.swordDamage(profile: Profile): number
	return Rules.strengthAt("Sword", profile.levels.Sword) * levelBonus(profile)
end

-- Health and the damage of one blow. Equal to a player who has the same steps and level and only uses plain hits.
function Rules.cloneStats(clone: Clone): (number, number)
	local kind = (Config.Kinds :: any)[clone.kind]
	local mult = (Config.Mutations :: any)[clone.mut].mult * levelBonus(clone)
	local hits = kind.rate / Config.Sword.cooldown -- a soldier strikes less often, and harder for it
	return math.round(Rules.strengthAt("Health", clone.health) * kind.hp * mult),
		Rules.strengthAt("Sword", clone.sword) * Config.Hero * kind.blow * hits * mult
end

function Rules.health(profile: Profile): number
	return math.round(Rules.strengthAt("Health", profile.levels.Health) * levelBonus(profile))
end

-- Classes and finishing moves ---------------------------------------------------------

function Rules.hasStyle(profile: Profile, name: any): boolean
	return type(name) == "string" and Powers.Styles[name] ~= nil and profile.classes[name] == true
end

-- Whether the player has a weapon. Who has not fights with fists, without moves and finishing moves.
function Rules.armed(profile: Profile): boolean
	return Rules.hasStyle(profile, profile.style)
end

-- What the hands hold when the player asks for `wanted`: no weapon, no drawing it. The Giant's fists are its weapon.
function Rules.handFor(profile: Profile, wanted: any): Powers.Hand
	if wanted == "empty" then
		return "empty"
	elseif not Rules.armed(profile) then
		return "fists"
	elseif wanted == "weapon" or profile.style == "Giant" then
		return "weapon"
	end
	return "fists"
end

-- A finishing move the player does not have gives way to that of the class.
function Rules.fitUlt(profile: Profile)
	if not Rules.hasUlt(profile, profile.ult) then
		for name, ult in Powers.Ults do
			if ult.style == profile.style then
				profile.ult = name
			end
		end
	end
end

-- Gives a class and puts it on.
function Rules.giveStyle(profile: Profile, name: string)
	profile.classes[name] = true
	profile.style = name
	Rules.fitUlt(profile)
end

-- Whether the shop sells it to this player by now.
function Rules.inShop(profile: Profile, name: string): boolean
	return profile.best >= (Journey.levelOf("class", name) or math.huge)
end

function Rules.buyStyle(profile: Profile, name: any): (boolean, string?)
	local style = if type(name) == "string" then Powers.Styles[name] else nil
	if not style then
		return false, "No such weapon"
	elseif Rules.hasStyle(profile, name) then
		return false, "You have it already"
	elseif not Rules.inShop(profile, name) then
		return false, `Beat {Journey.campName(Journey.levelOf("class", name) :: number)} first`
	elseif profile.coins < style.price then
		return false, `You need {style.price} coins`
	end
	profile.coins -= style.price
	Rules.giveStyle(profile, name)
	return true
end

function Rules.hasUlt(profile: Profile, name: any): boolean
	local ult = if type(name) == "string" then Powers.Ults[name] else nil
	if not ult then
		return false
	end
	local level = Journey.levelOf("ult", name)
	return profile.ults[name] == true
		or (level ~= nil and profile.best >= level)
		or (ult.style ~= nil and Rules.hasStyle(profile, ult.style))
end

-- The first quest and eggs -----------------------------------------------------------------

-- A cage came home. Returns whether that started the quest.
function Rules.startQuest(profile: Profile): boolean
	if profile.step ~= "first" or profile.best < 1 then
		return false
	end
	profile.step, profile.did = "quest", { camps = 0 }
	return true
end

-- Counts a beaten camp. Returns whether that finished the quest, which pays at once.
function Rules.questDid(profile: Profile): boolean
	if profile.step ~= "quest" then
		return false
	end
	local quest: any = Config.Quest
	profile.did.camps = math.min(quest.camps, profile.did.camps + 1)
	if profile.did.camps < quest.camps then
		return false
	end
	profile.step = "egg"
	profile.coins += quest.reward
	return true
end

-- Hatches an egg. With every place taken the weakest clone leaves for the new one and is paid for.
-- `a` and `b` are random, from 0 up to 1.
export type Hatched = { kind: string, mut: string, coins: number, out: string?, job: string? }
function Rules.buyEgg(profile: Profile, a: number, b: number): (Hatched?, string?)
	if profile.coins < Config.Egg.price then
		return nil, `You need {Config.Egg.price} coins`
	end
	profile.coins -= Config.Egg.price
	if profile.step == "egg" then
		profile.step = "done"
	end
	local mut, left = Config.Egg.odds[1].mut, a * 100
	for _, each in Config.Egg.odds do
		mut = each.mut
		left -= each.chance
		if left < 0 then
			break
		end
	end
	local kinds = {}
	for kind in Config.Kinds :: any do
		if Rules.unlocked(profile, kind) then
			table.insert(kinds, kind)
		end
	end
	table.sort(kinds)
	local kind = kinds[math.min(#kinds, math.floor(b * #kinds) + 1)]
	local got: Hatched = { kind = kind, mut = mut, coins = 0 }
	local mult = (Config.Mutations :: any)[mut].mult
	if #profile.clones >= Rules.room(profile) then
		local old = weakest(profile) :: Clone
		if (Config.Mutations :: any)[old.mut].mult >= mult then -- nothing weaker to replace: worth twice what selling it brings
			got.coins = Rules.sellValue({ kind = kind, mut = mut }) * 2
			profile.coins += got.coins
			return got
		end
		got.out = `{old.mut} {old.kind}`
		got.coins = Rules.sellValue(old)
		profile.coins += got.coins
		table.remove(profile.clones, table.find(profile.clones, old) :: number)
	end
	got.job = (Rules.addClone(profile, kind, mut) :: Clone).job
	return got
end

function Rules.campRadius(level: number): number
	return 20 + level * 3
end

-- Where the floor arrow points on the way in or out of a camp: through the open front (+Z), never
-- through a wall. All positions are relative to the camp's middle.
function Rules.throughGate(from: Vector3, to: Vector3, radius: number): Vector3
	local function inside(at: Vector3): boolean
		return math.abs(at.X) < radius and math.abs(at.Z) < radius
	end
	local lined = math.abs(from.X) < radius * 0.35 and from.Z > 0
	if inside(from) == inside(to) or (inside(to) and lined) then
		return to
	end
	return Vector3.new(0, to.Y, radius + 8)
end

-- An uneven loop round its own middle: a lake, an isle or a ring of mountains. Each wave is { how many
-- bulges, how deep as a share of the radius, the direction of one }. Directions are in degrees
-- clockwise from -Z.
export type Loop = { x: number, z: number, radius: number, waves: { { number } } }

function Rules.loopReach(loop: Loop, angle: number): number
	local share = 1
	for _, wave in loop.waves do
		share += wave[2] * math.cos(math.rad(wave[1] * (angle - wave[3])))
	end
	return loop.radius * share
end

-- How far outside a loop a spot is; less than zero inside.
function Rules.loopGap(loop: Loop, x: number, z: number): number
	local dx, dz = x - loop.x, z - loop.z
	local turn = math.atan2(dx, -dz)
	local share, lean = 1, 0
	for _, wave in loop.waves do
		local at = wave[1] * (turn - math.rad(wave[3]))
		share += wave[2] * math.cos(at)
		lean -= wave[2] * wave[1] * math.sin(at)
	end
	lean /= share
	return (math.sqrt(dx * dx + dz * dz) - loop.radius * share) / math.sqrt(1 + lean * lean)
end

-- The spot on a loop in some direction from its middle, or `out` studs further.
function Rules.onLoop(loop: Loop, angle: number, out: number?): Vector3
	local turn, far = math.rad(angle), Rules.loopReach(loop, angle) + (out or 0)
	return Vector3.new(loop.x + math.sin(turn) * far, 0, loop.z - math.cos(turn) * far)
end

-- How far east of a barrier's line a spot is; less than zero in the west.
function Rules.sideOf(barrier: any, x: number, z: number): number
	local at, lean = barrier.line.at, 0
	for _, wave in barrier.line.waves do -- { how far, studs for one wave, shift in degrees }
		local turn = math.pi * 2 * z / wave[2] + math.rad(wave[3])
		at += wave[1] * math.cos(turn)
		lean -= wave[1] * math.pi * 2 / wave[2] * math.sin(turn)
	end
	return (x - at) / math.sqrt(1 + lean * lean)
end

-- The shop hub: nobody hurts a player there.
function Rules.inTown(x: number, z: number): boolean
	return math.sqrt((x - Config.Town.x) ^ 2 + (z - Config.Town.z) ^ 2) < Config.TownSize + 6
end

-- On the sand of the arena. `more`: studs beyond its edge.
function Rules.inArena(x: number, z: number, more: number?): boolean
	local arena = Config.Arena
	return math.sqrt((x - arena.x) ^ 2 + (z - arena.z) ^ 2) < arena.r + (more or 0)
end

-- What a hit does to a player in the arena, where everybody is equally strong.
-- `plain`: what a plain sword hit of the same player does to a guard.
function Rules.arenaDamage(damage: number, plain: number, health: number, ult: boolean?): number
	local duel = Config.Duel
	local share = Config.Arena.hit * damage / math.max(plain, 1)
	return health * math.min(share, if ult then duel.mostUlt else duel.most)
end

-- Where a clone stands that would walk into the arena: outside its wall, where the others look on.
function Rules.outOfArena(x: number, z: number): (number, number)
	local arena = Config.Arena
	local out = arena.r + arena.wall
	local dx, dz = x - arena.x, z - arena.z
	local far = math.sqrt(dx * dx + dz * dz)
	if far >= out then
		return x, z
	elseif far < 0.1 then
		return arena.x, arena.z - out
	end
	return arena.x + dx / far * out, arena.z + dz / far * out
end

-- What a hit that does `damage` to a guard does to a player.
function Rules.duelDamage(damage: number, health: number, ult: boolean?): number
	local duel = Config.Duel
	return math.min(damage * duel.share, health * (if ult then duel.mostUlt else duel.most))
end

-- What an army's hit still does to a player: however many clones strike, together they take no
-- more than `army` of the full health each second. `left` is what may still be taken at `at`.
function Rules.armyDamage(
	damage: number,
	health: number,
	left: number,
	at: number,
	now: number
): (number, number)
	local most = health * Config.Duel.army
	local room = math.min(most, left + most * math.max(0, now - at))
	local taken = math.min(damage * Config.Duel.share, room)
	return taken, room - taken
end

-- A plain hit with a weapon in the hand: when, from where, which way and how far it reaches.
export type Swing = { at: number, x: number, z: number, dx: number, dz: number, reach: number }

-- Whether a weapon swung like this meets one at another spot: in time, near enough and in front.
function Rules.meets(swing: Swing?, x: number, z: number, now: number): boolean
	if not swing or now - swing.at > Config.Clash.window then
		return false
	end
	local dx, dz = x - swing.x, z - swing.z
	local far = math.sqrt(dx * dx + dz * dz)
	return far <= swing.reach + 3 and (far < 4 or (dx * swing.dx + dz * swing.dz) / far > 0.25)
end

-- Someone thrown into the air: when, from how high, how fast up, and how fast they bounce (0: not).
export type Arc = { at: number, from: number, speed: number, bounce: number }

-- Seconds from the throw until the ground is reached for good.
function Rules.arcTime(arc: Arc): number
	local g = Powers.Air.gravity
	return (arc.speed + math.sqrt(arc.speed ^ 2 + 2 * g * math.max(arc.from, 0))) / g
		+ 2 * arc.bounce / g
end

-- How high they are at a moment; 0 is the ground.
function Rules.arcHeight(arc: Arc?, now: number): number
	if not arc then
		return 0
	end
	local g, t = Powers.Air.gravity, now - arc.at
	if t < 0 then
		return arc.from
	end
	local high = arc.from + arc.speed * t - g / 2 * t * t
	if high <= 0 and arc.bounce > 0 then
		t -= Rules.arcTime(arc) - 2 * arc.bounce / g
		high = arc.bounce * t - g / 2 * t * t
	end
	return math.max(high, 0)
end

-- The energy now, when it was `left` some seconds ago.
function Rules.energy(left: number, seconds: number): number
	return math.min(Powers.Energy.most, left + Powers.Energy.refill * math.max(seconds, 0))
end

-- What is left of a blow on someone who blocks, and of their guard (1 whole, 0 broken).
function Rules.blocked(
	damage: number,
	health: number,
	guard: number,
	mark: boolean?
): (number, number)
	local rule = Powers.Guard
	local left = guard - damage / (health * rule.holds)
	if left <= 0 then
		return damage, 0
	end
	return damage * (1 - (if mark then rule.marks else rule.keeps)), left
end

-- Which hit of the row comes next: `last` was the one before, `since` seconds ago.
function Rules.comboNext(last: number, since: number, cooldown: number): number
	local combo = Powers.Combo
	return if last >= combo.hits or since > cooldown + combo.keep then 1 else last + 1
end

-- Seconds until the next hit after this one.
function Rules.comboWait(step: number, cooldown: number): number
	return if step >= Powers.Combo.hits then cooldown * Powers.Combo.rest else cooldown
end

-- How far a spot is from the coast; less than zero on land. Read from the grid in Layout.
local shores: { number }? = nil
local ABC = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz+-"
function Rules.shore(x: number, z: number): number
	local grid = Config.Shore
	local list = shores
	if not list then
		local value = {}
		for index = 1, #ABC do
			value[string.byte(ABC, index)] = index - 1
		end
		local made = table.create(grid.cols * grid.rows)
		for index = 1, grid.cols * grid.rows do
			local high, low = string.byte(grid.data, index * 2 - 1, index * 2)
			made[index] = (value[high] * 64 + value[low]) / 2 - 1024
		end
		shores, list = made, made
	end
	local known = list :: { number }
	local gx = math.clamp(x / grid.step + grid.cols // 2, 0, grid.cols - 1.001)
	local gz = math.clamp(z / grid.step + grid.rows // 2, 0, grid.rows - 1.001)
	local i, j = math.floor(gx), math.floor(gz)
	local a, b, at = gx - i, gz - j, j * grid.cols + i + 1
	return (known[at] * (1 - a) + known[at + 1] * a) * (1 - b)
		+ (known[at + grid.cols] * (1 - a) + known[at + grid.cols + 1] * a) * b
end

-- How far a spot is from one of Config.Barriers (mountains or water); less than zero in it.
-- Isles in the water are dry land.
function Rules.gapTo(barrier: any, x: number, z: number): number
	local gap
	if barrier.line then
		local half = barrier.half
		if barrier.swell then -- a range is wide in some places and narrow in others
			half *= 1 + 0.2 * math.sin(z / 105 + barrier.swell)
		elseif barrier.ocean then
			half *= 1 + 0.12 * (math.abs(z) / 900) ^ 4
		end
		gap = math.abs(Rules.sideOf(barrier, x, z)) - half
		if barrier.ocean then -- the sea between the lands is one with the water all around them
			gap = math.min(gap, -Rules.shore(x, z))
		end
	else
		gap = Rules.loopGap(barrier.loop, x, z)
		if barrier.half then
			gap = math.abs(gap) - barrier.half
		end
	end
	for _, isle in barrier.isles or {} do
		-- one too far away to matter is not measured exactly
		local off = math.sqrt((x - isle.x) ^ 2 + (z - isle.z) ^ 2) - isle.radius * 1.5
		if off < 0 or off * -0.6 > gap then
			gap = math.max(gap, -Rules.loopGap(isle, x, z))
		end
	end
	return gap
end

function Rules.lineGap(ax: number, az: number, bx: number, bz: number, x: number, z: number): number
	local dx, dz = bx - ax, bz - az
	local t = math.clamp(((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz), 0, 1)
	return math.sqrt((x - ax - dx * t) ^ 2 + (z - az - dz * t) ^ 2)
end

-- How far a spot is from the nearest trail or bridge through a barrier.
function Rules.trailGap(barrier: any, x: number, z: number): number
	local least = math.huge
	for _, trail in barrier.trails do
		for index = 2, #trail do
			local a, b = trail[index - 1], trail[index]
			least = math.min(least, Rules.lineGap(a[1], a[2], b[1], b[2], x, z))
		end
	end
	return least
end

-- Docks: where a boat route meets the shore, and the way it leaves.
export type Dock = { at: Vector3, way: Vector3 }
local docks: { Dock } = {}
for _, trail in Config.Sea.trails do
	local a, b = Vector3.new(trail[1][1], 0, trail[1][2]), Vector3.new(trail[2][1], 0, trail[2][2])
	table.insert(docks, { at = a, way = (b - a).Unit })
	table.insert(docks, { at = b, way = (a - b).Unit })
end
function Rules.docks(): { Dock }
	return docks
end

-- On the planks of a dock, or the way onto them.
function Rules.onDock(x: number, z: number): boolean
	for _, dock in docks do
		local off = Vector3.new(x - dock.at.X, 0, z - dock.at.Z)
		local out = off:Dot(dock.way)
		if out > -12 and out < Config.Dock + 2 then
			local across = off:Dot(dock.way:Cross(Vector3.yAxis))
			if math.abs(across) < Config.Bridge.half + 2 then
				return true
			end
		end
	end
	return false
end

-- Where clones can stand without a boat: everywhere but in the sea.
-- Raids lie far out beyond the sea: see server/Dungeon.
function Rules.inRaid(z: number): boolean
	return math.abs(z) > Config.Deep + 150
end

function Rules.dry(x: number, z: number): boolean
	return Rules.inRaid(z) or Rules.gapTo(Config.Sea, x, z) > -8 or Rules.onDock(x, z)
end

-- Which land a spot belongs to: 0 the one with the homes, 1 the one across the sea, 2 and more an isle.
function Rules.landOf(x: number, z: number): number
	if Rules.inRaid(z) then
		return 99
	end
	for index, isle in Config.Sea.isles or {} do
		if Rules.loopGap(isle, x, z) < 8 then
			return index + 1
		end
	end
	return if Rules.sideOf(Config.Sea, x, z) > 0 then 1 else 0
end

-- Whether the camps of a level that count lie across the sea.
function Rules.overSea(level: number): boolean
	for _, place in Config.Places :: any do
		if place.level == level and Rules.counts(place.beast) then
			return Rules.sideOf(Config.Sea, place.x, place.z) > 0
		end
	end
	return false
end

-- How much room a boat has before it touches land, a dock or the border; less than zero: none.
function Rules.boatRoom(x: number, z: number, angle: number): number
	local size, least = Config.Boat, math.huge
	local turn = CFrame.Angles(0, angle, 0)
	for side = -1, 1, 2 do
		for _, along in { -size.long / 2 - 6, 0, size.long / 2 } do
			local spot = turn * Vector3.new(side * size.wide / 2, 0, along) + Vector3.new(x, 0, z)
			least = math.min(
				least,
				-Rules.gapTo(Config.Sea, spot.X, spot.Z) - 8,
				Config.Wide - math.abs(spot.X) - 4,
				Config.Deep - math.abs(spot.Z) - 4
			)
			for _, dock in docks do
				local off = spot - dock.at
				local out = off:Dot(dock.way) - Config.Dock - 1
				local across = math.abs(off:Dot(dock.way:Cross(Vector3.yAxis)))
					- Config.Bridge.half
					- 2
				least = math.min(least, math.max(out, across))
			end
		end
	end
	return least
end

-- The dock to steer for on the way to a goal: on the goal's side of the sea, with the least to go.
function Rules.landing(from: Vector3, goal: Vector3): Vector3
	local flat = Vector3.new(1, 0, 1)
	local side = Rules.sideOf(Config.Sea, goal.X, goal.Z) > 0
	local best, least = goal, math.huge
	for _, dock in docks do
		if (Rules.sideOf(Config.Sea, dock.at.X, dock.at.Z) > 0) == side then
			local tip = dock.at + dock.way * Config.Dock
			local far = ((tip - from) * flat).Magnitude + ((goal - dock.at) * flat).Magnitude * 1.3
			if far < least then
				best, least = tip, far
			end
		end
	end
	return best
end

-- Where a clone stands on the deck of its owner's boat, seen from the middle of the deck.
function Rules.deckSpot(index: number): Vector3
	local column, row = (index - 1) % 4, ((index - 1) // 4) % 6
	return Vector3.new((column - 1.5) * 3.5, 0.5, -13 + row * 3.6)
end

-- The middle of one of Config.Places, at the height of its land.
function Rules.placeAt(place: any): Vector3
	return Vector3.new(place.x, Config.Lands[place.land or place.level].y, place.z)
end

-- A danger mark on the ground: a circle; with `wide` a fan (half its angle, in radians); with
-- `across` a strip `r` long (half its width); with `inner` a ring that is safe in the middle.
export type Mark = {
	x: number,
	z: number,
	r: number,
	dx: number?,
	dz: number?,
	wide: number?,
	across: number?,
	inner: number?,
}

function Rules.inMark(mark: Mark, x: number, z: number): boolean
	local ox, oz = x - mark.x, z - mark.z
	local far = math.sqrt(ox * ox + oz * oz)
	if mark.across then
		local along = ox * mark.dx :: number + oz * mark.dz :: number
		local aside = math.abs(ox * mark.dz :: number - oz * mark.dx :: number)
		return along > -4 and along < mark.r and aside < mark.across
	elseif far > mark.r or far < (mark.inner or 0) then
		return false
	elseif not mark.wide or far < 4 then
		return true
	end
	return (ox * mark.dx :: number + oz * mark.dz :: number) / far >= math.cos(mark.wide)
end

-- The single thing to do next, shown on the goal card and by the floor arrow: what the arrow leads
-- to ("none" hides it), the words (none hide the card) and the level of the next camp.
-- The arrow only leads up to the first cage and to the first egg. After that the words name the next
-- step of the journey, one at a time.
-- How many crates a raid costs its starter.
function Rules.raidPrice(profile: Profile, beast: string): number
	return if profile.raids[beast] then Config.Raid.again else Config.Raid.first
end

-- Writes a won raid down; the best time in seconds.
function Rules.raidWon(profile: Profile, beast: string, seconds: number)
	local now = profile.raids[beast] or { wins = 0, best = math.huge }
	profile.raids[beast] = { wins = now.wins + 1, best = math.min(now.best, math.floor(seconds)) }
end

-- The raid that is next on the way: after the camps whose crates open it, until it is won.
local function nextRaid(profile: Profile): string?
	return if profile.best >= Config.Raid.key and not profile.raids["King Gloop"]
		then "King Gloop"
		else nil
end

-- carried: the level of the camp whose crate the player carries.
function Rules.goal(
	profile: Profile,
	carrying: boolean,
	carried: number?
): (string, string, number?)
	if carrying then
		local raid = nextRaid(profile)
		if raid and (carried or 0) >= Config.Raid.key and profile.keys < Config.Raid.first then
			return "gate", `To {raid}'s gate with it! {profile.keys}/{Config.Raid.first}`
		end
		return "home", "Run home with the crate!"
	end
	local level = math.min(profile.best + 1, #Config.Camps)
	if profile.step == "first" then
		if profile.best > 0 then
			return "camp", "Carry a crate home: a soldier is inside!", 1
		end
		return "camp", `Beat a level 1 camp: {Config.Camps[1].name}`, 1
	elseif
		not Rules.armed(profile)
		and Rules.inShop(profile, "Sword")
		and profile.coins >= Powers.Styles.Sword.price
	then
		return "shop", "Buy your first weapon in the shop!", level
	elseif profile.step == "quest" then
		local quest, did = Config.Quest, profile.did
		return "none", `Quest: beat {quest.camps} camps! {did.camps}/{quest.camps}`, level
	elseif profile.step == "egg" then
		if profile.coins >= Config.Egg.price then
			return "egg", "Open an egg at home!", level
		end
		return "none", `Save {Config.Egg.price} coins for an egg`, level
	end
	return "none", Rules.nextStep(profile), level
end

-- The next step of the journey: the upgrades that make the next camp possible, then the camp, and
-- after the crater the last things there are to want.
function Rules.nextStep(profile: Profile): string
	local level = profile.best + 1
	if level <= #Config.Camps then
		local missing = Journey.missing(profile.levels, level)
		if missing then
			local name = (Config.Upgrades :: any)[missing.upgrade].name
			return `{name} {profile.levels[missing.upgrade]}/{missing.level}, then {Journey.campName(
				level
			)}`
		end
		local raid = nextRaid(profile)
		if raid then
			return if profile.keys >= Config.Raid.first
				then `Beat {raid}: start the raid at his gate!`
				else `Beat {raid}: crates to his gate {profile.keys}/{Config.Raid.first}`
		end
		if Rules.overSea(level) and profile.coins < Config.BoatPrice then
			return `Save {Config.BoatPrice} coins for a boat to {Journey.campName(level)}`
		end
		return `Beat {Journey.campName(level)}: get {Journey.words(level)}`
	end
	local done, all = 0, 0
	for name, upgrade in Config.Upgrades :: any do
		done += profile.levels[name]
		all += upgrade.max
	end
	return if done < all then `Every upgrade: {done}/{all}` else ""
end

return Rules
