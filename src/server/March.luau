--!strict
-- Long marches of clones: home when their player says retreat, and back to the player afterwards.
-- They keep to the roads, passes and bridges. The way is worked out here, beside the game, so that
-- a first look at the big map never stops the server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Paths = require(ReplicatedStorage.Shared.Paths)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Army = require(script.Parent.Army)

local FAR = 150 -- nearer than this, clones run straight to their player
local EVERY = 0.25

local March = {}
local since = 0

local function flat(at: Vector3): Vector3
	return Vector3.new(at.X, 0, at.Z)
end

-- The points on the way from a player to their home. Walked backwards it leads to the player.
local function wayHome(from: Vector3, gate: Vector3, places: { Paths.Walled }): { Vector3 }
	local points = { from }
	local at = from
	for _ = 1, 90 do
		if (at - gate).Magnitude < 20 then
			break
		end
		local ahead = flat(Paths.guide(at, gate, places))
		if (ahead - at).Magnitude < 1 then
			break
		end
		at = ahead
		table.insert(points, at)
		Paths.breathe()
	end
	return points
end

-- For a clone somewhere on that way: the next point toward the player, or nil when it is off it.
function March.back(points: { Vector3 }, at: Vector3): Vector3?
	local best, least = nil, math.huge
	for index, point in points do
		local far = (point - at).Magnitude
		if far < least then
			best, least = index, far
		end
	end
	if not best or least > 260 then
		return nil
	end
	return points[math.max(1, best - 1)]
end

-- A clone that steps off a dock on its way over the sea: where it comes ashore on the other side.
-- Its player may be the one with the boat, so it needs none itself.
function March.over(at: Vector3, way: Vector3): Vector3?
	if Rules.gapTo(Config.Sea, at.X, at.Z) > -8 then
		return nil
	end
	local docks = Rules.docks()
	local best, least = nil, 160
	for index, dock in docks do
		local far = (dock.at - at).Magnitude
		if far < least and (way - at):Dot(dock.way) > 0 then
			best, least = index, far
		end
	end
	if not best then
		return nil
	end
	local other = docks[if best % 2 == 1 then best + 1 else best - 1] -- they stand in pairs
	return other.at - other.way * 10
end

local function plan(leader: Army.Leader, squad: { Army.Unit }, places: { Paths.Walled })
	local gate = leader.gate
	if not gate then
		return
	end
	local home = flat(gate.Position)
	local here = Vector3.new(leader.x, 0, leader.z)
	local back = leader.order == "retreat"
	local points: { Vector3 }? = nil
	for _, unit in squad do
		local at = Vector3.new(unit.x, 0, unit.z)
		local way: Vector3? = nil
		if unit.aboard then
			unit.way = nil
			continue
		elseif back then
			if (home - at).Magnitude > 60 then
				way = flat(Paths.guide(at, home, places))
			end
		elseif leader.boat then
			way = at -- left on land: they wait until the boat is ashore again
		elseif (here - at).Magnitude > FAR then
			points = points or wayHome(here, home, places)
			way = March.back(points :: { Vector3 }, at)
		end
		local shore = way and way ~= at and March.over(at, way)
		if shore then
			unit.x, unit.z = shore.X + math.random(-5, 5), shore.Z + math.random(-5, 5)
			way = nil
		end
		unit.way = way
	end
end

-- places: the walls of every home and camp.
function March.start(places: { Paths.Walled })
	Paths.breathe = function()
		if os.clock() - since > 0.003 then
			task.wait()
			since = os.clock()
		end
	end
	task.spawn(function()
		while true do
			task.wait(EVERY)
			since = os.clock()
			local squads: { [Player]: { Army.Unit } } = {}
			for _, unit in Army.units do
				if unit.owner and not unit.working then
					local squad = squads[unit.owner] or {}
					squads[unit.owner] = squad
					table.insert(squad, unit)
				end
			end
			for player, squad in squads do
				local leader = Army.leaders[player]
				if leader then
					local ok, problem = pcall(plan, leader, squad, places)
					if not ok then
						warn("[March] " .. tostring(problem))
					end
				end
			end
		end
	end)
end

return March
