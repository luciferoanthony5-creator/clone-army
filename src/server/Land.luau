--!strict
-- The shape of the island (its numbers are in Config): a wide meadow, then three uneven loops
-- of mountains with a harder land inside each. `Land.at` is a pure function of x and z; `Land.build`
-- writes it into Terrain. Roads, homes and camps flatten the ground under them, so everything can
-- be walked to.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)

local Land = {}

local WATER = -3
local WALLS = Config.Walls

local function smooth(from: number, to: number, value: number): number
	local t = math.clamp((value - from) / (to - from), 0, 1)
	return t * t * (3 - 2 * t)
end

local function noise(x: number, z: number, size: number, seed: number): number
	return math.clamp(math.noise(x / size, seed + 0.5, z / size) * 2, -1, 1)
end

local gapTo = Rules.loopGap

-- How much of the woods-and-canyon loop is canyon here, 0 to 1. Its edges wander.
local function canyon(x: number, z: number): number
	local most, wander = 0, noise(x, z, 95, 40) * 34
	for _, spot in Config.Canyons do
		local far = math.sqrt((x - spot.x) ^ 2 + (z - spot.z) ^ 2) + wander
		most = math.max(most, 1 - smooth(spot.r - 18, spot.r + 18, far))
	end
	return most
end

-- The land a spot belongs to: an index into Config.Lands.
function Land.which(x: number, z: number): number
	if gapTo(WALLS[1], x, z) > 0 then
		return 1
	elseif gapTo(WALLS[2], x, z) > 0 then
		return if canyon(x, z) > 0.5 then 3 else 2
	end
	return if gapTo(WALLS[3], x, z) > 0 then 4 else 5
end

type Road = { ax: number, az: number, bx: number, bz: number }
type Pad = { x: number, z: number, y: number, r: number }
local roads: { Road } = {}
local pads: { Pad } = {}

-- The middle of a pass, halfway between the lands on its two sides.
function Land.pass(wall: number, pass: number): Vector3
	local loop = WALLS[wall]
	local at = Rules.onLoop(loop, loop.passes[pass])
	local out = Rules.onLoop(loop, loop.passes[pass], 20)
	local inside = Rules.onLoop(loop, loop.passes[pass], -20)
	local lands = Config.Lands
	local y = (lands[Land.which(out.X, out.Z)].y + lands[Land.which(inside.X, inside.Z)].y) / 2
	return Vector3.new(at.X, y, at.Z)
end

-- Where a home, a camp or one side of a pass is, by its name in Config.Roads.
function Land.point(name: any): Vector3
	if type(name) == "number" then
		return Rules.placeAt(Config.Places[name])
	end
	local index = tonumber(string.match(name, "^H(%d+)$"))
	if index then
		local home = Config.Homes[index]
		return Vector3.new(home.x, Config.Lands[1].y, home.z)
	end
	local wall, pass, side = string.match(name, "^P(%d)%-(%d)([oi])$")
	local loop = WALLS[tonumber(wall) :: number]
	return Rules.onLoop(
		loop,
		loop.passes[tonumber(pass) :: number],
		if side == "o" then 62 else -62
	)
end

for _, road in Config.Roads do
	local a, b = Land.point(road[1]), Land.point(road[2])
	table.insert(roads, { ax = a.X, az = a.Z, bx = b.X, bz = b.Z })
end
-- Buildings stand on a slab a little above their flattened ground.
for index in Config.Homes do
	local at = Land.point("H" .. index)
	table.insert(pads, { x = at.X, z = at.Z, y = at.Y - 0.7, r = 54 })
end
for index, place in Config.Places do
	local at = Land.point(index)
	table.insert(
		pads,
		{ x = at.X, z = at.Z, y = at.Y - 0.5, r = Rules.campRadius(place.level) + 11 }
	)
end

-- The roads and pads that can matter in each square of the map, so a spot asks only about those.
local SQUARE, BANK = 64, 46
type Near = { roads: { Road }, pads: { Pad } }
local squares: { [number]: Near } = {}
local function squareAt(x: number, z: number): number
	return (math.floor(x / SQUARE) + 512) * 1024 + math.floor(z / SQUARE) + 512
end
local function cover(
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	add: (Near, number, number) -> ()
)
	for i = math.floor(x0 / SQUARE), math.floor(x1 / SQUARE) do
		for j = math.floor(z0 / SQUARE), math.floor(z1 / SQUARE) do
			local key = squareAt((i + 0.5) * SQUARE, (j + 0.5) * SQUARE)
			squares[key] = squares[key] or { roads = {}, pads = {} }
			add(squares[key], (i + 0.5) * SQUARE, (j + 0.5) * SQUARE)
		end
	end
