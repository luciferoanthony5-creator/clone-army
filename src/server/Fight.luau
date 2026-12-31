--!strict
-- What a player's own attacks do: the plain hit, the two moves of their style and the finishing
-- move. Clients only say which one and where they aim; range, waiting time, power and damage are
-- decided here. Clients draw it (client/Show.luau) from the "Move" and "Ult" messages.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Powers = require(ReplicatedStorage.Shared.Powers)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Wire = require(ReplicatedStorage.Shared.Wire)
local Army = require(script.Parent.Army)
local Camps = require(script.Parent.Camps)

export type State = {
	noGainUntil: number, -- a finishing move does not charge the next one
	sent: number, -- the power the player was last told
	grow: number, -- the Giant's size, 0 to 1
	grewAt: number,
	size: number, -- the scale the character has now
	readyAt: { [string]: number },
	safeUntil: number, -- nothing hurts during a finishing move
	dodgeUntil: number, -- nor during a dash cut
	quick: boolean, -- testers: no waiting, power always full
	safe: boolean, -- testers: never hurt
	freshUntil: number, -- just started: at peace with other players
	swing: Rules.Swing?, -- the last plain hit with a weapon in the hand
	restUntil: number, -- no clash before then
	combo: number, -- which hit of the row the last plain hit was: see Rules.comboNext
	comboAt: number,
	armyLeft: number, -- what the clones of others may still take at `armyAt`: see Rules.armyDamage
	armyAt: number,
}

local Fight = {}
Fight.states = {} :: { [Player]: State }
-- Set by the game: takes the health of a player hit by another one.
Fight.onRivalHit = function(_player: Player, _damage: number, _by: Player, _ult: boolean?) end

function Fight.new(): State
	return {
		noGainUntil = 0,
		sent = -1,
		grow = 0,
		grewAt = 0,
		size = 1,
		readyAt = {},
		safeUntil = 0,
		dodgeUntil = 0,
		quick = false,
		safe = false,
		freshUntil = 0,
		armyLeft = 0,
		armyAt = 0,
		swing = nil,
		restUntil = 0,
		combo = 0,
		comboAt = 0,
	}
end

function Fight.isSafe(fight: State): boolean
	return fight.safe or os.clock() < math.max(fight.safeUntil, fight.dodgeUntil)
end

-- A flat unit vector out of whatever a client sent, or nil.
local function flat(value: any): Vector3?
	if
		typeof(value) ~= "Vector3"
		or value ~= value
		or math.abs(value.X) + math.abs(value.Z) > 1e6
	then
		return nil
	end
	local way = Vector3.new(value.X, 0, value.Z)
	return if way.Magnitude > 0.01 then way.Unit else nil
end

local function mayFight(player: Player, fight: State): boolean
	local leader = Army.leaders[player]
	return leader ~= nil
		and leader.alive
		and not leader.boat
		and not Camps.carriedBy(player)
		and os.clock() >= fight.safeUntil - 0.2 -- not in the middle of a finishing move
end

-- Slightly early requests are fine: the client's clock and the network are not exact.
local function ready(fight: State, name: string, wait: number): boolean
	local now = os.clock()
	if not fight.quick and now < (fight.readyAt[name] or 0) then
		return false
	end
	fight.readyAt[name] = now + wait * 0.9
	return true
end

-- heavy: the enemies it hits stop for a blink on the player's screen; "throw": then they fly.
local function strike(
	player: Player,
	units: { Army.Unit },
	damage: number,
	push: Vector3 | number,
	heavy: (boolean | string)?
)
	local hits, guards = {}, false
	local leader = Army.leaders[player]
	for _, unit in units do
		guards = guards or not unit.owner
		if not unit.boss then
			local out = push
			if typeof(out) == "number" then
				local way = Vector3.new(unit.x - leader.x, 0, unit.z - leader.z)
				out = if way.Magnitude > 0.1 then way.Unit * out else Vector3.zero
			end
			unit.x += (out :: Vector3).X
			unit.z += (out :: Vector3).Z
		end
		table.insert(hits, {
			id = unit.id,
			x = unit.x,
			z = unit.z,
			damage = math.round(damage),
			big = unit.boss,
		})
		Army.hurt(unit, damage, player)
	end
	if #hits > 0 then
		Wire.get("Fx"):FireClient(player, "Hits", hits, heavy)
	end
	return guards -- only these charge the finishing move: a fight between players pays nothing
