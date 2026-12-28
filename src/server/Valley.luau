--!strict
-- Builds the map: homes and camps scattered over one big island (the ground itself is Land.luau).
-- The result is saved in the place as workspace.Map and Terrain so it can be edited by hand in
-- Studio; the game only builds it when it is missing. Code finds things by the names and
-- attributes below, never by position:
--   Map.Homes.Home1..8      Pivot = middle of the home, open front toward -Z.  Machine, Stand_<Upgrade>, Bench1.., Gate
--   Map.Camps.Camp1..40     Attribute Level. Pivot = middle, open front toward +Z.  Pod (part the pod stands on), Sign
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

-- The mystery egg on its nest. Made when the server starts, so it is not part of the saved map.
-- Clients shake the model "Shell" (init.client.luau).
function Valley.egg(home: Model): Model
	local model = Instance.new("Model")
	model.Name = "Egg"
	local at = home:GetPivot() * CFrame.new(-12, 0.5, -23)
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
	model.Parent = home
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

function STYLES.CopyFactory(
	model: Model,
	middle: CFrame,
	radius: number,
	_level: number,
	_random: Random
)
	local wide, tall, deep = radius * 1.7, 18, 14
	local wallColor = Color3.fromRGB(116, 123, 144)
	local front = middle * CFrame.new(0, 0, -radius * 0.8) -- the building's front face
	local house = part(
		model,
		"Factory",
		Vector3.new(wide, tall, deep),
		front * CFrame.new(0, tall / 2, -deep / 2),
		wallColor,
		nil
	)
	for index = 1, 4 do -- saw-tooth roof
		local roof = Instance.new("WedgePart")
		roof.Name = "Roof"
		roof.Size = Vector3.new(deep, 6, wide / 4)
		roof.CFrame = front
			* CFrame.new((index - 2.5) * wide / 4, tall + 3, -deep / 2)
			* CFrame.Angles(0, math.pi / 2, 0)
		roof.Color = wallColor:Lerp(INK, 0.4)
		roof.Material = Enum.Material.SmoothPlastic
		roof.Anchored = true
		roof.Parent = model
	end
	for each = 0, 1 do
		local at = front * CFrame.new(-wide * 0.36 + each * 9, tall + 6, -deep * 0.7)
		drum(model, "Chimney", at, 4, 16, Color3.fromRGB(163, 74, 60))
		local top = drum(model, "ChimneyTop", at * CFrame.new(0, 8, 0), 4.8, 1.6, WHITE)
		local smoke = Instance.new("Smoke")
		smoke.Color = Color3.fromRGB(190, 150, 230)
		smoke.Size, smoke.RiseVelocity, smoke.Opacity = 3, 5, 0.35
		smoke.Parent = top
	end
	-- the main door, where the chasers come from
	part(model, "Door", Vector3.new(20, 11, 0.6), front * CFrame.new(0, 5.5, 0), INK, DECOR)
	part(model, "DoorFrame", Vector3.new(22, 1.2, 1.4), front * CFrame.new(0, 11.4, 0), PATH, DECOR)
	-- unfinished copies ride out on a belt
	local belt = front * CFrame.new(radius * 0.58, 0, 0)
	part(model, "BeltDoor", Vector3.new(9, 9, 0.6), belt * CFrame.new(0, 4.5, 0), INK, DECOR)
	part(model, "Belt", Vector3.new(7, 1.4, 20), belt * CFrame.new(0, 0.9, 9), INK, nil)
	local shade = Color3.fromRGB(70, 55, 100)
	for each = 0, 2 do
		local at = belt * CFrame.new(0, 1.6, 4 + each * 6)
		part(
			model,
			"CopyLegs",
			Vector3.new(2, 2, 1),
			at * CFrame.new(0, 1, 0),
			shade:Lerp(INK, 0.5),
			DECOR
		)
		part(model, "CopyBody", Vector3.new(4, 2, 1), at * CFrame.new(0, 3, 0), shade, DECOR)
		part(
			model,
			"CopyHead",
			Vector3.new(1.2, 1.2, 1.2),
			at * CFrame.new(0, 4.6, 0),
			shade,
			DECOR
		)
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Name"
	gui.Face = Enum.NormalId.Back -- +Z, toward the homes
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.Parent = house
	local words = Instance.new("TextLabel")
	words.Size, words.Position = UDim2.fromScale(0.7, 0.26), UDim2.fromScale(0.15, 0.06)
	words.BackgroundTransparency = 1
	words.Font = Enum.Font.FredokaOne
	words.TextScaled = true
	words.TextColor3 = Color3.fromRGB(255, 210, 63)
	words.Text = "COPY WORKS"
	words.Parent = gui
end

