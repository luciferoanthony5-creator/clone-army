--!strict
-- Builds the valley: six homes in a row, five rows of camps beyond them. The result is saved in
-- the place as workspace.Map so it can be edited by hand in Studio; the game only builds it when
-- it is missing. Code finds things by the names and attributes below, never by position:
--   Map.Homes.Home1..6      Pivot = middle of the home.  Machine, Stand_<Upgrade>, Bench1.., Gate
--   Map.Camps.Camp1..18     Attribute Level.  Pod (part the pod stands on), Sign
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local Valley = {}

local GRASS = Color3.fromRGB(112, 176, 84)
local GRASS_DARK = Color3.fromRGB(94, 156, 72)
local PATH = Color3.fromRGB(222, 190, 134)
local STONE = Color3.fromRGB(150, 152, 160)
local WOOD = Color3.fromRGB(142, 98, 60)
local WOOD_DARK = Color3.fromRGB(104, 70, 44)
local WHITE = Color3.fromRGB(240, 240, 244)
local INK = Color3.fromRGB(40, 42, 54)
local CYAN = Color3.fromRGB(70, 215, 235)
local ROW_GROUND = {
	Color3.fromRGB(126, 176, 84),
	Color3.fromRGB(190, 170, 92),
	Color3.fromRGB(196, 142, 92),
	Color3.fromRGB(128, 120, 134),
	Color3.fromRGB(84, 66, 104),
}
local HOME_COLORS = {
	Color3.fromRGB(235, 80, 74),
	Color3.fromRGB(255, 160, 50),
	Color3.fromRGB(250, 215, 70),
	Color3.fromRGB(80, 200, 110),
	Color3.fromRGB(70, 150, 245),
	Color3.fromRGB(175, 105, 240),
}

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	at: CFrame,
	color: Color3,
	props: any?
): Part
	local made = Instance.new("Part")
	made.Name = name
	made.Size = size
	made.CFrame = at
	made.Color = color
	made.Anchored = true
	made.Material = Enum.Material.SmoothPlastic
	made.TopSurface = Enum.SurfaceType.Smooth
	made.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in props or {} do
		(made :: any)[key] = value
	end
	made.Parent = parent
	return made
end

local DECOR = { CanCollide = false, CanQuery = false, CanTouch = false }

function Valley.label(
	on: BasePart,
	name: string,
	height: number,
	size: UDim2,
	text: string
): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Name = name
	gui.Size = size
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.MaxDistance = 130
	gui.Parent = on
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = text
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.5
	stroke.Color = Color3.fromRGB(20, 20, 30)
	stroke.Parent = label
	return label
end

local function tree(parent: Instance, x: number, z: number, scale: number)
	part(
		parent,
		"Trunk",
		Vector3.new(1.6, 7, 1.6) * scale,
		CFrame.new(x, 3.5 * scale, z),
		WOOD,
		nil
	)
	for level = 0, 2 do
		local wide = (8 - level * 2.2) * scale
		part(
			parent,
			"Leaves",
			Vector3.new(wide, 3 * scale, wide),
			CFrame.new(x, (7 + level * 2.6) * scale, z) * CFrame.Angles(0, level * 0.5, 0),
			GRASS_DARK:Lerp(GRASS, level / 3),
			DECOR
		)
	end
end

-- The stand-in clone machine: a photocopier big enough to walk into. The owner picks the real
-- design from options/machines.png.
local function machine(home: Model, at: CFrame, color: Color3)
	local model = Instance.new("Model")
	model.Name = "Machine"
	local base = part(model, "Base", Vector3.new(14, 5, 9), at * CFrame.new(0, 2.5, 0), WHITE, nil)
	part(model, "Stripe", Vector3.new(14.2, 1, 9.2), at * CFrame.new(0, 4, 0), color, DECOR)
	part(
		model,
		"Glass",
		Vector3.new(11, 0.4, 7),
		at * CFrame.new(0, 5.2, 0),
		CYAN,
		{ Material = Enum.Material.Neon }
	)
	part(
		model,
		"Lid",
		Vector3.new(14, 1.4, 9),
		at * CFrame.new(0, 9, 4) * CFrame.Angles(math.rad(62), 0, 0),
		WHITE,
		nil
	)
	part(
		model,
		"Panel",
		Vector3.new(3, 0.5, 2.4),
		at * CFrame.new(-8.4, 4.6, -2) * CFrame.Angles(math.rad(-18), 0, 0),
		INK,
		nil
	)
	part(model, "Tray", Vector3.new(8, 0.5, 6), at * CFrame.new(0, 0.6, -7), INK, nil)
	part(
		model,
		"Out",
		Vector3.new(1, 1, 1),
		at * CFrame.new(0, 1, -8),
		CYAN,
		{ Transparency = 1, CanCollide = false, CanQuery = false }
	)
	model.PrimaryPart = base
	model.Parent = home
	Valley.label(base, "Title", 11, UDim2.fromScale(16, 3), "CLONE MACHINE")
end

local STANDS = {
	{ "Army", "A" },
	{ "Work", "W" },
	{ "Training", "T" },
	{ "Sword", "S" },
}