end

-- Whether another player can hurt this one now.
local function exposed(player: Player): boolean
	local leader, fight = Army.leaders[player], Fight.states[player]
	return leader ~= nil
		and fight ~= nil
		and leader.alive
		and not leader.boat
		and not Fight.isSafe(fight)
		and os.clock() > fight.freshUntil
		and not Rules.inTown(leader.x, leader.z)
end

Army.onCloneHit = function(rival, damage, by)
	local human = rival.Character and rival.Character:FindFirstChildOfClass("Humanoid")
	if human and exposed(rival) then
		Army.engage(by, rival)
		local fight, now = Fight.states[rival], os.clock()
		local taken, left =
			Rules.armyDamage(damage, human.MaxHealth, fight.armyLeft, fight.armyAt, now)
		if taken >= 1 then -- otherwise the army has done all it may for now
			fight.armyLeft, fight.armyAt = left, now
			Fight.onRivalHit(rival, taken, by)
		end
	end
end

-- The other players for whom `test` holds and who may be hurt: nobody in the town or on a boat,
-- nobody who has just started, and nothing at all from someone who stands in the town.
local function rivals(player: Player, test: (number, number, number) -> boolean): { Player }
	local found = {}
	local me = Army.leaders[player]
	if not me or me.boat or Rules.inTown(me.x, me.z) then
		return found
	end
	for other, leader in Army.leaders do
		local fight = Fight.states[other]
		if other ~= player and fight and exposed(other) and test(leader.x, leader.z, 1) then
			table.insert(found, other)
		end
	end
	return found
end

-- throw: the way they fly.
local function strikeRivals(
	player: Player,
	list: { Player },
	damage: number,
	ult: boolean?,
	throw: Vector3?
)
	local hits = {}
	for _, other in list do
		local human = other.Character and other.Character:FindFirstChildOfClass("Humanoid")
		local leader = Army.leaders[other]
		if human and leader then
			local taken = Rules.duelDamage(damage, human.MaxHealth, ult)
			table.insert(hits, {
				user = other.UserId,
				x = leader.x,
				z = leader.z,
				damage = math.round(taken),
			})
			Army.engage(player, other)
			if throw then
				Wire.get("Fx")
					:FireAllClients("Thrown", { user = other.UserId, dx = throw.X, dz = throw.Z })
			end
			Fight.onRivalHit(other, taken, player, ult)
		end
	end
	if #hits > 0 then
		Wire.get("Fx"):FireClient(player, "Hits", hits)
	end
end

-- Two weapons meet: sparks for everyone near, and those who swung are pushed apart.
local function clash(a: Player, x: number, z: number, b: Player?)
	local leader = Army.leaders[a]
	Wire.get("Fx"):FireAllClients("Clash", {
		x = (leader.x + x) / 2,
		z = (leader.z + z) / 2,
		users = { a.UserId, if b then b.UserId else nil },
	})
end

-- A guard's blow at a player who is swinging at it: the weapons meet and nobody is hurt.
function Fight.parries(player: Player, unit: Army.Unit): boolean
	local fight, now = Fight.states[player], os.clock()
	if
		not fight
		or now < fight.restUntil
		or unit.boss
		or unit.kind == "Archer"
		or not Rules.meets(fight.swing, unit.x, unit.z, now)
	then
		return false
	end
	fight.restUntil = now + Config.Clash.restGuard
	fight.swing = nil
	clash(player, unit.x, unit.z)
	local leader = Army.leaders[player]
	local way = flat(Vector3.new(unit.x - leader.x, 0, unit.z - leader.z)) or Vector3.zAxis
	unit.x += way.X * 3
	unit.z += way.Z * 3
	unit.cool += 0.4
	return true