local function camp(parent: Instance, index: number, level: number, middle: CFrame, random: Random)
	local info = Config.Camps[level]
	local model = Instance.new("Model")
	model.Name = "Camp" .. index
	model:SetAttribute("Level", level)
	local radius = Rules.campRadius(level)
	local tint = ROW_GROUND[level]:Lerp(PATH, 0.55)
	local ground: Part
	if info.style == "WarCamp" then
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
	if info.style == "WarCamp" then
		drum(model, "Slab", middle * CFrame.new(0, -2.3, 0), radius * 2 + 2, 4.4, STONE)
	else
		local slab = Vector3.new(radius * 2 + 2, 4.4, radius * 2 + 2)
		part(model, "Slab", slab, middle * CFrame.new(0, -2.3, 0), STONE, nil)
	end
	STYLES[info.style](model, middle, radius, level, random)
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
		old:Destroy()
		camp(folder, number, level, at, Random.new(number))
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
			local leaf = part(
				parent,
				"Crown",
				Vector3.new(wide, wide, wide),
				CFrame.new(at + Vector3.new(blob[1], blob[2], blob[3]) * scale),
				tint,
				DECOR
			)
			leaf.Shape = Enum.PartType.Ball
			leaf.Material = Enum.Material.LeafyGrass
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
}

-- A sign beside each pass, so players know what waits behind it.
local function passSign(parent: Instance, wall: number, pass: number)
	local at = Land.pass(wall, pass)
	local loop = Config.Walls[wall]
	local out = Vector3.new(at.X - loop.x, 0, at.Z - loop.z).Unit
	local spot = at + out * 44 + Vector3.new(-out.Z, 0, out.X) * 19
	local y = Land.at(spot.X, spot.Z)
	local inside = at - out * 45
	local behind = Land.which(inside.X, inside.Z)
	local foot = CFrame.lookAlong(Vector3.new(spot.X, y, spot.Z), out)
	local level = if wall == 1 then behind else wall + 2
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
	local board =
		part(parent, "PassSign", Vector3.new(16, 6, 0.8), foot * CFrame.new(0, 10, 0), WOOD, nil)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.Parent = board
	local words = Instance.new("TextLabel")
	words.Size, words.Position = UDim2.fromScale(0.92, 0.84), UDim2.fromScale(0.04, 0.08)
	words.BackgroundTransparency = 1
	words.Font = Enum.Font.FredokaOne
	words.TextScaled = true
	words.TextColor3 = WHITE
	words.Text = `LEVEL {level}\n{Config.Lands[behind].name}`
	words.Parent = gui
end

-- Lava pools and smoke round the boss's floor.
local function crater(parent: Instance)
	for index = 0, 8 do
		local angle = index * 40 + 5
		local at = Rules.onLoop(Config.Walls[3], angle, -52)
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
	for wall, info in Config.Walls do
		for pass in info.passes do
			passSign(folders.Ground, wall, pass)
		end
	end
	for index in Config.Homes do
		local at = Land.point("H" .. index)
		home(folders.Homes, index, CFrame.lookAt(at, Vector3.new(0, at.Y, 0)))
	end
	for index, place in Config.Places do
		camp(folders.Camps, index, place.level, campFrame(place), random)
	end
	local placed, tries = 0, 0
	while placed < 2200 and tries < 26000 do
		tries += 1
		local x = random:NextNumber(-1, 1) * Config.Reach
		local z = random:NextNumber(-1, 1) * Config.Reach
		local y, used = Land.at(x, z)
		local slope = math.abs(Land.at(x + 5, z) - y) + math.abs(Land.at(x, z + 5) - y)
		-- woods and clearings rather than an even sprinkle
		local wood = math.noise(x / 130, 7.5, z / 130) + random:NextNumber(-0.35, 0.35)
		if used < 0.1 and y > 1.5 and slope < 6 and (wood > -0.05 or Land.which(x, z) > 1) then
			placed += 1
			GROWS[Land.which(x, z)](
				folders.Scenery,
				Vector3.new(x, y - 0.6, z),
				random:NextNumber(1.1, 2.1),
				random
			)
		end
	end
	-- nobody swims off the map
	for piece = 0, 89 do
		local at = Rules.onLoop(Config.Coast, piece * 4, 85)
		local next = Rules.onLoop(Config.Coast, piece * 4 + 4, 85)
		local up = Vector3.new(0, 100, 0)
		local wall = part(
			folders.Ground,
			"Edge",
			Vector3.new(6, 300, (next - at).Magnitude + 12),
			CFrame.lookAt((at + next) / 2 + up, next + up),
			INK,
			{ Transparency = 1, CanQuery = false }
		)
		wall.CastShadow = false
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
