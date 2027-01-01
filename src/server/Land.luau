--!strict
-- The shape of the world (its numbers are in Config): green home land in the west, then one land
-- after the other to the crater in the far east, with mountains, water and a great sea between them. `Land.at` is a
-- pure function of x and z; `Land.build` writes it into Terrain. Roads, homes and camps flatten the
-- ground under them, so everything can be walked to.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)

local Land = {}

local RIDGE, LAKE, RIVER, SEA, WALL, ICE, RIM = table.unpack(Config.Barriers)
local WATERS = { LAKE, RIVER, SEA, ICE }
local MOUNTAINS = { RIDGE, WALL, RIM }
local JUNGLE = Config.Jungle
local BANK_UP = 4 -- how far a shore lies above its water
local SKIRT = 200 -- sea beyond the border, to look at

local function smooth(from: number, to: number, value: number): number
	local t = math.clamp((value - from) / (to - from), 0, 1)
	return t * t * (3 - 2 * t)
end

local function noise(x: number, z: number, size: number, seed: number): number
	return math.clamp(math.noise(x / size, seed + 0.5, z / size) * 2, -1, 1)
end

-- The land a spot belongs to: an index into Config.Lands.
function Land.which(x: number, z: number): number
	if Rules.loopGap(JUNGLE, x, z) < 0 then
		return 6
	elseif Rules.sideOf(RIDGE, x, z) < 0 then
		return 1
	elseif Rules.sideOf(RIVER, x, z) < 0 then
		return 2
	end
	local sea = Rules.sideOf(SEA, x, z)
	if math.abs(sea) < SEA.half - 20 and Rules.gapTo(SEA, x, z) > -4 then
		return 1 -- the isles of the great sea are green
	elseif sea < 0 then
		return 3
	elseif Rules.sideOf(WALL, x, z) < 0 then
		return 7
	end
	return if Rules.loopGap(RIM.loop, x, z) < 0 then 5 else 4
end

type Road = { ax: number, az: number, bx: number, bz: number }
type Pad = { x: number, z: number, y: number, r: number }
local roads: { Road } = {}
local pads: { Pad } = {}

for _, road in Config.Roads do
	for at = 3, #road, 2 do
		table.insert(
			roads,
			{ ax = road[at - 2], az = road[at - 1], bx = road[at], bz = road[at + 1] }
		)
	end
end
Land.docks = Rules.docks()
for _, barrier in Config.Barriers do
	for _, trail in if barrier == SEA then {} else barrier.trails do
		for index = 2, #trail do
			local a, b = trail[index - 1], trail[index]
			table.insert(roads, { ax = a[1], az = a[2], bx = b[1], bz = b[2] })
		end
	end
end

local function meadow(x: number, z: number): Vector3
	return Vector3.new(x, Config.Lands[1].y, z)
end
-- A home looks east; its frame looks along -Z.
function Land.homeFrame(index: number): CFrame
	local home = Config.Homes[index]
	return CFrame.lookAlong(meadow(home.x, home.z), Vector3.xAxis)
end
function Land.townFrame(): CFrame
	return CFrame.lookAlong(meadow(Config.Town.x, Config.Town.z), Vector3.xAxis)
end

-- Buildings stand on a slab a little above their flattened ground.
for _, home in Config.Homes do
	table.insert(pads, { x = home.x, z = home.z, y = Config.Lands[1].y - 0.7, r = 54 })
end
table.insert(pads, {
	x = Config.Town.x,
	z = Config.Town.z,
	y = Config.Lands[1].y - 0.7,
	r = Config.TownSize + 10,
})
table.insert(pads, {
	x = Config.Arena.x,
	z = Config.Arena.z,
	y = Config.Lands[1].y - 0.7,
	r = Config.Arena.r + Config.Arena.wall + 6,
})
for _, place in Config.Places do
	local at = Rules.placeAt(place)
	table.insert(
		pads,
		{ x = at.X, z = at.Z, y = at.Y - 0.5, r = Rules.campRadius(place.level) + 11 }
	)
end

-- The roads and pads that can matter in each square of the map, so a spot asks only about those.
local SQUARE, BANK = 64, 46
local EDGE = 46 -- the slope round a home or camp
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
	return Rules.lineGap(road.ax, road.az, road.bx, road.bz, x, z)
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
	local w = pad.r + EDGE
	cover(pad.x - w, pad.z - w, pad.x + w, pad.z + w, function(near)
		table.insert(near.pads, pad)
	end)
end

-- The water of a spot, if it is in any: how high it stands.
function Land.water(x: number, z: number): number?
	for _, water in WATERS do
		if Rules.gapTo(water, x, z) < 4 then
			return water.water
		end
	end
	return nil
end

