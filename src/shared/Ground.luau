--!strict
-- How high the ground is at a spot. Units are moved flat, in x and z; this is what puts them on
-- hills, bridges and floors. It looks straight down at Terrain and at parts tagged "Floor", on a
-- grid that is remembered, so a crowd costs almost nothing.
local CollectionService = game:GetService("CollectionService")

local Ground = {}

local STEP = 3
local known: { [number]: number } = {}
local look = RaycastParams.new()
look.FilterType = Enum.RaycastFilterType.Include
look.IgnoreWater = false

local function renew()
	local list: { Instance } = CollectionService:GetTagged("Floor")
	table.insert(list, workspace.Terrain)
	look.FilterDescendantsInstances = list
	table.clear(known)
end
CollectionService:GetInstanceAddedSignal("Floor"):Connect(renew)
renew()

local function node(i: number, j: number): number
	local key = (i + 2048) * 4096 + j + 2048
	local y = known[key]
	if y then
		return y
	end
	local hit = workspace:Raycast(Vector3.new(i * STEP, 300, j * STEP), Vector3.yAxis * -400, look)
	if hit then
		-- in water a unit swims: half of it is under the surface
		local height = hit.Position.Y - (if hit.Material == Enum.Material.Water then 2.4 else 0)
		known[key] = height
		return height
	end
	return 0 -- not streamed in yet: ask again next time
end

function Ground.at(x: number, z: number): number
	local i, j = math.floor(x / STEP), math.floor(z / STEP)
	local a, b = x / STEP - i, z / STEP - j
	local near = node(i, j) * (1 - a) + node(i + 1, j) * a
	local next = node(i, j + 1) * (1 - a) + node(i + 1, j + 1) * a
	return near * (1 - b) + next * b
end

function Ground.point(x: number, z: number, up: number?): Vector3
	return Vector3.new(x, Ground.at(x, z) + (up or 0), z)
end

return Ground
