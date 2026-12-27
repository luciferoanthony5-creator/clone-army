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

local function marksFor(unit: Army.Unit, name: string, x: number, z: number): { Rules.Mark }
	local move = (Config.BeastMoves :: any)[name]
	if name == "stomp" then
		return { { x = unit.x, z = unit.z, r = move.radius } }
	elseif name == "breath" then
		local far = math.max(Army.distance(unit.x, unit.z, x, z), 0.1)
		return {
			{
				x = unit.x,
				z = unit.z,
				r = move.radius,
				dx = (x - unit.x) / far,
				dz = (z - unit.z) / far,
				wide = move.wide,
			},
		}
	end
	local marks, near = {}, foes(unit)
	for _ = 1, math.min(move.count, #near) do -- stars fall where people stand
		local aim = table.remove(near, math.random(#near)) :: any
		table.insert(marks, { x = aim.x, z = aim.z, r = move.radius })
	end
	return marks
end

local function strike(unit: Army.Unit, name: string, marks: { Rules.Mark })
	if unit.dead then
		return
	end
	local move = (Config.BeastMoves :: any)[name]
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
	local name = Config.BeastOrder[(unit.moves :: number - 1) % #Config.BeastOrder + 1]
	local move = (Config.BeastMoves :: any)[name]
	local marks = marksFor(unit, name, x, z)
	unit.busy = now + move.windup + 0.5
	unit.nextMove = now + move.windup + Config.BeastRest
	Wire.get("Fx"):FireAllClients("Beast", {
		id = unit.id,
		move = name,
		marks = marks,
		windup = move.windup,
		name = if unit.moves == 1 then unit.beast else nil, -- its first move: introduce it
		x = x,
		z = z,
	})
	task.delay(move.windup, strike, unit, name, marks)
	return true
end

return Beasts