end

-- A plain hit on players counts a moment later, so that a swing against it can still meet it.
local function swingAtRivals(
	player: Player,
	fight: State,
	swing: Rules.Swing,
	damage: number,
	single: boolean,
	throw: Vector3?
)
	task.delay(Config.Clash.wait, function()
		local me, now = Army.leaders[player], os.clock()
		if not me or not me.alive then
			return
		end
		local list = rivals(player, function(x, z, extra)
			return Rules.meets({
				at = now,
				x = me.x,
				z = me.z,
				dx = swing.dx,
				dz = swing.dz,
				reach = swing.reach - 3 + extra,
			}, x, z, now)
		end)
		table.sort(list, function(a, b)
			local one, two = Army.leaders[a], Army.leaders[b]
			return Army.distance(one.x, one.z, me.x, me.z) < Army.distance(two.x, two.z, me.x, me.z)
		end)
		if single then
			list = { list[1] }
		elseif fight.swing ~= swing then
			return -- this swing has met another weapon already
		end
		for _, other in list do
			local theirs = Fight.states[other]
			if
				not single
				and now > math.max(fight.restUntil, theirs.restUntil)
				and Rules.meets(theirs.swing, me.x, me.z, now)
			then
				fight.restUntil, theirs.restUntil = now + Config.Clash.rest, now + Config.Clash.rest
				fight.swing, theirs.swing = nil, nil
				local leader = Army.leaders[other]
				Army.engage(player, other)
				clash(player, leader.x, leader.z, other)
				return
			end
		end
		strikeRivals(player, list, damage, nil, throw)
	end)
end

-- Fills the finishing move a little.
function Fight.charge(profile: Rules.Profile, fight: State, power: number)
	if os.clock() > fight.noGainUntil then
		profile.power = math.min(100, profile.power + power)
	end
end

local function gain(profile: Rules.Profile, fight: State, power: number)
	Fight.charge(profile, fight, power)
	if profile.style == "Giant" then
		fight.grow = math.min(1, fight.grow + Powers.Grow.hit)
		fight.grewAt = os.clock()
	end
end

local function damageOf(profile: Rules.Profile, fight: State, mult: number): number
	return Rules.swordDamage(profile) * mult * (1 + fight.grow * Powers.Grow.damage)
end

function Fight.swing(player: Player, profile: Rules.Profile, fight: State, direction: any)
	local way = flat(direction)
	local attack = Powers.Styles[profile.style].attack
	local star = attack.range > 30 -- a thrown star: no weapon to clash with, and no row of hits
	local begun, combo = os.clock(), Powers.Combo
	local step = if star
		then 1
		else Rules.comboNext(fight.combo, begun - fight.comboAt, attack.cooldown)
	local wait = Rules.comboWait(step, attack.cooldown)
	if not way or not mayFight(player, fight) or not ready(fight, "attack", wait) then
		return
	end
	fight.combo, fight.comboAt = step, begun
	local last = step == combo.hits
	local hit = {
		user = player.UserId,
		style = profile.style,
		dx = way.X,
		dz = way.Z,
		size = fight.size,
		step = step,
	}
	for other in Army.leaders do -- the player's own screen shows it already
		if other ~= player then
			Wire.get("Fx"):FireClient(other, "Swing", hit)
		end
	end
	local range = attack.range * (1 + fight.grow * Powers.Grow.size)
	local here = Army.leaders[player]
	local swing: Rules.Swing =
		{ at = begun, x = here.x, z = here.z, dx = way.X, dz = way.Z, reach = range }
	fight.swing = if star then nil else swing
	fight.freshUntil = 0
	local damage = damageOf(profile, fight, attack.mult * (if last then combo.last else 1))
	local function land()
		local leader = Army.leaders[player]
		if not leader or not leader.alive then
			return
		end
		local units = Army.inFront(player, way.X, way.Z, range)
		-- one star is for whoever is nearest, and guards come first
		if not star or #units == 0 then
			swingAtRivals(player, fight, swing, damage, star, if last then way else nil)
		end
		if star then
			table.sort(units, function(a, b)
				return Army.distance(a.x, a.z, leader.x, leader.z)
					< Army.distance(b.x, b.z, leader.x, leader.z)
			end)
			units = { units[1] }
		end
		local push = way * (if last then combo.push else 2)
		if strike(player, units, damage, push, if last then "throw" else nil) then
			gain(profile, fight, Powers.Gain.attack * wait)
		end
		if last then
			for _, unit in units do
				if not unit.boss and not unit.dead then
					unit.busy = math.max(unit.busy or 0, os.clock() + combo.stun)
				end
			end
		end
	end
	if last then
		task.delay(combo.land, land)
	else
		land()
	end
