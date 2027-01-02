--!strict
--!native
--!optimize 2
-- The way for the floor arrow. A coarse grid of the world holds, for each spot people walk to, the
-- distance still to go from everywhere; walking down those distances always arrives, so the arrow
-- can never send someone back and forth. Pure: no instances, no services.
local Config = require(script.Parent.Config)
local Rules = require(script.Parent.Rules)

-- A home or camp: walls round a square, open at the front (+Z of the frame).
export type Walled = { frame: CFrame, radius: number }
type Field = { cost: { number }, next: { number } }
type Grid = { count: number, room: { number }, fields: { [number]: Field }, held: number }

local CELL = 16
local WIDE, DEEP = Config.Wide, Config.Deep
local COLS, ROWS = math.ceil(WIDE * 2 / CELL), math.ceil(DEEP * 2 / CELL)
local REACH = 130 -- how far ahead the arrow looks
local STEPS = { { 1, 0, 5 }, { -1, 0, 5 }, { 0, 1, 5 }, { 0, -1, 5 } }
for _, x in { -1, 1 } do
	for _, z in { -1, 1 } do
		table.insert(STEPS, { x, z, 7 })
	end
end

local Paths = {}
-- The ring of the arena beside the road, open towards the road (-Z of the world).
Paths.Arena = {
	frame = CFrame.new(Config.Arena.x, 0, Config.Arena.z) * CFrame.Angles(0, math.pi, 0),
	radius = Config.Arena.r + Config.Arena.wall + 2,
} :: Walled
-- Called now and then while a map is worked out; the client waits a frame here so the game never stops.
Paths.breathe = function() end

local function flat(way: Vector3): number
	return math.sqrt(way.X * way.X + way.Z * way.Z)
end

-- How far it is, at least, to the nearest mountain, water, wall of a place or the border. A trail
-- or bridge counts as open ground.
local function gap(at: Vector3, places: { Walled }): number
	local least = math.min(WIDE - math.abs(at.X), DEEP - math.abs(at.Z)) - 8
	for _, barrier in Config.Barriers do
		local room = Rules.gapTo(barrier, at.X, at.Z) - 3
		if room < least then
			local half = if barrier.kind == "water" then Config.Bridge.half - 1 else 22
			least = math.min(least, math.max(room, half - Rules.trailGap(barrier, at.X, at.Z)))
		end
	end
	for _, place in places do
		if flat(place.frame.Position - at) - place.radius * 1.5 < least then
			local spot = place.frame:PointToObjectSpace(at)
			least = math.min(least, math.max(math.abs(spot.X), math.abs(spot.Z)) - place.radius)
		end
	end
	return least
end

local function middle(cell: number): Vector3
	local x, z = (cell - 1) % COLS, (cell - 1) // COLS
	return Vector3.new((x + 0.5) * CELL - WIDE, 0, (z + 0.5) * CELL - DEEP)
end

-- Whether a straight walk is free: hops as far as the nearest wall allows, so none is missed.
-- Someone pressed against a wall may step away from it.
-- With a grid, open country is read from it, and only spots near a wall are measured.
local function clear(from: Vector3, to: Vector3, places: { Walled }, grid: Grid?): boolean
	local way = to - from
	local long = flat(way)
	local done, free = 0, false
	while done < long do
		local at = from + way * (done / long)
		local room = -1
		if grid then
			local x, z = math.floor((at.X + WIDE) / CELL), math.floor((at.Z + DEEP) / CELL)
			local cell = z * COLS + x + 1
			local known = x >= 0 and x < COLS and grid.room[cell]
			if known then
				room = known - flat(middle(cell) - at) * 1.2 - 3
			end
		end
		if room < 4 then
			room = gap(at, places) - 2
		end
		if room > 0 then
			free = true
		elseif free or done > 8 then
			return false
		end
		done += math.max(room, 0.5)
	end
	return true
end

-- The open cell around a spot with the least still to go (or the nearest one, without a field).
-- One that can be walked to in a straight line comes before any that cannot.
local function nearest(grid: Grid, at: Vector3, near: { Walled }, field: Field?): number?
	local cx = math.floor((at.X + WIDE) / CELL)
	local cz = math.floor((at.Z + DEEP) / CELL)
	for _, reach in { 1, 3, 8 } do
		local best, least = nil, math.huge
		for z = math.max(cz - reach, 0), math.min(cz + reach, ROWS - 1) do
			for x = math.max(cx - reach, 0), math.min(cx + reach, COLS - 1) do
				local cell = z * COLS + x + 1
				if grid.room[cell] > 5 then
					local cost = flat(middle(cell) - at)
					if field then
						cost += (field.cost[cell] or math.huge) * CELL / 5
					end
					if cost < least and not clear(at, middle(cell), near, grid) then
						cost += 1e5
					end
					if cost < least then
						best, least = cell, cost
					end
				end
			end
		end
		if best then
			return best
		end
	end
	return nil
