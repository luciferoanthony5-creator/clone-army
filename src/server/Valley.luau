--!strict
-- Builds the map: homes, town, camps and bridges on the ground that Land.luau shapes.
-- The result is saved in the place as workspace.Map and Terrain so it can be edited by hand in
-- Studio; the game only builds it when it is missing. Code finds things by the names and
-- attributes below, never by position:
--   Map.Homes.Home1..8      Pivot = middle of the home, open front toward -Z.  Machine, Stand_<Upgrade>, Bench1.., Gate
--   Map.Town                Pivot = its middle.  Goods_<Upgrade>; its Egg comes when the server starts
--   Map.Camps.Camp1..39     Attribute Level, and Beast in a boss place. Pivot = middle, open front toward +Z.  Pod (part the pod stands on), Sign
-- Parts tagged "Floor" are what units can stand on besides Terrain (shared/Ground).
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Land = require(script.Parent.Land)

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
local GOO = Color3.fromRGB(95, 255, 150)
local GOO_PALE = Color3.fromRGB(150, 255, 190)
local ROW_GROUND = {
	Color3.fromRGB(126, 176, 84),
	Color3.fromRGB(190, 170, 92),
	Color3.fromRGB(196, 142, 92),
	Color3.fromRGB(128, 120, 134),
	Color3.fromRGB(84, 66, 104),
}
local BEAST_GROUND: { [string]: Color3 } = {
	["Old Kaboom"] = Color3.fromRGB(84, 76, 88),
	["King Gloop"] = Color3.fromRGB(122, 178, 92),
	["Bonejaw"] = Color3.fromRGB(206, 232, 250),
}
local HOME_COLORS = {
	Color3.fromRGB(235, 80, 74),
	Color3.fromRGB(255, 160, 50),
	Color3.fromRGB(250, 215, 70),
	Color3.fromRGB(80, 200, 110),
	Color3.fromRGB(70, 150, 245),
	Color3.fromRGB(175, 105, 240),
	Color3.fromRGB(255, 120, 190),
	Color3.fromRGB(60, 205, 205),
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

local function tree(parent: Instance, x: number, y: number, z: number, scale: number)
	part(
		parent,
		"Trunk",
		Vector3.new(1.6, 7, 1.6) * scale,
		CFrame.new(x, y + 3.5 * scale, z),
		WOOD,
		nil
	)
	for level = 0, 2 do
		local wide = (8 - level * 2.2) * scale
		part(
			parent,
			"Leaves",
			Vector3.new(wide, 3 * scale, wide),
			CFrame.new(x, y + (7 + level * 2.6) * scale, z) * CFrame.Angles(0, level * 0.5, 0),
			GRASS_DARK:Lerp(GRASS, level / 3),
			DECOR
		)
	end
end

-- The clone machine: a bubbling glass tube, the owner's pick from options/machines.png.
-- Tray is the step players stand at, Out is where a new clone appears.
function Valley.machine(home: Model, at: CFrame, color: Color3)
	local model = Instance.new("Model")
	model.Name = "Machine"
	local function drum(
		name: string,
		wide: number,
		tall: number,
		y: number,
		tint: Color3,
		props: any?
	)
		local made = part(
			model,
			name,
			Vector3.new(tall, wide, wide),
			at * CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.pi / 2),
			tint,
			props
		)
		made.Shape = Enum.PartType.Cylinder
		return made
	end
	local neon = { Material = Enum.Material.Neon, CanCollide = false }
	local base = drum("Base", 10, 1.8, 0.9, INK)
	drum("Stripe", 10.3, 0.5, 1, color, DECOR)
	drum("Ring", 8.8, 0.3, 1.9, GOO, neon)
	-- not the Glass material: that hides see-through things and bubbles behind it
	drum("Glass", 8, 9, 6.4, GOO_PALE, { Transparency = 0.7 })
	drum("Cap", 9.6, 1.6, 11.6, INK)
	drum("CapStripe", 9.9, 0.5, 11.6, color, DECOR)
	drum("CapTop", 4.8, 1, 12.8, INK:Lerp(WHITE, 0.2))
	-- somebody is always half grown inside
	local ghost = { CanCollide = false }
	part(model, "GhostLegs", Vector3.new(1.9, 2, 0.9), at * CFrame.new(0, 3.8, 0), GOO, ghost)
	part(model, "GhostBody", Vector3.new(2, 2, 1), at * CFrame.new(0, 5.8, 0), GOO_PALE, ghost)
	part(model, "GhostArms", Vector3.new(4, 1.9, 0.9), at * CFrame.new(0, 5.8, 0), GOO, ghost)
	part(model, "GhostHead", Vector3.new(1.3, 1.2, 1.2), at * CFrame.new(0, 7.5, 0), GOO, ghost)
	for _, side in { -1, 1 } do
		local tank = at * CFrame.new(side * 7, 0, 1)
		local up = CFrame.Angles(0, 0, math.pi / 2)
		for _, piece in
			{
				{ "Tank", 6.4, 2.6, 3.2, INK:Lerp(WHITE, 0.2) },
				{ "TankGlow", 3.6, 2.75, 3.2, GOO },
			} :: { any }
		do
			local made = part(
				model,
				piece[1],
				Vector3.new(piece[2], piece[3], piece[3]),
				tank * CFrame.new(0, piece[4], 0) * up,
				piece[5],
				if piece[1] == "TankGlow" then neon else nil
			)
			made.Shape = Enum.PartType.Cylinder
		end
		part(
			model,
			"Pipe",
			Vector3.new(4.4, 0.7, 0.7),
			at * CFrame.new(side * 5.4, 7, 0.6) * CFrame.Angles(0, 0, side * -0.5),
			INK,
			DECOR
		)
	end
	local rise = Instance.new("Attachment")
	rise.Position = Vector3.new(1.2, 0, 0) -- the drum lies on its side, so its X points up
	rise.Orientation = Vector3.new(0, 0, -90)
	rise.Parent = base
	local bubbles = Instance.new("ParticleEmitter")
	bubbles.Name = "Bubbles"
	bubbles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	bubbles.Color = ColorSequence.new(Color3.fromRGB(225, 255, 235))
	bubbles.Size = NumberSequence.new(0.5)
	bubbles.Rate = 14
	bubbles.Lifetime = NumberRange.new(1.8, 2.2)
	bubbles.Speed = NumberRange.new(3.5, 4)
	bubbles.SpreadAngle = Vector2.new(14, 14)
	bubbles.LockedToPart = true
	bubbles.Parent = rise
	local glow = Instance.new("PointLight")
	glow.Color = GOO
	glow.Range = 16
	glow.Brightness = 1.5
	glow.Parent = base
	local tray = part(model, "Tray", Vector3.new(7, 0.6, 5), at * CFrame.new(0, 0.3, -7), INK, nil)
	part(model, "TrayLight", Vector3.new(5.4, 0.1, 3.4), at * CFrame.new(0, 0.65, -7), GOO, neon)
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
	Valley.label(tray, "Title", 15, UDim2.fromScale(16, 3), "CLONE MACHINE")
