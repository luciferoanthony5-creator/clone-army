--!strict
-- What a player's own attacks do: the plain hit, the two moves of their style and the finishing
-- move. Clients only say which one and where they aim; range, waiting time, power and damage are
-- decided here. Clients draw it (client/Show.luau) from the "Move" and "Ult" messages.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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
}

local Fight = {}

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

-- heavy: the enemies it hits stop for a blink on the player's screen.
local function strike(
	player: Player,
	units: { Army.Unit },
	damage: number,
	push: Vector3 | number,
	heavy: boolean?
)
	local hits = {}
	local leader = Army.leaders[player]
	for _, unit in units do
		if not unit.boss then
			local out = push
			if typeof(out) == "number" then
				local way = Vector3.new(unit.x - leader.x, 0, unit.z - leader.z)
				out = if way.Magnitude > 0.1 then way.Unit * out else Vector3.zero
			end
			unit.x += (out :: Vector3).X
			unit.z += (out :: Vector3).Z
		end
		table.insert(hits, { x = unit.x, z = unit.z, damage = math.round(damage), big = unit.boss })
		Army.hurt(unit, damage, player)
	end
	if #hits > 0 then
		Wire.get("Fx"):FireClient(player, "Hits", hits, heavy)
	end
	return #hits > 0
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
	if not way or not mayFight(player, fight) or not ready(fight, "attack", attack.cooldown) then
		return
	end
	local hit =
		{ user = player.UserId, style = profile.style, dx = way.X, dz = way.Z, size = fight.size }
	for other in Army.leaders do -- the player's own screen shows it already
		if other ~= player then
			Wire.get("Fx"):FireClient(other, "Swing", hit)
		end
	end
	local range = attack.range * (1 + fight.grow * Powers.Grow.size)
	local units = Army.inFront(player, way.X, way.Z, range)
	if attack.range > 30 then -- one star, for whoever is nearest
		local leader = Army.leaders[player]
		table.sort(units, function(a, b)
			return Army.distance(a.x, a.z, leader.x, leader.z)
				< Army.distance(b.x, b.z, leader.x, leader.z)
		end)
		units = { units[1] }
	end
	if strike(player, units, damageOf(profile, fight, attack.mult), way * 2) then
		gain(profile, fight, Powers.Gain.attack * attack.cooldown)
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
			and not unit.owner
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
				local units = Army.inside(function(x, z, extra)
					local ox, oz = x - at.X, z - at.Z
					local on = math.clamp(ox * way.X + oz * way.Z, 0, along)
					return Army.distance(ox, oz, way.X * on, way.Z * on) <= radius + extra
				end)
				local mult = if prey then move.mult else move.mult * 3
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
			local units = Army.inside(function(x, z, extra)
				return Army.distance(x, z, at.X, at.Z) <= radius + extra
			end)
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
	fight.noGainUntil = os.clock() + length + 0.5
	fight.safeUntil = os.clock() + length
	local function caught()
		return Army.inside(function(x, z, extra)
			return Army.distance(x, z, at.X, at.Z) <= ult.radius + extra
		end)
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