-- Whether a spot lies on a mountain, where nothing grows.
function Land.mountain(x: number, z: number): boolean
	for _, wall in MOUNTAINS do
		if Rules.gapTo(wall, x, z) < -6 then
			return true
		end
	end
	return false
end

-- A strip of sand along every water.
function Land.shore(x: number, z: number): boolean
	for _, water in WATERS do
		if Rules.gapTo(water, x, z) < 13 + noise(x, z, 30, 33) * 5 then
			return true
		end
	end
	return false
end

-- The top of a bridge above or below a spot.
function Land.bridge(x: number, z: number): number?
	for _, dock in Land.docks do
		local tip = dock.at + dock.way * Config.Dock
		if Rules.lineGap(dock.at.X, dock.at.Z, tip.X, tip.Z, x, z) < Config.Bridge.half then
			return SEA.water + Config.Bridge.over
		end
	end
	for _, water in WATERS do
		if
			water ~= SEA
			and Rules.gapTo(water, x, z) < 12
			and Rules.trailGap(water, x, z) < Config.Bridge.half
		then
			return water.water + Config.Bridge.over
		end
	end
	return nil
end

-- Height, and how much of the spot is road, home or camp (0 to 1).
function Land.at(x: number, z: number): (number, number)
	local lands = Config.Lands
	local offshore = Rules.gapTo(SEA, x, z)
	if offshore < -30 then
		return SEA.water - 16, 0 -- the bed of the open sea
	end
	-- how far the journey has come: 0 to 1 for each land after the first
	local woods = smooth(-RIDGE.half, RIDGE.half, Rules.sideOf(RIDGE, x, z))
	local canyon = smooth(-60, 50, Rules.sideOf(RIVER, x, z))
	local seaSide = Rules.sideOf(SEA, x, z)
	local coast = smooth(-100, 100, seaSide)
	local snow = smooth(-WALL.half, WALL.half, Rules.sideOf(WALL, x, z))
	local crater = 1 - smooth(-RIM.half, RIM.half, Rules.loopGap(RIM.loop, x, z))
	local jungle = 1 - smooth(-40, 10, Rules.loopGap(JUNGLE, x, z))

	-- `level` is the land without hills and mountains: what roads lie on, so that they climb gently
	local level = lands[1].y
	level += (lands[2].y - level) * woods
	level += (lands[3].y - level) * canyon
	level += (lands[7].y - level) * coast
	level += (lands[4].y - level) * snow
	level += (lands[5].y - level) * crater
	level += (lands[6].y - level) * jungle

	local h = lands[1].y
		+ smooth(0.05, 0.9, noise(x, z, 260, 6)) * 20
		+ noise(x, z, 150, 1) * 5
		+ noise(x, z, 48, 2) * 1.5
	h += (lands[2].y + (1 - math.abs(noise(x, z, 90, 3))) * 12 - 6 - h) * woods
	-- flat-topped, with sides that can be walked up: players cross this land in every direction
	h += (lands[3].y + smooth(-0.1, 0.75, noise(x, z, 100, 5)) * 16 - h) * canyon
	h += (lands[7].y + noise(x, z, 60, 8) * 2 - h) * coast
	local drift = 1 - math.abs(noise(x, z, 80, 10))
	h += (lands[4].y + drift * drift * 13 - 4 - h) * snow
	h += (lands[5].y + noise(x, z, 26, 9) * 2 - h) * crater
	h += (lands[6].y + noise(x, z, 70, 12) * 6 + noise(x, z, 26, 13) * 1.5 - h) * jungle

	local lift = 0
	for index, wall in MOUNTAINS do
		local off = Rules.gapTo(wall, x, z)
		if off < 4 then
			local open = smooth(18, 50, Rules.trailGap(wall, x, z))
			local peak = wall.tall
				+ noise(x, z, 46, 11 + index) * 22
				+ noise(x, z, 130, 15 + index) * 16
			if wall.half > 50 then -- a wide range has real peaks and saddles, not a flat top
				local tooth = 1 - math.abs(noise(x, z, 72, 25 + index))
				peak = peak * 0.72 + tooth * tooth * 74 * smooth(-10, -80, off)
			end
			lift = math.max(lift, (1 - smooth(-36, 4, off)) * peak * open)
		end
	end

	local dry = 1 -- less than one in water, where no road is heaped up
	for _, water in WATERS do
		local off = if water == SEA then offshore else Rules.gapTo(water, x, z)
		-- high land goes down to its shore over a longer way
		local bank = water.water + BANK_UP
		local far = 60 + math.max(0, level - bank) * 2.4
		if off < far then
			local near = 1 - smooth(10, far, off)
			level += (bank - level) * near
			h += (bank - h) * near
			lift *= smooth(2, 18, off) -- mountains end in cliffs over the water
			local deep = if water == SEA then 16 else 11
			h -= (1 - smooth(-26, 4, off)) * (BANK_UP + deep)
			dry = math.min(dry, smooth(-2, 6, off))
		end
	end
	h += lift

	local used = 0
	local near = squares[squareAt(x, z)]
	if not near then
		return h, 0
	end
	-- the query point wobbles, which makes straight roads wind a little
	local wx, wz = x + noise(x, z, 60, 21) * 7, z + noise(x, z, 60, 22) * 7
	for _, road in near.roads do
		local off = toRoad(road, wx, wz)
		if off < BANK then
			local w = (1 - smooth(9, BANK, off)) * dry
			h += (level - h) * w
			used = math.max(used, w)
		end
	end
	for _, pad in near.pads do
		local off = math.sqrt((x - pad.x) ^ 2 + (z - pad.z) ^ 2)
		if off < pad.r + EDGE then
			local w = 1 - smooth(pad.r, pad.r + EDGE, off)
			h += (pad.y - h) * w
			used = math.max(used, w)
		end
	end
	return h, used