end
local function toRoad(road: Road, x: number, z: number): number
	local dx, dz = road.bx - road.ax, road.bz - road.az
	local t = math.clamp(((x - road.ax) * dx + (z - road.az) * dz) / (dx * dx + dz * dz), 0, 1)
	return math.sqrt((x - road.ax - dx * t) ^ 2 + (z - road.az - dz * t) ^ 2)
end
for _, road in roads do
	local w = BANK + 14
	local x0, x1 = math.min(road.ax, road.bx) - w, math.max(road.ax, road.bx) + w
	local z0, z1 = math.min(road.az, road.bz) - w, math.max(road.az, road.bz) + w
	cover(x0, z0, x1, z1, function(near, x, z)
		if toRoad(road, x, z) < w + SQUARE * 0.71 then
			table.insert(near.roads, road)
		end
	end)
end
for _, pad in pads do
	local w = pad.r + 30
	cover(pad.x - w, pad.z - w, pad.x + w, pad.z + w, function(near)
		table.insert(near.pads, pad)
	end)
end

-- Height, and how much of the spot is road, home or camp (0 to 1).
function Land.at(x: number, z: number): (number, number)
	local lands = Config.Lands
	local shore = gapTo(Config.Coast, x, z)
	if shore > 60 then
		return -16, 0
	end
	-- `level` is the land without hills and mountains: what roads lie on, so that they climb gently
	local level = lands[1].y
	local h = level
		+ smooth(0.05, 0.9, noise(x, z, 260, 6)) * 20
		+ noise(x, z, 150, 1) * 5
		+ noise(x, z, 48, 2) * 1.5
	local off1 = gapTo(WALLS[1], x, z)
	if off1 < 70 then
		local dry = canyon(x, z)
		local off2, off3 = gapTo(WALLS[2], x, z), gapTo(WALLS[3], x, z)
		local in1 = 1 - smooth(-32, 32, off1)
		local in2 = 1 - smooth(-42, 42, off2)
		local in3 = 1 - smooth(-34, 34, off3)
		level += (lands[2].y + (lands[3].y - lands[2].y) * dry - level) * in1
		level += (lands[4].y - level) * in2
		level += (lands[5].y - level) * in3

		local woods = lands[2].y + (1 - math.abs(noise(x, z, 90, 3))) * 12 - 6
		-- flat-topped, with sides that can be walked up: players cross this land in every direction
		local mesa = lands[3].y + smooth(-0.1, 0.75, noise(x, z, 100, 5)) * 16
		h += (woods + (mesa - woods) * dry - h) * in1
		local ridge = 1 - math.abs(noise(x, z, 80, 10))
		h += (lands[4].y + ridge * ridge * 13 - 4 - h) * in2
		h += (lands[5].y + noise(x, z, 26, 9) * 2 - h) * in3
		for index, off in { off1, off2, off3 } do
			if math.abs(off) < 70 then
				local wall = WALLS[index]
				local open = 1
				for _, pass in wall.passes do
					open *= smooth(18, 52, Rules.besidePass(wall, pass, x, z))
				end
				local peak = wall.tall + noise(x, z, 46, 11 + index) * 26
				h += math.exp(-(off / 20) ^ 2) * peak * open
			end
		end
	end
	h += (-16 - h) * smooth(-60, 10, shore + noise(x, z, 170, 20) * 34)

	local used = 0
	local near = squares[squareAt(x, z)]
	if not near then
		return h, 0
	end
	-- the query point wobbles, which makes straight roads wind a little
	local wx, wz = x + noise(x, z, 60, 21) * 9, z + noise(x, z, 60, 22) * 9
	for _, road in near.roads do
		local off = toRoad(road, wx, wz)
		if off < BANK then
			local w = 1 - smooth(9, BANK, off)
			h += (level - h) * w
			used = math.max(used, w)
		end
	end
	for _, pad in near.pads do
		local off = math.sqrt((x - pad.x) ^ 2 + (z - pad.z) ^ 2)
		if off < pad.r + 30 then
			local w = 1 - smooth(pad.r, pad.r + 30, off)
			h += (pad.y - h) * w
			used = math.max(used, w)
		end
	end
	return h, used
end