end

-- A dash moves only the player's own body; the others get to see it.
function Fight.dash(player: Player, fight: State, direction: any)
	local way = flat(direction)
	if not way or not mayFight(player, fight) or not ready(fight, "dash", Powers.Dash.cooldown) then
		return
	end
	for other in Army.leaders do
		if other ~= player then
			Wire.get("Fx")
				:FireClient(other, "Dash", { user = player.UserId, dx = way.X, dz = way.Z })
		end
	end
end

function Fight.move(
	player: Player,
	profile: Rules.Profile,
	fight: State,
	slot: any,
	direction: any,
	aim: any
)
	local style = Powers.Styles[profile.style]
	local name = if slot == 1 or slot == 2 then style.moves[slot] else nil
	local way = flat(direction)
	if not name or not way or not mayFight(player, fight) then
		return
	end
	local move = Powers.Moves[name]
	if not ready(fight, name, move.cooldown) then
		return
	end
	fight.freshUntil = 0
	local leader = Army.leaders[player]
	local from = Vector3.new(leader.x, 0, leader.z)
	local size = 1 + fight.grow * Powers.Grow.size
	local at = from
	if move.shape == "front" then
		at = from + way * move.ahead * size
	elseif move.shape == "aim" then
		at = from + way * move.reach * 0.6
		if typeof(aim) == "Vector3" and aim == aim and aim.Magnitude < 1e5 then
			local off = Vector3.new(aim.X - from.X, 0, aim.Z - from.Z)
			at = from + (if off.Magnitude > move.reach then off.Unit * move.reach else off)
		end
	end
	local radius = move.radius * size
	local prey: Army.Unit? = nil
	if move.shape == "through" then
		local unit = if type(aim) == "number" then Army.units[aim] else nil
		if
			unit
			and Army.hostile(player, unit)
			and not unit.dead
			and Army.distance(unit.x, unit.z, from.X, from.Z) < move.reach + 8
		then
			prey = unit
			fight.dodgeUntil = os.clock() + move.charge + move.times * move.every
			if not unit.boss then -- held in place, so no pass misses
				unit.busy = fight.dodgeUntil
			end
		end
	end
	Wire.get("Fx"):FireAllClients("Move", {
		user = player.UserId,
		move = name,
		x = from.X,
		z = from.Z,
		dx = way.X,
		dz = way.Z,
		atX = at.X,
		atZ = at.Z,
		size = size,
		prey = prey and prey.id,
	})
	if move.shape == "through" then
		local gained = false
		local along = if prey then 0 else move.long
		for pass = 1, if prey then move.times else 1 do
			task.delay(move.charge + (pass - 0.5) * move.every, function()
				if not Army.leaders[player] then
					return
				end
				if prey then
					at = Vector3.new(prey.x, 0, prey.z)
				end
				local function touched(x: number, z: number, extra: number): boolean
					local ox, oz = x - at.X, z - at.Z
					local on = math.clamp(ox * way.X + oz * way.Z, 0, along)
					return Army.distance(ox, oz, way.X * on, way.Z * on) <= radius + extra
				end
				local units = Army.inside(player, touched)
				local mult = if prey then move.mult else move.mult * 3
				strikeRivals(player, rivals(player, touched), damageOf(profile, fight, mult))
				if
					strike(player, units, damageOf(profile, fight, mult), 0.2, true) and not gained
				then
					gained = true
					gain(profile, fight, Powers.Gain.move)
				end
			end)
		end
		return
	end
	local times = move.times or 1
	local gained = false
	for each = 0, times - 1 do
		task.delay(move.delay + each * (move.every or 0), function()
			if not Army.leaders[player] then
				return
			end
			if move.shape == "self" then -- stays with the player
				at = Vector3.new(leader.x, 0, leader.z)
			end
			local function touched(x: number, z: number, extra: number): boolean
				return Army.distance(x, z, at.X, at.Z) <= radius + extra
			end
			local units = Army.inside(player, touched)
			strikeRivals(player, rivals(player, touched), damageOf(profile, fight, move.mult))
			if
				strike(player, units, damageOf(profile, fight, move.mult), move.push or 0.6, true)
				and not gained
			then
				gained = true
				gain(profile, fight, Powers.Gain.move)
			end
		end)
	end