end

-- What someone moves on: the ground, a bridge above it, or the water they swim in.
function Land.walk(x: number, z: number): number
	local h = Land.at(x, z)
	local water = Land.water(x, z)
	return math.max(h, Land.bridge(x, z) or h, if water then water - 2.4 else h)
end

local M = Enum.Material
local TOP = { M.Grass, M.LeafyGrass, M.Sand, M.Snow, M.Basalt, M.Grass, M.Snow }
local STEEP = { M.Rock, M.Rock, M.Sandstone, M.Glacier, M.Basalt, M.Rock, M.Glacier }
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

-- The colours of the land; the shape stays. `other`: colours that replace the ones above (see Look.luau).
function Land.paint(other: { [Enum.Material]: Color3 }?, water: Color3?)
	local terrain = workspace.Terrain
	for material, color in COLORS do
		terrain:SetMaterialColor(material, other and other[material] or color)
	end
	terrain.WaterColor = water or Color3.fromRGB(30, 140, 205)
end

-- `only`: shapes just the ground round this spot again, { x, z, r }, and leaves all the rest as it is.
function Land.build(only: { x: number, z: number, r: number }?)
	local terrain = workspace.Terrain
	if not only then
		terrain:Clear()
		Land.paint()
	end
	terrain.WaterTransparency = 0.4
	terrain.WaterWaveSize = 0.12

	local CELL, CHUNK, BOTTOM = 4, 32, -20
	-- cells from the middle to the edges
	local wide = math.ceil((Config.Wide + SKIRT) / (CELL * CHUNK)) * CHUNK
	local deep = math.ceil((Config.Deep + SKIRT) / (CELL * CHUNK)) * CHUNK
	local west, east, north, south = -wide, wide - 1, -deep, deep - 1
	if only then -- whole chunks
		local size = CELL * CHUNK
		west = math.floor((only.x - only.r) / size) * CHUNK
		east = math.ceil((only.x + only.r) / size) * CHUNK - 1
		north = math.floor((only.z - only.r) / size) * CHUNK
		south = math.ceil((only.z + only.r) / size) * CHUNK - 1
	end
	local heights, uses = {}, {}
	for i = west - 1, east do
		heights[i], uses[i] = {}, {}
		for j = north - 1, south do
			heights[i][j], uses[i][j] = Land.at((i + 0.5) * CELL, (j + 0.5) * CELL)
		end
		if i % 24 == 0 then
			task.wait()
		end
	end
	for ci = west, east, CHUNK do
		for cj = north, south, CHUNK do
			local highest = 0
			for i = ci, ci + CHUNK - 1 do
				for j = cj, cj + CHUNK - 1 do
					highest = math.max(highest, heights[i][j], 60) -- the ice lake stands at 56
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
					local water = Land.water(x, z)
					local top = if steep > 0.9 then STEEP[land] else TOP[land]
					if used > 0.93 and steep < 0.9 then
						top = M.Ground
					elseif land == 5 and noise(x, z, 24, 32) > 0.5 and steep < 0.7 then
						top = M.CrackedLava
					elseif water or (steep < 0.9 and Land.shore(x, z)) then
						top = M.Sand
					elseif land < 3 and h > 128 then
						top = M.Snow -- white tops on the green mountains
					end
					for k = 1, layers do
						local low = BOTTOM + (k - 1) * CELL
						-- Roblox draws the surface half a cell above what a voxel holds (measured)
						local solid = math.clamp((h - CELL / 2 - low) / CELL, 0, 1)
						if solid > 0 then
							materials[a][k][b], amounts[a][k][b] = top, solid
						elseif water and low < water then
							materials[a][k][b] = M.Water
							amounts[a][k][b] = math.clamp((water - low) / CELL, 0, 1)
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
