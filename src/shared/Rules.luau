--!strict
-- Pure rules: no instances, no services. Everything here is covered by server/Tests.luau.
local Config = require(script.Parent.Config)

export type Clone = { id: number, kind: string, mut: string, job: string }
export type Profile = {
	coins: number,
	clones: { Clone },
	nextId: number,
	levels: { [string]: number },
	best: number, -- highest camp level cleared
	pods: number, -- pods carried home
	volume: { [string]: number }, -- the Music and Effects sliders, 0 to 1
}

local Rules = {}

function Rules.newProfile(): Profile
	return {
		coins = Config.StartCoins,
		clones = {},
		nextId = 1,
		levels = { Army = 0, Work = 0, Training = 0, Sword = 0 },
		best = 0,
		pods = 0,
		volume = { Music = 1, Effects = 1 },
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
				return false,
					if job == "army" then "Your army is full" else "Every work spot is taken"
			end
			clone.job = job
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

-- A spot on a circle round the middle of the island; angles go clockwise from -Z.
function Rules.onRing(angle: number, radius: number): Vector3
	local turn = math.rad(angle)
	return Vector3.new(math.sin(turn) * radius, 0, -math.cos(turn) * radius)
end

-- The middle of one of Config.Places, at the height of its land.
function Rules.placeAt(place: any): Vector3
	local at = if place.angle
		then Rules.onRing(place.angle, place.far)
		else Vector3.new(place.x, 0, place.z)
	return Vector3.new(at.X, Config.Lands[place.level].y, at.Z) -- a land for each level
end

local function flat(at: Vector3): number
	return math.sqrt(at.X * at.X + at.Z * at.Z)
end

-- How many mountain rings lie outside a spot.
local function depth(far: number): number
	local count = 0
	for _, wall in Config.Walls do
		if far < wall.radius then
			count += 1
		end
	end
	return count
end

-- The next spot to walk to on the way from one place to another: a mountain ring is crossed at one
-- of its passes, and the way round a ring bends instead of going over the peaks.
function Rules.route(from: Vector3, to: Vector3): Vector3
	local here, there = flat(from), flat(to)
	local inside, wanted = depth(here), depth(there)
	local goal, crossing = to, nil
	if inside ~= wanted then
		local inward = wanted > inside
		local wall = Config.Walls[if inward then inside + 1 else inside]
		crossing = wall
		local best = math.huge
		for _, pass in wall.passes do
			local middle = Rules.onRing(pass, wall.radius)
			local cost = flat(middle - from) + flat(to - middle)
			if cost < best then
				best = cost
				-- lined up with the opening: go through it, else walk up to it first
				local side = if inward then 1 else -1
				local near = flat(middle - from) < 62 and flat(Rules.onRing(pass, here) - from) < 14
				goal = Rules.onRing(pass, wall.radius + side * (if near then -60 else 45))
			end
		end
	end
	for _, wall in Config.Walls do -- still in a pass that was just crossed: walk out of it first
		if wall ~= crossing and math.abs(here - wall.radius) < 42 then
			for _, pass in wall.passes do
				if flat(Rules.onRing(pass, here) - from) < 40 then
					local side = if here < wall.radius then -1 else 1
					local out = Rules.onRing(pass, wall.radius + side * 55)
					return Vector3.new(out.X, to.Y, out.Z)
				end
			end
		end
	end
	local inner = Config.Walls[inside + 1]
	if inner then -- keep clear of the mountains in the middle
		local way = goal - from
		local long = math.max(flat(way), 0.01)
		local along = math.clamp(-(from.X * way.X + from.Z * way.Z) / (long * long), 0, 1)
		if flat(from + way * along) < inner.radius + 28 then
			local a, b = math.atan2(from.X, -from.Z), math.atan2(goal.X, -goal.Z)
			local turn = (b - a + math.pi) % (math.pi * 2) - math.pi
			if math.abs(turn) > 0.3 then
				local outer = Config.Walls[inside]
				local lane = if outer then (outer.radius + inner.radius) / 2 else inner.radius + 110
				goal = Rules.onRing(math.deg(a + math.clamp(turn, -0.45, 0.45)), lane)
			end
		end
	end
	return Vector3.new(goal.X, to.Y, goal.Z)
end

-- A home or camp: walls round a square, open at the front (+Z of the frame).
export type Walled = { frame: CFrame, radius: number }

-- Whether a straight walk would touch a square of this half size round the middle.
local function touches(from: Vector3, to: Vector3, half: number): boolean
	local enter, leave = 0, 1
	for _, axis in { "X", "Z" } do
		local start, way = (from :: any)[axis], (to :: any)[axis] - (from :: any)[axis]
		if math.abs(way) < 0.001 then
			if math.abs(start) >= half then
				return false
			end
		else
			local a, b = (-half - start) / way, (half - start) / way
			enter, leave = math.max(enter, math.min(a, b)), math.min(leave, math.max(a, b))
		end
	end
	return enter < leave
end

-- Round the walls by their corners when they are in the way. Relative to the middle.
local function around(from: Vector3, to: Vector3, radius: number): Vector3
	-- someone already pressed against a wall must still be able to leave it
	local half = math.min(radius + 4, math.max(math.abs(from.X), math.abs(from.Z)) - 0.5)
	if not touches(from, to, half) then
		return to
	end
	local corners = {}
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			table.insert(corners, Vector3.new(x * (radius + 9), to.Y, z * (radius + 9)))
		end
	end
	-- The true length of the rest of the way: with a rough one the arrow flips between corners.
	local function rest(corner: Vector3): number
		if not touches(corner, to, radius + 4) then
			return flat(to - corner)
		end
		local least = math.huge
		for _, second in corners do
			if not touches(corner, second, radius + 4) and not touches(second, to, radius + 4) then
				least = math.min(least, flat(second - corner) + flat(to - second))
			end
		end
		return least
	end
	local best, bestCost = to, math.huge
	for _, corner in corners do
		if flat(corner - from) > 3 and not touches(from, corner, half) then
			local cost = flat(corner - from) + rest(corner)
			if cost < bestCost then
				best, bestCost = corner, cost
			end
		end
	end
	return best
end

-- The next spot to walk to: out of and into places by their open front, round every wall and
-- through the mountains by their passes.
function Rules.guide(from: Vector3, to: Vector3, places: { Walled }): Vector3
	local goal = to
	for _, place in places do
		local a, b = place.frame:PointToObjectSpace(from), place.frame:PointToObjectSpace(to)
		local way = Rules.throughGate(a, b, place.radius)
		if way ~= b then
			goal = place.frame:PointToWorldSpace(way)
			if math.max(math.abs(a.X), math.abs(a.Z)) < place.radius then
				return goal -- out of here first
			end
		end
	end
	local spot = Rules.route(from, goal)
	for _, place in places do
		if flat(place.frame.Position - from) < place.radius * 2 + 50 then
			local a, b = place.frame:PointToObjectSpace(from), place.frame:PointToObjectSpace(spot)
			local outside = math.max(math.abs(a.X), math.abs(a.Z)) >= place.radius
			if outside and math.max(math.abs(b.X), math.abs(b.Z)) >= place.radius then
				local way = around(a, b, place.radius)
				if way ~= b then
					return place.frame:PointToWorldSpace(way)
				end
			end
		end
	end
	return spot
end

-- The single thing to do next, shown on the goal card and by the floor arrow.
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
	return "camp", `Beat a level {level} camp: {(Config.Camps :: any)[level].name}`, level
end

return Rules
