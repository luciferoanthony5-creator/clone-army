--!strict
-- Pure rules: no instances, no services. Everything here is covered by server/Tests.luau.
local Config = require(script.Parent.Config)
local Powers = require(script.Parent.Powers)

export type Clone = { id: number, kind: string, mut: string, job: string }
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
	ults: { [string]: boolean }, -- finishing moves out of boxes
	boxes: number, -- opened
	power: number, -- how full the finishing move is, 0 to 100
	dry: number, -- boxes in a row without anything new
	step: string, -- "first" (guided to a cage), "quest", "egg" (guided to an egg), then "done"
	did: { [string]: number }, -- how far the quest is
	taught: boolean, -- has made a worker a fighter once
}

local Rules = {}

function Rules.newProfile(): Profile
	return {
		coins = Config.StartCoins,
		clones = {},
		nextId = 1,
		levels = { Army = 0, Work = 0, Training = 0, Sword = 0, Health = 0 },
		best = 0,
		pods = 0,
		volume = { Music = 1, Effects = 1 },
		style = "Sword",
		ult = "SkyCut",
		ults = {},
		boxes = 0,
		dry = 0,
		power = 0,
		step = "first",
		did = { upgrades = 0, camps = 0 },
		taught = false,
	}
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
	profile.boxes = math.max(0, tonumber(profile.boxes) or 0)
	profile.dry = math.max(0, tonumber(profile.dry) or 0)
	profile.power = math.clamp(tonumber(profile.power) or 0, 0, 100)
	profile.taught = profile.taught == true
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
		profile.style = "Sword"
	end
	if not Rules.hasUlt(profile, profile.ult) then
		profile.ult = "SkyCut"
	end
	for _, clone in profile.clones do
		if not (Config.Kinds :: any)[clone.kind] then
			clone.kind = "Brawler"
		end
		if not (Config.Mutations :: any)[clone.mut] then
			clone.mut = "Normal"
		end
		profile.nextId = math.max(profile.nextId, clone.id + 1)
	end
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

function Rules.slots(profile: Profile, job: string): number
	local name = if job == "army" then "Army" else "Work"
	return (Config.Upgrades :: any)[name].values[profile.levels[name] + 1]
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

-- Where a new clone goes: the army first, then work, or nil when both are full.
function Rules.freeJob(profile: Profile): string?
	for _, job in { "army", "work" } do
		if Rules.count(profile, job) < Rules.slots(profile, job) then
			return job
		end
	end
	return nil
end

