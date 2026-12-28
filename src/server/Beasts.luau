--!strict
-- The beast bosses' big moves. Each is marked on the ground first, so players can run out of it;
-- after the wind-up everything still inside is hit. Clients draw it (client/Beasts.luau).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Wire = require(ReplicatedStorage.Shared.Wire)
local Army = require(script.Parent.Army)

local Beasts = {}

-- Everyone a beast could aim at: clones out fighting, and players on their feet.
local function foes(unit: Army.Unit): { { x: number, z: number } }
	local list: { any } = {}
	for _, leader in Army.leaders do
		if leader.alive then
			table.insert(list, leader)
		end
	end
	for _, other in Army.units do
		if other.owner and not other.working then
			table.insert(list, other)
		end
	end
	local near = {}
	for _, each in list do
		if Army.distance(each.x, each.z, unit.x, unit.z) < Config.CampLeash then
			table.insert(near, each)
		end
	end
	return near
end

-- How far a beast may go along a way without leaving its place.
local ROOM = 40
local function room(unit: Army.Unit, dx: number, dz: number, far: number): number
	while
		far > 0
		and Army.distance(unit.x + dx * far, unit.z + dz * far, unit.camp.x, unit.camp.z) > ROOM
	do
		far -= 2
	end
	return math.max(far, 0)
end

-- Where a move lands, and where it takes the beast itself.
local function marksFor(unit: Army.Unit, move: any, x: number, z: number): ({ Rules.Mark }, any)
	local away = Army.distance(unit.x, unit.z, x, z)
	local far = math.max(away, 0.1)
	local dx, dz = (x - unit.x) / far, (z - unit.z) / far
	if move.shape == "circle" or move.shape == "ring" then
		return { { x = unit.x, z = unit.z, r = move.radius, inner = move.inner } }, nil
	elseif move.shape == "fan" then
		return {
			{ x = unit.x, z = unit.z, r = move.radius, dx = dx, dz = dz, wide = move.wide },
		},
			nil
	elseif move.shape == "cracks" then -- the first one runs at its foe
		local marks: { Rules.Mark } = {}
		for each = 0, move.count - 1 do
			local turn = each * math.pi * 2 / move.count
			local c, s = math.cos(turn), math.sin(turn)
			table.insert(marks, {
				x = unit.x,
				z = unit.z,
				r = move.radius,
				dx = dx * c - dz * s,
				dz = dx * s + dz * c,
				across = move.across,
			})
		end
		return marks, nil
	elseif move.shape == "line" then
		local run = room(unit, dx, dz, move.radius)
		return {
			{
				x = unit.x,
				z = unit.z,
				r = run + 16, -- its head reaches past its feet
				dx = dx,
				dz = dz,
				across = move.across,
			},
		}, { x = unit.x + dx * run, z = unit.z + dz * run }
	elseif move.shape == "leap" then
		local run = room(unit, dx, dz, math.min(away, move.reach))
		local to = { x = unit.x + dx * run, z = unit.z + dz * run }
		return { { x = to.x, z = to.z, r = move.radius } }, to
	end
	local marks, near = {}, foes(unit)
	for _ = 1, math.min(move.count, #near) do -- it falls where people stand
		local aim = table.remove(near, math.random(#near)) :: any
		table.insert(marks, { x = aim.x, z = aim.z, r = move.radius })
	end
	return marks, nil
end

local function strike(unit: Army.Unit, move: any, marks: { Rules.Mark })
	if unit.dead then
		return
	end
	local function inside(x: number, z: number): boolean
		for _, mark in marks do
			if Rules.inMark(mark, x, z) then
				return true
			end
		end
		return false
	end
	for _, other in table.clone(Army.units) do
		if other.owner and not other.working and inside(other.x, other.z) then
			Army.hurt(other, move.damage)
		end
	end
	for player, leader in Army.leaders do
		if leader.alive and inside(leader.x, leader.z) then
			Army.onPlayerHit(player, move.toPlayer)
		end
	end
end

-- Called while a beast has someone to fight; true when it starts a big move.
Army.onBeastTurn = function(unit: Army.Unit, x: number, z: number): boolean
	local now = os.clock()
	if now < (unit.nextMove or 0) then
		return false
	elseif not unit.nextMove then
		unit.nextMove = now + 2 -- a moment to see it first
		return false
	end
	unit.moves = (unit.moves or 0) + 1
	local moves = Config.BeastMoves[unit.beast :: string]
	local move = moves[(unit.moves :: number - 1) % #moves + 1]
	local marks, to = marksFor(unit, move, x, z)
	local start = 0 -- seconds until it sets off: a leap ends with the hit, a run starts with it
	if to then
		start = if move.shape == "leap" then move.windup - move.travel else move.windup - 0.1
		unit.slide = {
			x = unit.x,
			z = unit.z,
			toX = to.x,
			toZ = to.z,
			from = now + start,
			till = now + start + move.travel,
		}
	end
	unit.busy = now + math.max(move.windup + 0.5, start + (move.travel or 0) + 0.3)
	unit.nextMove = now + move.windup + Config.BeastRest
	Wire.get("Fx"):FireAllClients("Beast", {
		id = unit.id,
		move = move.name,
		marks = marks,
		windup = move.windup,
		travel = if to
			then {
				fromX = unit.x,
				fromZ = unit.z,
				x = to.x,
				z = to.z,
				start = start,
				seconds = move.travel,
			}
			else nil,
		name = if unit.moves == 1 then unit.beast else nil, -- its first move: introduce it
		x = x,
		z = z,
	})
	task.delay(move.windup, strike, unit, move, marks)
	return true
end

return Beasts