local M = Enum.Material
local TOP = { M.Grass, M.LeafyGrass, M.Sand, M.Snow, M.Basalt }
local STEEP = { M.Rock, M.Rock, M.Sandstone, M.Glacier, M.Basalt }
local COLORS: { [Enum.Material]: Color3 } = {
	[M.Grass] = Color3.fromRGB(92, 176, 72),
	[M.LeafyGrass] = Color3.fromRGB(206, 108, 48),
	[M.Sand] = Color3.fromRGB(242, 208, 142),
	[M.Sandstone] = Color3.fromRGB(218, 120, 68),
	[M.Basalt] = Color3.fromRGB(62, 56, 68),
	[M.CrackedLava] = Color3.fromRGB(255, 104, 30),
	[M.Snow] = Color3.fromRGB(240, 246, 255),
	[M.Glacier] = Color3.fromRGB(124, 184, 236),
	[M.Ground] = Color3.fromRGB(228, 192, 132), -- roads
	[M.Rock] = Color3.fromRGB(150, 152, 160),
}

-- The colours of the land; the shape stays.
function Land.paint()
	local terrain = workspace.Terrain
	for material, color in COLORS do
		terrain:SetMaterialColor(material, color)
	end
	terrain.WaterColor = Color3.fromRGB(30, 140, 205)
end

function Land.build()
	local terrain = workspace.Terrain
	terrain:Clear()
	Land.paint()
	terrain.WaterTransparency = 0.4
	terrain.WaterWaveSize = 0.12

	local CELL, CHUNK, BOTTOM = 4, 32, -20
	local reach = math.ceil((Config.Reach + 60) / (CELL * CHUNK)) * CHUNK -- cells from the middle
	local heights, uses = {}, {}
	for i = -reach - 1, reach do
		heights[i], uses[i] = {}, {}
		for j = -reach - 1, reach do
			heights[i][j], uses[i][j] = Land.at((i + 0.5) * CELL, (j + 0.5) * CELL)
		end
		if i % 24 == 0 then
			task.wait()
		end
	end
	for ci = -reach, reach - 1, CHUNK do
		for cj = -reach, reach - 1, CHUNK do
			local highest = 0
			for i = ci, ci + CHUNK - 1 do
				for j = cj, cj + CHUNK - 1 do
					highest = math.max(highest, heights[i][j])
				end
			end
			local layers = math.ceil((highest - BOTTOM) / CELL) + 1
			local materials, amounts = {}, {}
			for a = 1, CHUNK do
				materials[a], amounts[a] = table.create(layers), table.create(layers)
				for k = 1, layers do
					materials[a][k], amounts[a][k] = table.create(CHUNK), table.create(CHUNK)
				end
				local i = ci + a - 1
				for b = 1, CHUNK do
					local j = cj + b - 1
					local h, used = heights[i][j], uses[i][j]
					local x, z = (i + 0.5) * CELL, (j + 0.5) * CELL
					local steep = math.max(
						math.abs(h - heights[i - 1][j]),
						math.abs(h - heights[i][j - 1])
					) / CELL
					local land =
						Land.which(x + noise(x, z, 30, 30) * 8, z + noise(x, z, 30, 31) * 8)
					local top = if steep > 0.9 then STEEP[land] else TOP[land]
					if used > 0.93 and steep < 0.9 then
						top = M.Ground
					elseif land == 5 and noise(x, z, 24, 32) > 0.5 and steep < 0.7 then
						top = M.CrackedLava
					elseif h < WATER + 4 then
						top = M.Sand
					end
					for k = 1, layers do
						local low = BOTTOM + (k - 1) * CELL
						-- Roblox draws the surface half a cell above what a voxel holds (measured)
						local solid = math.clamp((h - CELL / 2 - low) / CELL, 0, 1)
						if solid > 0 then
							materials[a][k][b], amounts[a][k][b] = top, solid
						elseif low < WATER then
							materials[a][k][b] = M.Water
							amounts[a][k][b] = math.clamp((WATER - low) / CELL, 0, 1)
						else
							materials[a][k][b], amounts[a][k][b] = M.Air, 0
						end
					end
				end
			end
			local from = Vector3.new(ci * CELL, BOTTOM, cj * CELL)
			local size = Vector3.new(CHUNK, layers, CHUNK) * CELL
			terrain:WriteVoxels(Region3.new(from, from + size), CELL, materials, amounts)
		end
		task.wait()
	end
end

return Land
