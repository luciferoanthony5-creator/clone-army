--!strict
-- The way to the goal: flat arrowheads on the ground that glide toward it, as if they lay on a
-- conveyor belt. They keep to hills, bridges and floors, and stay where they are in the world while
-- the player walks beside them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ground = require(ReplicatedStorage.Shared.Ground)

local Guide = {}

local GAP = 7.5 -- studs from one arrowhead to the next
local SPEED = 11 -- studs each second
local FIRST, FAR = 4, 88 -- studs ahead of the player in which they are shown
local FADE = 9 -- studs in which they come and go at both ends, less on a short way
local AWAY = CFrame.new(0, -2000, 0)
local YELLOW, EDGE = Color3.fromRGB(255, 215, 70), Color3.fromRGB(120, 66, 14)

-- Each is two bars that meet in front, over two darker and wider ones, so it shows on sand and snow too.
local heads: { { BasePart } } = {}
local parts: { BasePart } = {}
local frames: { CFrame } = {}
local offsets: { CFrame } = {}
local shownAt: { number } = {}
local folder = Instance.new("Folder")
folder.Name = "GuidePath"
folder.Parent = workspace
for index = 1, math.ceil((FAR - FIRST) / GAP) + 1 do
	heads[index] = {}
	shownAt[index] = 1
	for layer = 0, 1 do
		for _, side in { -1, 1 } do
			local part = Instance.new("Part")
			part.Name = "Arrowhead"
			part.Size = if layer == 0
				then Vector3.new(1.5, 0.12, 3.5)
				else Vector3.new(0.9, 0.16, 2.9)
			part.Color = if layer == 0 then EDGE else YELLOW
			part.Material = if layer == 0 then Enum.Material.SmoothPlastic else Enum.Material.Neon
			part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow =
				true, false, false, false, false
			part.Transparency, part.CFrame = 1, AWAY
			part.Parent = folder
			table.insert(heads[index], part)
			table.insert(parts, part)
			table.insert(frames, AWAY)
			table.insert(
				offsets,
				CFrame.new(side * 0.95, layer * 0.08, 0) * CFrame.Angles(0, side * math.rad(42), 0)
			)
		end
	end
end

local phase = 0
local before: Vector3? = nil
local hidden = true

function Guide.hide()
	before = nil
	if hidden then
		return
	end
	hidden = true
	for index, part in parts do
		frames[index] = AWAY
		part.Transparency = 1
	end
	for index in shownAt do
		shownAt[index] = 1
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- way: the corners still to come, the goal last. `dt`: seconds since the last frame.
function Guide.draw(from: Vector3, way: { Vector3 }, dt: number)
	local corners, long = { from * Vector3.new(1, 0, 1) }, 0
	for _, corner in way do
		local flat = corner * Vector3.new(1, 0, 1)
		local step = (flat - corners[#corners]).Magnitude
		if step > 0.5 then
			table.insert(corners, flat)
			long += step
		end
	end
	if #corners < 2 then
		Guide.hide()
		return
	end
	hidden = false
	-- the belt moves on by itself, and back by as much as the player walked along it
	local walked = if before then (corners[1] - before):Dot((corners[2] - corners[1]).Unit) else 0
	before = corners[1]
	phase = (phase + SPEED * dt - walked) % GAP
	local till = math.min(long, FAR)
	local fade = math.clamp((till - FIRST) / 4, 0.5, FADE)
	local corner, passed = 1, 0
	for index, head in heads do
		local at = FIRST + phase + (index - 1) * GAP
		local seen = math.clamp(math.min(at - FIRST, till - at) / fade, 0, 1)
		local clear = if at >= till then 1 else 1 - seen
		if math.abs(clear - shownAt[index]) > 0.02 or (clear == 1 and shownAt[index] ~= 1) then
			shownAt[index] = clear
			for _, part in head do
				part.Transparency = clear
			end
		end
		local base = (index - 1) * 4
		if clear == 1 then
			for each = 1, 4 do
				frames[base + each] = AWAY
			end
			continue
		end
		while true do
			local step = (corners[corner + 1] - corners[corner]).Magnitude
			if at <= passed + step or corner + 2 > #corners then
				break
			end
			passed += step
			corner += 1
		end
		local ahead = (corners[corner + 1] - corners[corner]).Unit
		local spot = corners[corner] + ahead * (at - passed)
		local back, front =
			Ground.point(spot.X - ahead.X * 1.5, spot.Z - ahead.Z * 1.5, 0.22),
			Ground.point(spot.X + ahead.X * 1.5, spot.Z + ahead.Z * 1.5, 0.22)
		local flat = CFrame.lookAt((back + front) / 2, front)
		for each = 1, 4 do
			frames[base + each] = flat * offsets[base + each]
		end
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

return Guide