-- The first three clones cost the base price, so a new player has a squad within seconds.
function Rules.clonePrice(profile: Profile, kind: string): number
	return math.floor((Config.Kinds :: any)[kind].price * 1.2 ^ math.max(0, #profile.clones - 2))
end

function Rules.unlocked(profile: Profile, kind: string): boolean
	return profile.best >= (Config.Kinds :: any)[kind].unlock
end

function Rules.addClone(profile: Profile, kind: string, mut: string): Clone?
	local job = Rules.freeJob(profile)
	if not job then
		return nil
	end
	local clone = { id = profile.nextId, kind = kind, mut = mut, job = job }
	profile.nextId += 1
	table.insert(profile.clones, clone)
	return clone
end

function Rules.buyClone(profile: Profile, kind: string): (Clone?, string?)
	if not (Config.Kinds :: any)[kind] then
		return nil, "No such clone"
	end
	if not Rules.unlocked(profile, kind) then
		return nil, `Beat a level {(Config.Kinds :: any)[kind].unlock} camp first`
	end
	local price = Rules.clonePrice(profile, kind)
	if profile.coins < price then
		return nil, `You need {price} coins`
	end
	local clone = Rules.addClone(profile, kind, "Normal")
	if not clone then
		return nil, "No room! Get a bigger army or more workers"
	end
	profile.coins -= price
	return clone
end

function Rules.upgradePrice(profile: Profile, name: string): number?
	local upgrade = (Config.Upgrades :: any)[name]
	local level = profile.levels[name]
	if not upgrade or level >= upgrade.max then
		return nil
	end
	return math.floor(upgrade.price * upgrade.growth ^ level)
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

local function multOf(clone: Clone): number
	return (Config.Mutations :: any)[clone.mut].mult
end

local function weakest(profile: Profile, job: string?): Clone?
	local found: Clone? = nil
	for _, clone in profile.clones do
		if (not job or clone.job == job) and (not found or multOf(clone) < multOf(found)) then
			found = clone
		end
	end
	return found
end

-- The worker who should fight instead of the weakest fighter, until the player has done it once.
function Rules.shouldFight(profile: Profile): Clone?
	local fighter = weakest(profile, "army")
	if profile.taught or not fighter then
		return nil
	end
	local best: Clone? = nil
	for _, clone in profile.clones do
		if clone.job == "work" and multOf(clone) > multOf(best or fighter) then
			best = clone
		end
	end
	return best
end

-- A worker can always go and fight: from a full army the weakest fighter takes its place at work.
function Rules.setJob(profile: Profile, id: number, job: string): (boolean, string?)
	if job ~= "army" and job ~= "work" then
		return false, "No such job"
	end
	for _, clone in profile.clones do
		if clone.id == id then
			if clone.job == job then
				return true
			end
			if Rules.count(profile, job) >= Rules.slots(profile, job) then
				local other = if job == "army" then weakest(profile, "army") else nil
				if not other then
					return false, "Every work spot is taken"
				end
				other.job = "work"
			end
			clone.job = job
			profile.taught = profile.taught or job == "army"
			return true
		end
	end
	return false, "No such clone"
end

-- Removing a clone pays back half of a new one, and never leaves the player with none.
function Rules.sell(profile: Profile, id: number): (number?, string?)
	if #profile.clones <= 1 then
		return nil, "Keep at least one clone"
	end
	for index, clone in profile.clones do
		if clone.id == id then
			table.remove(profile.clones, index)
			local value = Rules.sellValue(clone)
			profile.coins += value
			return value
		end
	end
	return nil, "No such clone"
end

function Rules.sellValue(clone: Clone): number
	local mult = (Config.Mutations :: any)[clone.mut].mult
	return math.floor((Config.Kinds :: any)[clone.kind].price * mult * 0.5)
end

function Rules.income(profile: Profile): number
	local total = 0
	for _, clone in profile.clones do
		if clone.job == "work" then
			total += Config.IncomePerWorker * (Config.Mutations :: any)[clone.mut].mult
		end
	end
	return total
end

function Rules.cloneStats(profile: Profile, clone: Clone): (number, number)
	local kind = (Config.Kinds :: any)[clone.kind]
	local mult = (Config.Mutations :: any)[clone.mut].mult
		* (1 + Config.TrainingStep * profile.levels.Training)
	return kind.hp * mult, kind.damage * mult
end

function Rules.swordDamage(profile: Profile): number
	return Config.Sword.damage + Config.Sword.step * profile.levels.Sword
end

function Rules.health(profile: Profile): number
	return Config.Health.start + Config.Health.step * profile.levels.Health
end

-- Styles, finishing moves and boxes ---------------------------------------------------------

function Rules.hasStyle(profile: Profile, name: any): boolean
	local style = if type(name) == "string" then Powers.Styles[name] else nil
	return style ~= nil and profile.best >= style.unlock
end

function Rules.hasUlt(profile: Profile, name: any): boolean
	local ult = if type(name) == "string" then Powers.Ults[name] else nil
	if not ult then
		return false
	end
	return profile.ults[name] == true or (ult.style ~= nil and Rules.hasStyle(profile, ult.style))
end

-- The finishing moves a box can hold, in order, and each one's chance out of 100.
function Rules.boxOdds(): { { name: string, chance: number } }
	local inside, total = {}, {}
	for name, ult in Powers.Ults do
		if not ult.style then
			table.insert(inside, name)
			total[ult.rarity] = (total[ult.rarity] or 0) + 1
		end
	end
	table.sort(inside, function(a, b)
		return Powers.Ults[a].order < Powers.Ults[b].order
	end)
	local odds = {}
	for _, name in inside do
		local rarity = Powers.Ults[name].rarity
		table.insert(odds, { name = name, chance = Powers.Rarity[rarity].chance / total[rarity] })
	end
	return odds
end

-- Opens a box without asking for coins. `roll` is a random number from 0 up to 1.
function Rules.openBox(profile: Profile, roll: number): { ult: string, new: boolean, back: number }
	local odds, total = Rules.boxOdds(), 0
	if profile.dry >= Powers.Box.sure - 1 then -- this one is new for certain, if any are left
		local fresh = {}
		for _, each in odds do
			if not profile.ults[each.name] then
				table.insert(fresh, each)
			end
		end
		odds = if #fresh > 0 then fresh else odds
	end
	for _, each in odds do
		total += each.chance
	end
	local found, left = odds[#odds].name, roll * total
	for _, each in odds do
		left -= each.chance
		if left < 0 then
			found = each.name
			break
		end
	end
	local new = not profile.ults[found]
	profile.boxes += 1
	profile.dry = if new then 0 else profile.dry + 1
	profile.ults[found] = true
	local back = if new then 0 else Powers.Box.back
	profile.coins += back
	return { ult = found, new = new, back = back }
end

function Rules.buyBox(profile: Profile, roll: number): (any, string?)
	if profile.coins < Powers.Box.price then
		return nil, `You need {Powers.Box.price} coins`
	end
	profile.coins -= Powers.Box.price
	return Rules.openBox(profile, roll)
end

-- The first quest and eggs -----------------------------------------------------------------

-- A cage came home. Returns whether that started the quest.
function Rules.startQuest(profile: Profile): boolean
	if profile.step ~= "first" or profile.best < 1 then
		return false
	end
	profile.step, profile.did = "quest", { upgrades = 0, camps = 0 }
	return true
end

-- Counts an upgrade or a beaten camp. Returns whether that finished the quest, which pays at once.
function Rules.questDid(profile: Profile, what: string): boolean
	if profile.step ~= "quest" then
		return false
	end
	local quest: any = Config.Quest
	profile.did[what] = math.min(quest[what], profile.did[what] + 1)
	for name, done in profile.did do
		if done < quest[name] then
			return false
		end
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
	if not Rules.freeJob(profile) then
		local old = weakest(profile) :: Clone
		if multOf(old) >= mult then -- nothing weaker to replace: worth twice what selling it brings
			got.coins = Rules.sellValue({ id = 0, kind = kind, mut = mut, job = "army" }) * 2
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

-- An uneven loop round its own middle: the coast, or a row of mountains. Each wave is { how many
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

-- How far a spot is to the side of the line from a loop's middle through one of its passes.
function Rules.besidePass(loop: Loop, pass: number, x: number, z: number): number
	local dx, dz = x - loop.x, z - loop.z
	local far, turn = math.sqrt(dx * dx + dz * dz), math.rad(pass)
	return math.sqrt((math.sin(turn) * far - dx) ^ 2 + (-math.cos(turn) * far - dz) ^ 2)
end

-- The middle of one of Config.Places, at the height of its land.
function Rules.placeAt(place: any): Vector3
	return Vector3.new(place.x, Config.Lands[place.level].y, place.z) -- a land for each level
end

-- A danger mark on the ground: a circle, or with `wide` a fan (half its angle, in radians).
export type Mark = {
	x: number,
	z: number,
	r: number,
	dx: number?,
	dz: number?,
	wide: number?,
}

function Rules.inMark(mark: Mark, x: number, z: number): boolean
	local ox, oz = x - mark.x, z - mark.z
	local far = math.sqrt(ox * ox + oz * oz)
	if far > mark.r then
		return false
	elseif not mark.wide or far < 4 then
		return true
	end
	return (ox * mark.dx :: number + oz * mark.dz :: number) / far >= math.cos(mark.wide)
end

-- The single thing to do next, shown on the goal card and by the floor arrow: what the arrow leads
-- to ("none" hides it), the words (none hide the card) and the level of the next camp.
-- The guide only speaks up to the first cage and for the first egg.
function Rules.goal(profile: Profile, carrying: boolean): (string, string, number?)
	if carrying then
		return "home", "Run home with the cage!"
	elseif
		#profile.clones < 3
		and profile.best == 0
		and profile.coins >= Rules.clonePrice(profile, "Brawler")
	then
		return "machine", `Clone yourself! {#profile.clones}/3`
	elseif #profile.clones == 0 then
		return "machine", "Clone yourself!"
	end
	local level = math.min(profile.best + 1, #Config.Camps)
	local strong = if profile.step == "first" then nil else Rules.shouldFight(profile)
	if strong then
		return "swap", `Make your {strong.mut} {strong.kind} a fighter!`, level
	elseif profile.step == "first" then
		if profile.best > 0 then
			return "camp", "Take a cage home!", 1
		end
		return "camp", `Beat a level 1 camp: {Config.Camps[1].name}`, 1
	elseif profile.step == "quest" then
		local quest, did = Config.Quest, profile.did
		return "none",
			`Quest: {did.upgrades}/{quest.upgrades} upgrades, {did.camps}/{quest.camps} camps`,
			level
	elseif profile.step == "egg" then
		if profile.coins >= Config.Egg.price then
			return "egg", "Open an egg at home!", level
		end
		return "none", `Save {Config.Egg.price} coins for an egg`, level
	end
	return "none", "", level
end

return Rules