end

local function placeMachine(home: Model, index: number)
	local floor = home.PrimaryPart :: BasePart
	local middle = floor.CFrame * CFrame.new(0, 0.3, 0)
	Valley.machine(home, middle * CFrame.new(0, 0.2, 14), HOME_COLORS[index])
end

-- Swaps in the current machine design and leaves the rest of a hand-edited map alone.
function Valley.renewMachines(map: Instance)
	for index = 1, #Config.Homes do
		local home = (map :: any).Homes["Home" .. index] :: Model
		local old = home:FindFirstChild("Machine")
		if old then
			old:Destroy()
		end
		placeMachine(home, index)
	end
end

-- A mystery egg on its nest. Made when the server starts, so it is not part of the saved map.
-- Clients shake the model "Shell" (init.client.luau).
function Valley.egg(parent: Model, where: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "Egg"
	local at = parent:GetPivot() * where
	local flat = CFrame.Angles(0, 0, math.pi / 2)
	for each, size in { Vector3.new(1, 9, 9), Vector3.new(0.8, 7.4, 7.4) } do
		local step = part(
			model,
			"Step",
			size,
			at * CFrame.new(0, each * 0.9 - 0.4, 0) * flat,
			if each == 1 then STONE else Color3.fromRGB(240, 226, 196),
			{ Shape = Enum.PartType.Cylinder }
		)
		step.CastShadow = each == 1
	end
	for each = 1, 26 do -- straw, criss-cross round the egg
		local turn = each * 2.4
		part(
			model,
			"Straw",
			Vector3.new(3.4, 0.45, 0.45),
			at
				* CFrame.Angles(0, turn, 0)
				* CFrame.new(0, 2 + (each % 4) * 0.3, 2.4)
				* CFrame.Angles(0, (each % 3 - 1) * 0.4, (each % 5 - 2) * 0.14),
			if each % 2 == 0 then Color3.fromRGB(226, 178, 84) else Color3.fromRGB(196, 140, 58),
			DECOR
		)
	end
	local shell = Instance.new("Model")
	shell.Name = "Shell"
	local function ball(size: Vector3, spot: CFrame, color: Color3): Part
		local made = part(shell, "Ball", size, spot, color, DECOR)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = made
		return made
	end
	local wide, tall = 2.3, 3
	local middle = at * CFrame.new(0, 4.5, 0)
	shell.PrimaryPart =
		ball(Vector3.new(wide, tall, wide) * 2, middle, Color3.fromRGB(255, 244, 220))
	local spots = {
		Color3.fromRGB(110, 230, 90),
		Color3.fromRGB(255, 200, 50),
		Color3.fromRGB(120, 215, 255),
	}
	for each = 1, 13 do -- a spot in the colour of each thing that hatches
		local lift = 1 - 2 * (each - 0.5) / 13
		local turn, out = each * 2.4, math.sqrt(1 - lift * lift)
		local way = Vector3.new(math.cos(turn) * out, lift, math.sin(turn) * out)
		local on = way * Vector3.new(wide, tall, wide)
		local face = (way / Vector3.new(wide, tall, wide)).Unit
		local across = 1 + each % 3 * 0.35
		ball(
			Vector3.new(across, across, 0.3),
			middle * CFrame.lookAlong(on, face, Vector3.xAxis),
			spots[each % 3 + 1]
		)
	end
	shell.Parent = model
	model.PrimaryPart = model:FindFirstChild("Step") :: BasePart
	local odds = {}
	for _, each in Config.Egg.odds do
		table.insert(odds, `{each.mut} {each.chance}%`)
	end
	Valley.label(
		shell.PrimaryPart :: BasePart,
		"Title",
		5.6,
		UDim2.fromScale(12, 4),
		`MYSTERY EGG\n{Config.Egg.price} coins\n{table.concat(odds, "  ")}`
	)
	model.Parent = parent
	return model
end

-- The stand for the player's own health. Like the egg it is made when the server starts.
function Valley.healthStand(home: Model)
	local at = home:GetPivot() * CFrame.new(-Config.HomeSize / 2 + 8, 0.5, -29)
	local flat = CFrame.Angles(0, 0, math.pi / 2)
	local round = { Shape = Enum.PartType.Cylinder }
	local post = part(
		home,
		"Stand_Health",
		Vector3.new(1, 7, 7),
		at * flat,
		Color3.fromRGB(58, 72, 104),
		round
	)
	part(
		home,
		"HeartStep",
		Vector3.new(0.6, 5.6, 5.6),
		at * CFrame.new(0, 0.7, 0) * flat,
		STONE,
		round
	)
	local heart = at
		* CFrame.new(0, 3.9, 0)
		* CFrame.Angles(0, math.rad(-65), 0)
		* CFrame.Angles(0, 0, math.pi / 4)
	local red = Color3.fromRGB(255, 70, 96)
	-- a square on its corner with a round on each upper side
	part(home, "Heart", Vector3.new(2.6, 2.6, 1.4), heart, red, DECOR)
	for _, side in { CFrame.new(0, 1.3, 0), CFrame.new(1.3, 0, 0) } do
		local lobe = part(
			home,
			"Heart",
			Vector3.new(1.4, 2.6, 2.6),
			heart * side * CFrame.Angles(0, math.pi / 2, 0),
			red,
			round
		)
		lobe.CanCollide = false
	end
	Valley.label(post, "Title", 8.4, UDim2.fromScale(11, 3.6), "")
end

local STANDS = {
	{ "Army", "A" },
	{ "Work", "W" },
	{ "Training", "T" },
	{ "Sword", "S" },
}

local function home(parent: Instance, index: number, middle: CFrame)
	local color = HOME_COLORS[index]
	local size = Config.HomeSize
	local model = Instance.new("Model")
	model.Name = "Home" .. index
	local floor = part(
		model,
		"Floor",
		Vector3.new(size, 1, size),
		middle * CFrame.new(0, -0.3, 0),
		Color3.fromRGB(206, 200, 188),
		nil
	)
	model.PrimaryPart = floor
	CollectionService:AddTag(floor, "Floor")
	part(
		model,
		"Slab",
		Vector3.new(size + 4, 5, size + 4),
		middle * CFrame.new(0, -2.6, 0),
		STONE,
		nil
	)
	-- low wall on three sides, open to the plaza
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
	placeMachine(model, index)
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

local ROOF = Color3.fromRGB(150, 40, 60)
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder's length runs along X

local function drum(
	model: Model,
	name: string,
	at: CFrame,
	wide: number,
	tall: number,
	color: Color3
)
	local made = part(model, name, Vector3.new(tall, wide, wide), at * UPRIGHT, color, nil)
	made.Shape = Enum.PartType.Cylinder
	return made
end

local function flag(model: Model, at: CFrame)
	local pole =
		part(model, "Pole", Vector3.new(0.7, 13, 0.7), at * CFrame.new(0, 6.5, 0), WOOD_DARK, nil)
	part(
		model,
		"Flag",
		Vector3.new(4.5, 3, 0.2),
		pole.CFrame * CFrame.new(2.4, 4.6, 0),
		ROOF,
		DECOR
	)
end

local function tent(model: Model, at: CFrame, wide: number, tall: number, color: Color3)
	for turn = 0, 3 do -- four corner wedges with their high corners together make a pyramid
		local quarter = Instance.new("CornerWedgePart")
		quarter.Name = "Tent"
		quarter.Size = Vector3.new(wide / 2, tall, wide / 2)
		quarter.CFrame = at
			* CFrame.Angles(0, turn * math.pi / 2, 0)
			* CFrame.new(-wide / 4, tall / 2, wide / 4)
		quarter.Color = color
		quarter.Material = Enum.Material.Fabric
		quarter.Anchored = true
		quarter.CanCollide = false
		quarter.Parent = model
	end
	local mouth = at * CFrame.new(0, tall * 0.2, wide * 0.42) * CFrame.Angles(math.rad(-35), 0, 0)
	part(model, "TentDoor", Vector3.new(wide * 0.2, tall * 0.5, 0.3), mouth, INK, DECOR)
end

-- Each style furnishes a camp around its middle. The front (+Z) stays open so the way in is
-- obvious. Units ignore walls, so chasers, who start behind the camp, need a door to come out of.
local STYLES = {}

function STYLES.WarCamp(model: Model, middle: CFrame, radius: number, level: number, random: Random)
	local count = 14 + level * 4
	for spike = 0, count - 1 do
		local angle = math.rad(25 + 310 * spike / (count - 1))
		if math.deg(angle) > 32 and math.deg(angle) < 328 then
			local tall = 6 + level + random:NextNumber(-1, 1.5)
			part(
				model,
				"Stake",
				Vector3.new(1.8, tall, 1.8),
				middle
					* CFrame.Angles(0, angle, 0)
					* CFrame.new(0, tall / 2 - 0.5, radius)
					* CFrame.Angles(math.rad(-8), 0, 0),
				WOOD:Lerp(WOOD_DARK, random:NextNumber()),
				{ CanCollide = false }
			)
		end
	end
	local red, orange = Color3.fromRGB(205, 75, 70), Color3.fromRGB(230, 140, 70)
	tent(model, middle * CFrame.new(0, 0.3, -radius * 0.8), 10, 9, red)
	tent(
		model,
		middle * CFrame.new(-radius * 0.68, 0.3, -2) * CFrame.Angles(0, 1.2, 0),
		9,
		8,
		orange
	)
	tent(model, middle * CFrame.new(radius * 0.68, 0.3, -2) * CFrame.Angles(0, -1.2, 0), 9, 8, red)
	local fire = middle * CFrame.new(-radius * 0.4, 0, radius * 0.42)
	drum(model, "FireRing", fire * CFrame.new(0, 0.6, 0), 4.4, 0.9, STONE)
	local flame = part(
		model,
		"Flame",
		Vector3.new(1.2, 0.7, 1.2),
		fire * CFrame.new(0, 1.4, 0),
		Color3.fromRGB(255, 170, 60),
		{ Material = Enum.Material.Neon, CanCollide = false }
	)
	local burning = Instance.new("Fire")
	burning.Size, burning.Heat = 5, 7
	burning.Parent = flame
	flag(model, middle * CFrame.new(-radius * 0.5, 0, -radius * 0.72))
	flag(model, middle * CFrame.new(radius * 0.5, 0, -radius * 0.72))
end

function STYLES.StoneFort(
	model: Model,
	middle: CFrame,
	radius: number,
	level: number,
	_random: Random
)
	local half, tall = radius * 0.95, 5 + level
	local stone = STONE:Lerp(INK, if level > 3 then 0.35 else 0.1)
	local edge = stone:Lerp(WHITE, 0.25)
	local function wall(at: CFrame, long: number)
		part(model, "Wall", Vector3.new(long, tall, 3), at * CFrame.new(0, tall / 2, 0), stone, nil)
		part(model, "Ledge", Vector3.new(long, 0.6, 3.8), at * CFrame.new(0, tall, 0), edge, nil)
		local teeth = math.floor(long / 5)
		for tooth = 1, teeth do
			local along = (tooth - (teeth + 1) / 2) * long / teeth
			part(
				model,
				"Tooth",
				Vector3.new(2.4, 2, 3),
				at * CFrame.new(along, tall + 1.3, 0),
				stone,
				nil
			)
		end
	end
	local side = CFrame.Angles(0, math.pi / 2, 0)
	wall(middle * CFrame.new(-half, 0, 0) * side, half * 2)
	wall(middle * CFrame.new(half, 0, 0) * side, half * 2)
	wall(middle * CFrame.new(0, 0, -half), half * 2)
	local wing = half * 0.5
	wall(middle * CFrame.new(-half + wing / 2, 0, half), wing)
	wall(middle * CFrame.new(half - wing / 2, 0, half), wing)
	-- the back gate, where the chasers come from
	local gate = Vector3.new(20, tall * 0.85, 3.4)
	part(model, "BackGate", gate, middle * CFrame.new(0, tall * 0.425, -half), INK, DECOR)
	for x = -1, 1, 2 do
		for z = -1, 1, 2 do
			local tower = middle * CFrame.new(x * half, 0, z * half)
			drum(model, "Tower", tower * CFrame.new(0, tall * 0.8, 0), 10, tall * 1.6, stone)
			for ring = 0, 4 do -- a stepped cone
				local at = tower * CFrame.new(0, tall * 1.6 + 0.8 + ring * 1.6, 0)
				drum(model, "Roof", at, 12 - ring * 2.5, 1.6, ROOF)
			end
		end
	end
end

-- The three boss places. A leaning block that stands on the ground at `at`.
local function shard(
	model: Model,
	name: string,
	at: CFrame,
	wide: number,
	tall: number,
	color: Color3
): Part
	part(model, name, Vector3.new(wide, tall, wide), at * CFrame.new(0, tall * 0.4, 0), color, nil)
	return part(
		model,
		name,
		Vector3.new(wide * 0.62, tall * 0.4, wide * 0.62),
		at * CFrame.new(0, tall * 1.05, 0),
		color:Lerp(WHITE, 0.12),
		nil
	)
end

-- Spots round a boss place, with room for the way in and the door at the back.
local function round(middle: CFrame, radius: number, count: number): { CFrame }
	local spots = {}
	for index = 0, count - 1 do
		local angle = 360 * (index + 0.5) / count
		if angle > 34 and angle < 326 and math.abs(angle - 180) > 24 then
			table.insert(
				spots,
				middle * CFrame.Angles(0, math.rad(angle), 0) * CFrame.new(0, -1, radius)
			)
		end
	end
	return spots
end

function STYLES.VolcanoThrone(
	model: Model,
	middle: CFrame,
	radius: number,
	_level: number,
	random: Random
)
	local dark, hot = Color3.fromRGB(58, 52, 62), Color3.fromRGB(255, 122, 24)
	local neon = { Material = Enum.Material.Neon, CanCollide = false, CanQuery = false }
	for _, spot in round(middle, radius, 18) do
		shard(
			model,
			"Spire",
			spot * CFrame.Angles(math.rad(random:NextNumber(4, 14)), random:NextNumber(0, 1), 0),
			random:NextNumber(5, 7.5),
			random:NextNumber(14, 26),
			dark
		)
	end
	local peak = middle * CFrame.new(0, 0, -radius - 6)
	for step = 0, 5 do
		drum(
			model,
			"Volcano",
			peak * CFrame.new(0, step * 6 + 3, 0),
			34 - step * 4.6,
			6,
			dark:Lerp(WHITE, step * 0.02)
		)
	end
	drum(model, "Lava", peak * CFrame.new(0, 36.4, 0), 9, 1.2, hot).Material = Enum.Material.Neon
	for _, side in { -9, 0, 9 } do -- lava running down over the steps
		for step = 1, 5 do
			local out = (34 - step * 4.6) / 2
			local turn = peak * CFrame.Angles(0, math.rad(side * 5), 0)
			part(
				model,
				"LavaRun",
				Vector3.new(2.4, 6.2, 0.6),
				turn * CFrame.new(0, step * 6 + 3, out),
				hot,
				neon
			)
		end
	end
	part(model, "Door", Vector3.new(12, 9, 2), peak * CFrame.new(0, 4.4, 17), INK, DECOR)
	for index = 0, 6 do -- cracks in the floor
		local turn = middle * CFrame.Angles(0, math.rad(index * 51 + 12), 0)
		part(
			model,
			"Crack",
			Vector3.new(1, 0.15, radius * 0.62),
			turn * CFrame.new(0, 0.42, radius * 0.58),
			hot,
			neon
		)
	end
end

function STYLES.JungleRuin(
	model: Model,
	middle: CFrame,
	radius: number,
	_level: number,
	random: Random
)
	local stone, moss = Color3.fromRGB(148, 152, 148), Color3.fromRGB(88, 184, 62)
	for index, spot in round(middle, radius - 1, 14) do
		local tall = random:NextNumber(9, 20)
		part(
			model,
			"Pillar",
			Vector3.new(4.4, tall, 4.4),
			spot * CFrame.new(0, tall / 2, 0),
			stone,
			nil
		)
		part(
			model,
			"PillarFoot",
			Vector3.new(6, 2.4, 6),
			spot * CFrame.new(0, 1.8, 0),
			stone:Lerp(INK, 0.15),
			nil
		)
		part(
			model,
			"Moss",
			Vector3.new(7.4, 1.4, 7.4),
			spot * CFrame.new(0, tall + 0.6, 0) * CFrame.Angles(0, index * 0.7, 0.08),
			moss,
			nil
		)
	end
	local temple = middle * CFrame.new(0, 0, -radius - 6)
	for step, size in { { 34, 7, 22 }, { 28, 7, 18 }, { 20, 12, 14 } } do
		local y = if step == 3 then 20 else step * 7 - 3.5
		part(
			model,
			"Temple",
			Vector3.new(size[1], size[2], size[3]),
			temple * CFrame.new(0, y, 0),
			stone:Lerp(INK, step * 0.05),
			nil
		)
		part(
			model,
			"Moss",
			Vector3.new(size[1] + 1.4, 1.2, size[3] + 1.4),
			temple * CFrame.new(0, y + size[2] / 2, 0),
			moss:Lerp(INK, step * 0.06),
			nil
		)
	end
	for side = -1, 1, 2 do -- the stone face over the door
		part(
			model,
			"Eye",
			Vector3.new(3.4, 3.4, 0.6),
			temple * CFrame.new(side * 4.6, 21.6, 7.2),
			Color3.fromRGB(255, 220, 60),
			{ Material = Enum.Material.Neon, CanCollide = false }
		)
	end
	part(model, "Mouth", Vector3.new(9, 2.2, 0.6), temple * CFrame.new(0, 16.4, 7.2), INK, DECOR)
	part(model, "Door", Vector3.new(12, 9, 1), temple * CFrame.new(0, 4.4, 11), INK, DECOR)
end

function STYLES.FrozenBowl(
	model: Model,
	middle: CFrame,
	radius: number,
	_level: number,
	random: Random
)
	local ice, deep = Color3.fromRGB(176, 226, 255), Color3.fromRGB(70, 160, 230)
	for index, spot in round(middle, radius, 18) do
		shard(
			model,
			"IceSpike",
			spot * CFrame.Angles(math.rad(random:NextNumber(6, 16)), random:NextNumber(0, 1), 0),
			random:NextNumber(4.5, 7),
			random:NextNumber(12, 26),
			if index % 3 == 0 then deep else ice
		)
	end
	local throne = middle * CFrame.new(0, 0, -radius - 6)
	drum(model, "IceFoot", throne * CFrame.new(0, 5, 0), 30, 10, ice)
	drum(model, "IceFoot", throne * CFrame.new(0, 12, 0), 24, 4, WHITE)
	for index = -2, 2 do
		shard(
			model,
			"IceCrown",
			throne * CFrame.new(index * 5, 13, -2) * CFrame.Angles(0, 0, math.rad(index * -9)),
			5,
			26 - math.abs(index) * 6,
			if index % 2 == 0 then ice else deep
		)
	end
	part(model, "Door", Vector3.new(12, 9, 2), throne * CFrame.new(0, 4.4, 14.6), INK, DECOR)
end

local function camp(
	parent: Instance,
	index: number,
	level: number,
	middle: CFrame,
	random: Random,
	beast: string?
)
	local info = Config.Camps[level]
	local model = Instance.new("Model")
	model.Name = "Camp" .. index
	model:SetAttribute("Level", level)
	model:SetAttribute("Beast", beast)
	local style = if beast then (Config.BeastPlaces :: any)[beast] else info.style
	local radius = Rules.campRadius(level)
	local tint = if beast then BEAST_GROUND[beast] else ROW_GROUND[level]:Lerp(PATH, 0.55)
	local ground: Part
	if style ~= "StoneFort" then
		ground = drum(model, "Ground", middle * CFrame.new(0, 0.05, 0), radius * 2, 0.6, tint)
	else
		local floor = Vector3.new(radius * 2, 0.6, radius * 2)
		ground = part(
			model,
			"Ground",
			floor,
			middle * CFrame.new(0, 0.05, 0),
			tint:Lerp(STONE, 0.5),
			nil
		)
	end
	ground.PivotOffset = ground.CFrame:ToObjectSpace(middle)
	model.PrimaryPart = ground
	CollectionService:AddTag(ground, "Floor")
	if style ~= "StoneFort" then
		drum(model, "Slab", middle * CFrame.new(0, -2.3, 0), radius * 2 + 2, 4.4, STONE)
	else
		local slab = Vector3.new(radius * 2 + 2, 4.4, radius * 2 + 2)
		part(model, "Slab", slab, middle * CFrame.new(0, -2.3, 0), STONE, nil)
	end
	STYLES[style](model, middle, radius, level, random)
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
	-- in front of any wall, so the name can be read on the way in
	local sign = part(
		model,
		"Sign",
		Vector3.new(0.8, 7, 0.8),
		middle * CFrame.new(radius * 0.62, 3.5, radius + 5),
		WOOD_DARK,
		nil
	)
	Valley.label(sign, "Title", 7, UDim2.fromScale(17, 5), `LEVEL {level}\n{info.name}`)
	model.Parent = parent
end

-- Rebuilds every camp where it stands and leaves the rest of a hand-edited map alone.
function Valley.renewCamps(map: Instance)
	local folder = (map :: any).Camps :: Instance
	for index, old in folder:GetChildren() do
		local at = (old :: Model):GetPivot()
		local number = tonumber(string.match(old.Name, "%d+")) or index
		local level = old:GetAttribute("Level") :: number
		local beast = old:GetAttribute("Beast") :: string?
		old:Destroy()
		camp(folder, number, level, at, Random.new(number), beast)
	end
end

-- The lands --------------------------------------------------------------------------------

local function rock(
	parent: Instance,
	at: Vector3,
	size: number,
	color: Color3,
	random: Random,
	material: Enum.Material?
)
	part(
		parent,
		"Rock",
		Vector3.new(size, size * random:NextNumber(0.6, 1.1), size * random:NextNumber(0.7, 1.2)),
		CFrame.new(at + Vector3.new(0, size * 0.2, 0))
			* CFrame.Angles(
				random:NextNumber(-0.4, 0.4),
				random:NextNumber(0, 6),
				random:NextNumber(-0.4, 0.4)
			),
		color,
		{ Material = material or Enum.Material.Slate }
	)
end

-- What grows in each land, in the order of Config.Lands.
local GROWS: { (Instance, Vector3, number, Random) -> () } = {
	function(parent, at, scale, random)
		if random:NextNumber() < 0.7 then
			tree(parent, at.X, at.Y, at.Z, scale)
		else
			for _ = 1, 5 do
				local off = Vector3.new(random:NextNumber(-4, 4), 0.8, random:NextNumber(-4, 4))
				part(
					parent,
					"Flower",
					Vector3.new(0.9, 1.2, 0.9),
					CFrame.new(at + off),
					HOME_COLORS[random:NextInteger(1, 6)],
					DECOR
				)
			end
		end
	end,
	function(parent, at, scale, random)
		local tint = Color3.fromRGB(236, 120, 40)
			:Lerp(Color3.fromRGB(200, 50, 40), random:NextNumber())
		part(
			parent,
			"Stem",
			Vector3.new(1.8, 12, 1.8) * scale,
			CFrame.new(at + Vector3.new(0, 6 * scale, 0)),
			WOOD_DARK,
			{ Material = Enum.Material.Wood }
		)
		for _, blob in { { 0, 14, 0, 11 }, { 4, 11, 2, 8 }, { -4, 12, -2, 8 } } do
			local wide = blob[4] * scale
			part(
				parent,
				"Crown",
				Vector3.new(wide, wide * 0.7, wide),
				CFrame.new(at + Vector3.new(blob[1], blob[2], blob[3]) * scale)
					* CFrame.Angles(0, blob[1] * 0.3 + scale, 0),
				tint:Lerp(WHITE, (blob[2] - 11) * 0.03),
				DECOR
			)
		end
	end,
	function(parent, at, scale, random)
		if random:NextNumber() < 0.55 then
			local green = Color3.fromRGB(86, 150, 84)
			part(
				parent,
				"Cactus",
				Vector3.new(2, 11, 2) * scale,
				CFrame.new(at + Vector3.new(0, 5.5 * scale, 0)),
				green,
				nil
			)
			for _, side in { -1, 1 } do
				part(
					parent,
					"Cactus",
					Vector3.new(2.6, 1.6, 1.6) * scale,
					CFrame.new(at + Vector3.new(side * 2, 5, 0) * scale),
					green,
					nil
				)
				part(
					parent,
					"Cactus",
					Vector3.new(1.6, 4, 1.6) * scale,
					CFrame.new(at + Vector3.new(side * 3, 7, 0) * scale),
					green,
					nil
				)
			end
		else
			rock(
				parent,
				at,
				scale * 9,
				Color3.fromRGB(206, 112, 70),
				random,
				Enum.Material.Sandstone
			)
		end
	end,
	function(parent, at, scale, random)
		if random:NextNumber() < 0.75 then
			part(
				parent,
				"Stem",
				Vector3.new(1.5, 5, 1.5) * scale,
				CFrame.new(at + Vector3.new(0, 2.5 * scale, 0)),
				WOOD_DARK,
				nil
			)
			for level = 0, 3 do
				local wide = (10 - level * 2.4) * scale
				local at2 = at + Vector3.new(0, (5 + level * 3.2) * scale, 0)
				drum(
					parent :: any,
					"Pine",
					CFrame.new(at2),
					wide,
					2.6 * scale,
					Color3.fromRGB(52, 112, 104)
				).CanCollide =
					false
				drum(
					parent :: any,
					"PineSnow",
					CFrame.new(at2 + Vector3.new(0, 1.5 * scale, 0)),
					wide * 0.86,
					0.6 * scale,
					WHITE
				).CanCollide =
					false
			end
		else
			part(
				parent,
				"Ice",
				Vector3.new(3, 12, 3) * scale,
				CFrame.new(at)
					* CFrame.Angles(random:NextNumber(-0.4, 0.4), random:NextNumber(0, 6), 0.2)
					* CFrame.new(0, 4 * scale, 0),
				Color3.fromRGB(150, 215, 255),
				{ Material = Enum.Material.Ice, Transparency = 0.15 }
			)
		end
	end,
	function(parent, at, scale, random)
		local lean = CFrame.Angles(
			random:NextNumber(-0.35, 0.35),
			random:NextNumber(0, 6),
			random:NextNumber(-0.35, 0.35)
		)
		local tall = 14 * scale
		part(
			parent,
			"Spire",
			Vector3.new(3.4 * scale, tall, 3.4 * scale),
			CFrame.new(at) * lean * CFrame.new(0, tall * 0.35, 0),
			Color3.fromRGB(48, 42, 52),
			{ Material = Enum.Material.Basalt }
		)
		part(
			parent,
			"Ember",
			Vector3.new(3.6 * scale, 0.7, 3.6 * scale),
			CFrame.new(at) * lean * CFrame.new(0, tall * random:NextNumber(0.2, 0.6), 0),
			Color3.fromRGB(255, 100, 30),
			{ Material = Enum.Material.Neon, CanCollide = false }
		)
	end,
	function(parent, at, scale, random) -- tall jungle trees and palms: a bent trunk and a star of leaves
		if random:NextNumber() < 0.55 then
			local dark = Color3.fromRGB(30, 118, 52)
			part(
				parent,
				"Stem",
				Vector3.new(2.4, 17, 2.4) * scale,
				CFrame.new(at + Vector3.new(0, 8.5 * scale, 0)),
				WOOD_DARK,
				nil
			)
			for layer = 0, 2 do
				local wide = (13 - layer * 3.4) * scale
				part(
					parent,
					"Crown",
					Vector3.new(wide, 3.4 * scale, wide),
					CFrame.new(at + Vector3.new(0, (14 + layer * 3.2) * scale, 0))
						* CFrame.Angles(0, layer * 0.6 + scale * 3, 0),
					dark:Lerp(GRASS, layer * 0.25),
					DECOR
				)
			end
			return
		end
		local lean = CFrame.new(at) * CFrame.Angles(0, random:NextNumber(0, 6), 0)
		local top = lean
		for _ = 1, 4 do
			local piece = top * CFrame.Angles(math.rad(7), 0, 0)
			part(
				parent,
				"Palm",
				Vector3.new(1.5, 4, 1.5) * scale,
				piece * CFrame.new(0, 1.9 * scale, 0),
				WOOD,
				nil
			)
			top = piece * CFrame.new(0, 3.7 * scale, 0)
		end
		for leaf = 0, 5 do
			part(
				parent,
				"PalmLeaf",
				Vector3.new(2.4, 0.5, 8) * scale,
				top
					* CFrame.Angles(0, leaf * math.pi / 3, 0)
					* CFrame.Angles(math.rad(-22), 0, 0)
					* CFrame.new(0, 0, 3.6 * scale),
				if leaf % 2 == 0 then Color3.fromRGB(56, 160, 60) else GRASS,
				DECOR
			)
		end
	end,
	function(parent, at, scale, random)
		rock(parent, at, scale * 5, Color3.fromRGB(150, 168, 186), random)
	end,
}

local TOWN_COLORS = {
	Color3.fromRGB(255, 102, 178),
	Color3.fromRGB(255, 205, 50),
	Color3.fromRGB(0, 162, 255),
	Color3.fromRGB(255, 205, 50),
	Color3.fromRGB(255, 102, 178),
}

local function board(on: Model, at: CFrame, size: Vector3, color: Color3, words: string)
	part(on, "BoardEdge", size + Vector3.new(1, 1, -0.2), at, WHITE, DECOR)
	local face = part(on, "Board", size, at * CFrame.new(0, 0, -0.2), color, DECOR)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.Parent = face
	local text = Instance.new("TextLabel")
	text.Size, text.Position = UDim2.fromScale(0.9, 0.8), UDim2.fromScale(0.05, 0.1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = WHITE
	text.Text = words
	text.Parent = gui
end

-- A sign where a trail or bridge begins, so players know what waits on the other side.
local SIGNS = {
	["Green Mountains"] = "LEVEL 2\nAutumn Woods",
	["Mirror Lake"] = "LEVEL 2\nMirror Lake",
	["Red River"] = "LEVEL 3\nRed Canyon",
	["The Sea"] = "THE GREAT SEA\nTake a boat!",
	["Frozen Wall"] = "LEVEL 4\nFrozen Peaks",
	["Crater Rim"] = "LEVEL 5\nThe Crater",
}
local function waySign(parent: Instance, barrier: any, trail: any)
	local a, b = trail[1], trail[2]
	local from = Vector3.new(a[1], 0, a[2])
	local way = (Vector3.new(b[1], 0, b[2]) - from).Unit
	local spot = from - way * 12 + Vector3.new(-way.Z, 0, way.X) * 25
	local foot = CFrame.lookAlong(Vector3.new(spot.X, Land.at(spot.X, spot.Z), spot.Z), -way)
	for _, side in { -1, 1 } do
		part(
			parent,
			"SignPost",
			Vector3.new(1, 13, 1),
			foot * CFrame.new(side * 6.5, 5.5, 0),
			WOOD_DARK,
			nil
		)
	end
	board(
		parent :: any,
		foot * CFrame.new(0, 10, -0.6),
		Vector3.new(16, 6, 0.8),
		WOOD,
		SIGNS[barrier.name]
	)
end

-- A wide wooden bridge from bank to bank: planks to walk on, beams and posts under them.
local function bridge(parent: Instance, water: any, trail: any): Model
	local a, b = trail[1], trail[2]
	local top = water.water + Config.Bridge.over
	local from, to = Vector3.new(a[1], top, a[2]), Vector3.new(b[1], top, b[2])
	local long, wide = (to - from).Magnitude, Config.Bridge.half * 2
	local model = Instance.new("Model")
	model.Name = "Bridge"
	local start = CFrame.lookAt(from, to)
	local deck = part(
		model,
		"Deck",
		Vector3.new(wide, 1, long),
		start * CFrame.new(0, -0.5, -long / 2),
		WOOD_DARK,
		nil
	)
	model.PrimaryPart = deck
	CollectionService:AddTag(deck, "Floor")
	local planks = math.round(long / 5)
	for plank = 1, planks do
		part(
			model,
			"Plank",
			Vector3.new(wide + 1, 0.3, long / planks - 0.5),
			start * CFrame.new(0, 0.1, -(plank - 0.5) * long / planks),
			WOOD:Lerp(PATH, plank % 3 * 0.12),
			DECOR
		)
	end
	local posts = math.max(1, math.round(long / 20))
	for side = -1, 1, 2 do
		for post = 0, posts do
			local at = start * CFrame.new(side * (wide / 2 + 0.6), 0, -post * long / posts)
			part(
				model,
				"BridgePost",
				Vector3.new(2, 22, 2),
				at * CFrame.new(0, -6.4, 0),
				WOOD_DARK,
				nil
			)
			part(
				model,
				"BridgeCap",
				Vector3.new(2.6, 0.8, 2.6),
				at * CFrame.new(0, 4.8, 0),
				Color3.fromRGB(255, 196, 40),
				DECOR
			)
		end
		part(
			model,
			"Rail",
			Vector3.new(0.8, 0.9, long),
			start * CFrame.new(side * (wide / 2 + 0.6), 3, -long / 2),
			WOOD,
			nil
		)
	end
	model.Parent = parent
	return model
end

-- Lava pools and smoke round the boss's floor.
local function crater(parent: Instance)
	for index = 0, 8 do
		local angle = index * 40 + 5
		local at = Rules.onLoop(Config.Barriers[#Config.Barriers].loop, angle, -52)
		local y, used = Land.at(at.X, at.Z)
		if used < 0.1 then
			local pool = drum(
				parent :: any,
				"Lava",
				CFrame.new(at.X, y + 0.2, at.Z),
				15 + index % 3 * 5,
				2,
				Color3.fromRGB(255, 96, 24)
			)
			pool.Material = Enum.Material.Neon
			pool.CanCollide = false
			local glow = Instance.new("PointLight")
			glow.Color, glow.Range, glow.Brightness = Color3.fromRGB(255, 120, 50), 34, 2
			glow.Parent = pool
			if index % 2 == 0 then
				local smoke = Instance.new("Smoke")
				smoke.Color, smoke.Size, smoke.RiseVelocity, smoke.Opacity =
					Color3.fromRGB(80, 60, 70), 14, 9, 0.18
				smoke.Parent = pool
			end
		end
	end
end

-- The town: a paved round with the shop and the egg house, near every home.
-- Every frame here looks at the customer along -Z.
local function marketStall(town: Model, at: CFrame)
	local red, blue = Color3.fromRGB(226, 48, 48), Color3.fromRGB(0, 132, 232)
	part(town, "StallFloor", Vector3.new(26, 1, 14), at * CFrame.new(0, 0.5, 0), STONE, nil)
	part(town, "StallBack", Vector3.new(24, 11, 1), at * CFrame.new(0, 6.5, 6), blue, nil)
	for side = -1, 1, 2 do
		for z = -1, 1, 2 do
			part(
				town,
				"StallPost",
				Vector3.new(1.2, 14, 1.2),
				at * CFrame.new(side * 11.6, 8, z * 5.6),
				WOOD,
				nil
			)
		end
	end
	for each = 0, 4 do
		part(
			town,
			"StallFront",
			Vector3.new(4.2, 3.6, 1),
			at * CFrame.new((each - 2) * 4.5, 2.8, -4.4),
			blue,
			nil
		)
	end
	part(
		town,
		"StallTop",
		Vector3.new(24, 0.8, 3.6),
		at * CFrame.new(0, 5, -4.4),
		Color3.fromRGB(255, 205, 50),
		nil
	)
	for each = 0, 7 do -- the awning, stripe by stripe
		local color = if each % 2 == 0 then red else WHITE
		local x = (each - 3.5) * 3.4
		part(
			town,
			"Awning",
			Vector3.new(3.4, 0.8, 15),
			at * CFrame.new(x, 15.4, -0.6) * CFrame.Angles(math.rad(-12), 0, 0),
			color,
			nil
		)
		part(town, "Awning", Vector3.new(3.4, 2.4, 0.7), at * CFrame.new(x, 12.8, -8), color, DECOR)
	end
	board(town, at * CFrame.new(0, 18.6, -6), Vector3.new(15, 4, 0.8), red, "SHOP")
	-- the goods: what they are is Config.Upgrades; init.server.luau puts a prompt on each
	for each, name in { "Sword", "Health", "Training" } do
		local spot = at * CFrame.new((each - 2) * 8.6, 5.4, -4.4)
		local stand =
			part(town, "Goods_" .. name, Vector3.new(4, 0.5, 3), spot, INK, { CanCollide = false })
		Valley.label(
			stand,
			"Title",
			4.6,
			UDim2.fromScale(7, 1.6),
			(Config.Upgrades :: any)[name].name
		)
		if name == "Sword" then
			local steel = Color3.fromRGB(205, 210, 220)
			local up = spot * CFrame.Angles(0, 0, math.rad(35)) * CFrame.new(0, 1.6, 0)
			part(town, "GoodsBlade", Vector3.new(0.7, 3.4, 0.3), up, steel, DECOR)
			part(
				town,
				"GoodsHilt",
				Vector3.new(1.8, 0.4, 0.5),
				up * CFrame.new(0, -1.6, 0),
				Color3.fromRGB(255, 190, 40),
				DECOR
			)
		elseif name == "Health" then
			for _, bar in { Vector3.new(2.4, 0.8, 0.8), Vector3.new(0.8, 2.4, 0.8) } do
				part(town, "GoodsPlus", bar, spot * CFrame.new(0, 1.7, 0), red, DECOR)
			end
		else
			for _, block in { { 0, 1.6, 1.6, 1, 0.8 }, { 0, 2.8, 0.9, 0.9, 0.9 } } do
				part(
					town,
					"GoodsClone",
					Vector3.new(block[3], block[4], block[5]),
					spot * CFrame.new(block[1], block[2] - 0.6, 0),
					CYAN,
					DECOR
				)
			end
		end
	end
end

local function eggHouse(town: Model, at: CFrame)
	drum(town, "HouseFoot", at * CFrame.new(0, 0.5, 0), 34, 1, Color3.fromRGB(98, 200, 80))
	-- an egg of drums: how wide each is, from the ground up
	for each, wide in { 20, 23.5, 25, 25, 23.6, 21, 17, 12 } do
		drum(
			town,
			"HouseShell",
			at * CFrame.new(0, 2.4 + (each - 1) * 3.2, 0),
			wide,
			3.2,
			TOWN_COLORS[(each - 1) % #TOWN_COLORS + 1]
		)
	end
	drum(town, "HouseTip", at * CFrame.new(0, 27.4, 0), 6, 2, WHITE)
	part(town, "HouseDoor", Vector3.new(8, 9, 2), at * CFrame.new(0, 5.2, -11.8), WHITE, nil)
	local light = part(
		town,
		"HouseLight",
		Vector3.new(6, 7.6, 0.4),
		at * CFrame.new(0, 4.8, -12.9),
		Color3.fromRGB(255, 236, 150),
		DECOR
	)
	light.Material = Enum.Material.Neon
	board(
		town,
		at * CFrame.new(0, 13, -13.4),
		Vector3.new(17, 4, 0.8),
		Color3.fromRGB(124, 64, 226),
		"EGG HOUSE"
	)
end

local function buildTown(parent: Instance)
	local middle, size = Land.townFrame(), Config.TownSize
	local town = Instance.new("Model")
	town.Name = "Town"
	local floor = drum(
		town,
		"Floor",
		middle * CFrame.new(0, -0.3, 0),
		size * 2,
		1,
		Color3.fromRGB(214, 206, 188)
	)
	floor.PivotOffset = floor.CFrame:ToObjectSpace(middle)
	town.PrimaryPart = floor
	CollectionService:AddTag(floor, "Floor")
	drum(town, "Kerb", middle * CFrame.new(0, -2.4, 0), size * 2 + 4, 4.8, STONE)
	-- a star of the player's blue in the middle, with a big clone on it
	drum(town, "Stage", middle * CFrame.new(0, 0.6, 0), 20, 1.4, Color3.fromRGB(0, 132, 232))
	drum(town, "Stage", middle * CFrame.new(0, 1.8, 0), 14, 1.2, WHITE)
	local blue, pale = Color3.fromRGB(0, 132, 232), Color3.fromRGB(110, 206, 255)
	local gold = Color3.fromRGB(255, 196, 40)
	for _, block in
		{
			{ "StatueLeg", -1.7, 5.4, 2.8, 6, 2.8, blue },
			{ "StatueLeg", 1.7, 5.4, 2.8, 6, 2.8, blue },
			{ "StatueBody", 0, 11.4, 6.2, 6, 3, pale },
			{ "StatueArm", -4.8, 11.2, 2.8, 6, 2.8, blue },
			{ "StatueArm", 4.8, 17, 2.8, 6, 2.8, blue },
			{ "StatueHead", 0, 16.3, 3.8, 3.6, 3.6, pale },
			{ "StatueCrown", 0, 18.6, 4.2, 1.2, 4, gold },
			{ "StatueSword", 4.8, 24.4, 0.9, 10, 1.8, WHITE },
			{ "StatueSword", 4.8, 20.2, 1.2, 1, 5.4, gold },
		} :: { any }
	do
		part(
			town,
			block[1],
			Vector3.new(block[4], block[5], block[6]),
			middle * CFrame.new(block[2], block[3], 0),
			block[7],
			nil
		)
	end
	for _, side in { -0.8, 0.8 } do
		part(
			town,
			"StatueEye",
			Vector3.new(0.5, 1, 0.2),
			middle * CFrame.new(side, 16.4, -1.85),
			INK,
			DECOR
		)
	end
	-- the shops stand left and right of the way through, turned a little to who comes from the east
	marketStall(town, middle * CFrame.new(-36, 0.2, 10) * CFrame.Angles(0, math.rad(-70), 0))
	eggHouse(town, middle * CFrame.new(36, 0.2, 14) * CFrame.Angles(0, math.rad(70), 0))
	for index = 0, 11 do
		local turn = CFrame.Angles(0, math.rad(index * 30 + 15), 0)
		local spot = middle * turn * CFrame.new(0, 0, -size + 4)
		local bed =
			part(town, "FlowerBox", Vector3.new(7, 1.6, 3), spot * CFrame.new(0, 1, 0), WOOD, nil)
		for flower = -1, 1 do
			part(
				town,
				"Flower",
				Vector3.new(1.4, 1.4, 1.4),
				bed.CFrame * CFrame.new(flower * 2.1, 1.4, 0),
				HOME_COLORS[(index * 3 + flower) % #HOME_COLORS + 1],
				DECOR
			)
		end
		if index % 3 == 1 then
			local pole = spot * CFrame.new(6.5, 0, 0)
			part(
				town,
				"LampPost",
				Vector3.new(0.9, 11, 0.9),
				pole * CFrame.new(0, 5.5, 0),
				INK,
				nil
			)
			local lamp = part(
				town,
				"Lamp",
				Vector3.new(2, 2, 2),
				pole * CFrame.new(0, 11.6, 0),
				Color3.fromRGB(255, 224, 130),
				DECOR
			)
			lamp.Material = Enum.Material.Neon
		end
	end
	town.Parent = parent
end

-- A camp's open front looks where Config.Places turns it.
local function campFrame(place: any): CFrame
	local at, turn = Rules.placeAt(place), math.rad(place.face)
	local toward = Vector3.new(math.sin(turn), 0, -math.cos(turn))
	return CFrame.lookAlong(at, -toward) -- the front is +Z, and a frame looks along -Z
end

function Valley.build()
	local old = workspace:FindFirstChild("Map")
	if old then
		old:Destroy()
	end
	local random = Random.new(7)
	local map = Instance.new("Folder")
	map.Name = "Map"
	local folders = {}
	for _, name in { "Ground", "Homes", "Camps", "Scenery" } do
		folders[name] = Instance.new("Folder")
		folders[name].Name = name
		folders[name].Parent = map
	end
	Land.build()
	crater(folders.Ground)
	for index, dock in Land.docks do
		local shore, tip = dock.at, dock.at + dock.way * Config.Dock
		local ends = { { shore.X, shore.Z }, { tip.X, tip.Z } }
		local made = bridge(folders.Ground, Config.Barriers[4], ends)
		made.Name = "Dock" .. index
		waySign(folders.Ground, Config.Barriers[4], ends)
		-- the bell that calls a boat; server/Boats puts its prompt there
		local foot = made:GetPivot().Position
		local post = CFrame.lookAlong(Vector3.new(tip.X, foot.Y + 0.5, tip.Z), dock.way)
			* CFrame.new(-11, 0, 7)
		part(made, "BellPost", Vector3.new(1.2, 8, 1.2), post * CFrame.new(0, 4, 0), WOOD_DARK, nil)
		part(
			made,
			"BellArm",
			Vector3.new(4.6, 0.8, 0.8),
			post * CFrame.new(1.8, 7.6, 0),
			WOOD_DARK,
			DECOR
		)
		part(
			made,
			"Bell",
			Vector3.new(2, 2.2, 2),
			post * CFrame.new(3.2, 6, 0),
			Color3.fromRGB(255, 196, 40),
			DECOR
		)
	end
	for _, barrier in Config.Barriers do
		for index, trail in if barrier.ocean then {} else barrier.trails do
			if barrier.kind == "water" then
				bridge(folders.Ground, barrier, trail)
			end
			-- a way over an isle has two bridges and needs one sign
			if not barrier.isles or index % 2 == 1 then
				waySign(folders.Ground, barrier, trail)
			end
		end
	end
	buildTown(map)
	for index in Config.Homes do
		home(folders.Homes, index, Land.homeFrame(index))
	end
	for index, place in Config.Places do
		camp(folders.Camps, index, place.level, campFrame(place), random, place.beast)
	end
	local placed, tries = 0, 0
	while placed < 3600 and tries < 60000 do
		tries += 1
		local x = random:NextNumber(-1, 1) * Config.Wide
		local z = random:NextNumber(-1, 1) * Config.Deep
		local y, used = Land.at(x, z)
		local slope = math.abs(Land.at(x + 5, z) - y) + math.abs(Land.at(x, z + 5) - y)
		-- woods and clearings rather than an even sprinkle
		local wood = math.noise(x / 130, 7.5, z / 130) + random:NextNumber(-0.35, 0.35)
		if
			used < 0.1
			and not Land.shore(x, z)
			and not Land.mountain(x, z)
			and slope < 6
			and (wood > -0.05 or Land.which(x, z) > 1)
		then
			placed += 1
			GROWS[Land.which(x, z)](
				folders.Scenery,
				Vector3.new(x, y - 0.6, z),
				random:NextNumber(1.1, 2.1),
				random
			)
		end
	end
	-- the border of the world, far out in the water
	for side = -1, 1, 2 do
		for _, wall in
			{
				{ side * Config.Wide, 0, 6, Config.Deep * 2 },
				{ 0, side * Config.Deep, Config.Wide * 2, 6 },
			}
		do
			for piece = -1.5, 1.5 do -- a part is at most 2048 long
				local long = Vector3.new(wall[3], 300, wall[4])
				local half = if wall[3] > 6
					then Vector3.new(0.25, 1, 1)
					else Vector3.new(1, 1, 0.25)
				local off = long
					* half
					* Vector3.new(if wall[3] > 6 then 1 else 0, 0, if wall[3] > 6 then 0 else 1)
					* piece
				local edge = part(
					folders.Ground,
					"Edge",
					long * half,
					CFrame.new(Vector3.new(wall[1], 100, wall[2]) + off),
					INK,
					{ Transparency = 1, CanQuery = false }
				)
				edge.CastShadow = false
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