local function home(parent: Instance, index: number, x: number)
	local color = HOME_COLORS[index]
	local size = Config.HomeSize
	local model = Instance.new("Model")
	model.Name = "Home" .. index
	local middle = CFrame.new(x, 0, 0)
	local floor = part(
		model,
		"Floor",
		Vector3.new(size, 1, size),
		middle * CFrame.new(0, -0.3, 0),
		Color3.fromRGB(206, 200, 188),
		nil
	)
	model.PrimaryPart = floor
	-- low wall on three sides, open to the valley
	for _, side in { -1, 1 } do
		part(
			model,
			"Wall",
			Vector3.new(2, 6, size),
			middle * CFrame.new(side * size / 2, 3, 0),
			STONE,
			nil
		)
		part(
			model,
			"WallTop",
			Vector3.new(2.6, 1, size + 0.6),
			middle * CFrame.new(side * size / 2, 6.3, 0),
			color,
			nil
		)
		part(
			model,
			"Tower",
			Vector3.new(7, 13, 7),
			middle * CFrame.new(side * size / 2, 6.5, -size / 2),
			STONE,
			nil
		)
		part(
			model,
			"TowerTop",
			Vector3.new(8.4, 2, 8.4),
			middle * CFrame.new(side * size / 2, 14, -size / 2),
			color,
			nil
		)
	end
	part(model, "Wall", Vector3.new(size, 6, 2), middle * CFrame.new(0, 3, size / 2), STONE, nil)
	part(
		model,
		"WallTop",
		Vector3.new(size + 0.6, 1, 2.6),
		middle * CFrame.new(0, 6.3, size / 2),
		color,
		nil
	)
	local gate = part(
		model,
		"Gate",
		Vector3.new(size - 8, 0.2, 4),
		middle * CFrame.new(0, 0.3, -size / 2),
		color,
		DECOR
	)
	gate.Material = Enum.Material.Neon
	gate.Transparency = 0.45
	machine(model, middle * CFrame.new(0, 0.2, 14), color)
	for each, stand in STANDS do
		local at = middle * CFrame.new(-size / 2 + 8, 0.2, -18 + (each - 1) * 13)
		local post = part(
			model,
			"Stand_" .. stand[1],
			Vector3.new(5, 3.4, 5),
			at * CFrame.new(0, 1.7, 0),
			WOOD,
			nil
		)
		part(model, "StandTop", Vector3.new(5.8, 0.8, 5.8), at * CFrame.new(0, 3.8, 0), color, nil)
		Valley.label(post, "Title", 6, UDim2.fromScale(11, 3.6), "")
	end
	-- fifteen benches: as many as the most workers a player can have
	for bench = 0, 14 do
		local at = middle * CFrame.new(size / 2 - 7 - (bench // 5) * 7, 0.2, -20 + (bench % 5) * 9)
		part(
			model,
			"Bench" .. (bench + 1),
			Vector3.new(3, 2.4, 2),
			at * CFrame.new(1.8, 1.2, 0),
			WOOD_DARK,
			{ CanCollide = false }
		)
	end
	local spawnAt =
		part(model, "Start", Vector3.new(8, 0.3, 8), middle * CFrame.new(0, 0.3, -6), WHITE, DECOR)
	spawnAt.Transparency = 0.5
	Valley.label(gate, "Owner", 16, UDim2.fromScale(26, 5), "FREE HOME")
	model.Parent = parent
end

local function camp(
	parent: Instance,
	index: number,
	level: number,
	x: number,
	z: number,
	random: Random
)
	local info = Config.Camps[level]
	local model = Instance.new("Model")
	model.Name = "Camp" .. index
	model:SetAttribute("Level", level)
	local radius = 20 + level * 3
	local middle = CFrame.new(x, 0, z)
	local dirt = part(
		model,
		"Ground",
		Vector3.new(0.6, radius * 2, radius * 2),
		middle * CFrame.new(0, 0.05, 0) * CFrame.Angles(0, 0, math.rad(90)),
		ROW_GROUND[level]:Lerp(PATH, 0.55),
		nil
	)
	dirt.Shape = Enum.PartType.Cylinder
	model.PrimaryPart = dirt
	-- spikes around the back; the front stays open so the way in is obvious
	local count = 14 + level * 4
	for spike = 0, count - 1 do
		local angle = math.rad(-65)
			+ math.rad(310) * spike / (count - 1)
			- math.pi / 2
			+ math.rad(90)
		if math.abs(math.deg(math.atan2(math.sin(angle), math.cos(angle)))) > 32 then
			local tall = 6 + level + random:NextNumber(-1, 1.5)
			local at = middle
				* CFrame.Angles(0, angle, 0)
				* CFrame.new(0, tall / 2 - 0.5, radius)
				* CFrame.Angles(math.rad(-8), 0, 0)
			part(
				model,
				"Stake",
				Vector3.new(1.8, tall, 1.8),
				at,
				WOOD:Lerp(WOOD_DARK, random:NextNumber()),
				{ CanCollide = false }
			)
		end
	end
	local stand = part(
		model,
		"Pod",
		Vector3.new(6, 1.4, 6),
		middle * CFrame.new(0, 0.9, -radius * 0.45),
		INK,
		nil
	)
	part(
		model,
		"PodRing",
		Vector3.new(6.6, 0.5, 6.6),
		stand.CFrame * CFrame.new(0, 0.5, 0),
		CYAN,
		{ Material = Enum.Material.Neon, CanCollide = false }
	)
	local sign = part(
		model,
		"Sign",
		Vector3.new(0.8, 7, 0.8),
		middle * CFrame.new(radius * 0.62, 3.5, radius * 0.75),
		WOOD_DARK,
		nil
	)
	Valley.label(sign, "Title", 7, UDim2.fromScale(17, 5), `LEVEL {level}\n{info.name}`)
	for _, side in { -1, 1 } do
		local pole = part(
			model,
			"Pole",
			Vector3.new(0.7, 13, 0.7),
			middle * CFrame.new(side * radius * 0.55, 6.5, -radius * 0.7),
			WOOD_DARK,
			nil
		)
		part(
			model,
			"Flag",
			Vector3.new(4.5, 3, 0.2),
			pole.CFrame * CFrame.new(2.4, 4.6, 0),
			Color3.fromRGB(150, 40, 60),
			DECOR
		)
	end
	model.Parent = parent
end

function Valley.build()
	local old = workspace:FindFirstChild("Map")
	if old then
		old:Destroy()
	end
	local random = Random.new(7)
	local map = Instance.new("Folder")
	map.Name = "Map"
	local ground = Instance.new("Folder")
	ground.Name = "Ground"
	ground.Parent = map
	local homes = Instance.new("Folder")
	homes.Name = "Homes"
	homes.Parent = map
	local camps = Instance.new("Folder")
	camps.Name = "Camps"
	camps.Parent = map
	local scenery = Instance.new("Folder")
	scenery.Name = "Scenery"
	scenery.Parent = map

	local wide = Config.Homes * Config.HomeSpacing + 60
	part(ground, "HomeGround", Vector3.new(wide, 8, 150), CFrame.new(0, -4.2, 10), GRASS, nil)
	local from = -65
	for level, row in Config.Rows do
		local nextRow = Config.Rows[level + 1]
		local to = if nextRow then (row.z + nextRow.z) / 2 else row.z - 75
		part(
			ground,
			"Ground" .. level,
			Vector3.new(wide, 8, from - to),
			CFrame.new(0, -4.2, (from + to) / 2),
			ROW_GROUND[level],
			nil
		)
		from = to
	end
	local back = from
	for _, side in { -1, 1 } do
		part(
			ground,
			"Cliff",
			Vector3.new(24, 60, 85 - back),
			CFrame.new(side * (wide / 2 + 11), 20, (85 + back) / 2),
			STONE,
			nil
		)
	end
	part(ground, "Cliff", Vector3.new(wide + 46, 60, 24), CFrame.new(0, 20, back - 11), STONE, nil)
	part(ground, "Cliff", Vector3.new(wide + 46, 40, 24), CFrame.new(0, 12, 96), STONE, nil)
	part(
		ground,
		"MainPath",
		Vector3.new(18, 0.3, -back - 50),
		CFrame.new(0, -0.1, (back - 50) / 2 + 20),
		PATH,
		nil
	)

	for index = 1, Config.Homes do
		home(homes, index, (index - (Config.Homes + 1) / 2) * Config.HomeSpacing)
	end
	local index = 0
	local used = {}
	for level, row in Config.Rows do
		for each = 1, row.camps do
			index += 1
			local x = (each - (row.camps + 1) / 2) * (wide - 60) / row.camps
			local z = row.z + (if each % 2 == 0 then -10 else 6)
			table.insert(used, Vector3.new(x, 0, z))
			camp(camps, index, level, x, z, random)
		end
	end
	local placed = 0
	while placed < 90 do
		local x, z =
			random:NextNumber(-wide / 2 + 8, wide / 2 - 8), random:NextNumber(back + 10, -45)
		local clear = math.abs(x) > 16
		for _, at in used do
			if (at - Vector3.new(x, 0, z)).Magnitude < 44 then
				clear = false
			end
		end
		placed += 1
		if clear then
			if z > -300 then
				tree(scenery, x, z, random:NextNumber(0.8, 1.4))
			else
				local size = random:NextNumber(4, 11)
				part(
					scenery,
					"Rock",
					Vector3.new(size, size * 0.8, size),
					CFrame.new(x, size * 0.25, z)
						* CFrame.Angles(random:NextNumber(0, 1), random:NextNumber(0, 6), 0),
					STONE:Lerp(INK, random:NextNumber(0, 0.4)),
					nil
				)
			end
		end
	end
	map.Parent = workspace
	local haze = Lighting:FindFirstChildOfClass("Atmosphere")
	if haze then
		haze.Offset = 0 -- the template's 0.25 draws a hard tinted line at the horizon
	end
	return map
end

function Valley.get(): Instance
	return workspace:FindFirstChild("Map") or Valley.build()
end

return Valley