end

local grids: { [any]: Grid } = setmetatable({}, { __mode = "k" }) :: any

local function gridOf(places: { Walled }): Grid
	local grid = grids[places]
	if not grid or grid.count ~= #places then
		local room = table.create(COLS * ROWS, 0)
		for cell = 1, COLS * ROWS do
			room[cell] = gap(middle(cell), places)
			if cell % 200 == 0 then
				Paths.breathe()
			end
		end
		grid = { count = #places, room = room, fields = {}, held = 0 }
		grids[places] = grid
	end
	return grid
end

-- Spreads out from the goal, nearest cells first: one list of cells for each whole distance.
local function fieldOf(grid: Grid, goal: number, places: { Walled }): Field
	local known = grid.fields[goal]
	if known then
		return known
	end
	local field: Field = { cost = table.create(COLS * ROWS, math.huge), next = {} }
	local lists: { [number]: { number } } = { [0] = { goal } }
	field.cost[goal] = 0
	local far, last = 0, 0
	while far <= last do
		for _, cell in lists[far] or {} do
			if field.cost[cell] == far then
				local x, z = (cell - 1) % COLS, (cell - 1) // COLS
				for _, step in STEPS do
					local nx, nz = x + step[1], z + step[2]
					local other = nz * COLS + nx + 1
					local cost = far + step[3]
					if
						nx >= 0
						and nz >= 0
						and nx < COLS
						and nz < ROWS
						and grid.room[other] > 5
						and cost < field.cost[other]
						-- both ends open, but a corner may still poke in between them
						and (
							grid.room[cell] + grid.room[other] > step[3] * CELL / 5 + 5
							or clear(middle(other), middle(cell), places, grid)
						)
					then
						field.cost[other], field.next[other] = cost, cell
						last = math.max(last, cost)
						local list = lists[cost] or {}
						lists[cost] = list
						table.insert(list, other)
					end
				end
			end
		end
		lists[far] = nil :: any
		far += 1
		if far % 8 == 0 then
			Paths.breathe()
		end
	end
	if grid.held >= 12 then
		grid.fields, grid.held = {}, 0
	end
	grid.fields[goal] = field
	grid.held += 1
	return field
end

-- The next spot to walk to: out of and into places by their open front, round every wall and
-- over mountains and water by their trails and bridges.
function Paths.guide(from: Vector3, to: Vector3, places: { Walled }): Vector3
	local start, goal = Vector3.new(from.X, 0, from.Z), Vector3.new(to.X, 0, to.Z)
	for _, place in places do
		local spot_, wide = place.frame.Position, place.radius * 1.5
		if flat(spot_ - start) > wide and flat(spot_ - goal) > wide then
			continue
		end
		local a, b = place.frame:PointToObjectSpace(start), place.frame:PointToObjectSpace(goal)
		local inside = math.max(math.abs(a.X), math.abs(a.Z)) < place.radius
		if math.max(math.abs(b.X), math.abs(b.Z)) < place.radius then
			local gate = Vector3.new(0, b.Y, place.radius + 8)
			local lined = Rules.throughGate(a, b, place.radius) == b
			if inside or (lined and a.Z < place.radius + 30) then
				return to
			end
			goal = place.frame:PointToWorldSpace(gate)
		elseif inside then
			local out = place.frame:PointToWorldSpace(Rules.throughGate(a, b, place.radius))
			return Vector3.new(out.X, to.Y, out.Z)
		end
	end
	local near: { Walled } = {}
	for _, place in places do
		if flat(place.frame.Position - start) < REACH + place.radius * 2 then
			table.insert(near, place)
		end
	end
	local spot = goal
	if flat(goal - start) > REACH or not clear(start, goal, near, grids[places]) then
		local grid = gridOf(places)
		local last = nearest(grid, goal, {})
		local field = last and fieldOf(grid, last, places)
		local cell = field and nearest(grid, start, near, field)
		if field and cell then
			spot = middle(cell)
			local ahead = field.next[cell]
			while ahead do -- cut the corners of the grid: aim for the furthest cell in plain sight
				local seen = middle(ahead)
				if flat(seen - start) > REACH or not clear(start, seen, near, grid) then
					break
				end
				spot, ahead = seen, field.next[ahead]
			end
		end
	end
	return Vector3.new(spot.X, to.Y, spot.Z)
end

return Paths