end

function Fight.ult(player: Player, profile: Rules.Profile, fight: State, direction: any)
	local way = flat(direction)
	if not way or not mayFight(player, fight) or (profile.power < 100 and not fight.quick) then
		return
	end
	local ult = Powers.Ult
	local windup, length = Powers.ultTime(profile.ult)
	local leader = Army.leaders[player]
	-- aimed at whoever is nearest ahead, so the moment is about them
	local ahead, near = ult.ahead, 45
	for _, unit in Army.inFront(player, way.X, way.Z, near) do
		local far = Army.distance(unit.x, unit.z, leader.x, leader.z)
		if far < near then
			near = far
			ahead = math.max(far, ult.least)
			way = flat(Vector3.new(unit.x - leader.x, 0, unit.z - leader.z)) or way
		end
	end
	local at = Vector3.new(leader.x, 0, leader.z) + way * ahead
	profile.power = 0
	fight.freshUntil = 0
	fight.noGainUntil = os.clock() + length + 0.5
	fight.safeUntil = os.clock() + length
	local function touched(x: number, z: number, extra: number): boolean
		return Army.distance(x, z, at.X, at.Z) <= ult.radius + extra
	end
	local function caught()
		return Army.inside(player, touched)
	end
	local foes = {}
	for _, unit in caught() do -- everyone in it stops and stares
		unit.busy = os.clock() + windup + 0.2
		if #foes < 14 then
			table.insert(foes, { x = unit.x, z = unit.z })
		end
	end
	Wire.get("Fx"):FireAllClients("Ult", {
		user = player.UserId,
		ult = profile.ult,
		x = at.X,
		z = at.Z,
		dx = way.X,
		dz = way.Z,
		fx = leader.x,
		fz = leader.z,
		foes = foes,
	})
	local damage = Rules.swordDamage(profile) * ult.mult
	task.delay(windup, function()
		if Army.leaders[player] then
			strikeRivals(player, rivals(player, touched), damage, true)
			strike(player, caught(), damage, 6)
		end
	end)
end

-- Every tick: tells the player their power and lets a Giant shrink again.
function Fight.step(player: Player, profile: Rules.Profile, fight: State, dt: number)
	if fight.quick then
		profile.power = 100
	end
	if profile.power ~= fight.sent then
		fight.sent = profile.power
		Wire.get("Fx"):FireClient(player, "Power", profile.power)
	end
	if profile.style ~= "Giant" then
		fight.grow = 0
	elseif os.clock() - fight.grewAt > Powers.Grow.hold then
		fight.grow = math.max(0, fight.grow - Powers.Grow.fade * dt)
	end
	local character = player.Character
	local human = character and character:FindFirstChildOfClass("Humanoid")
	local size = if Camps.carriedBy(player)
		then fight.size -- the cage on the back must not change size on the way
		else 1 + math.round(fight.grow * 6) / 6 * Powers.Grow.size
	if character and human and human.Health > 0 and math.abs(size - fight.size) > 0.01 then
		fight.size = size
		character:ScaleTo(size)
	end
end

return Fight
