--!strict
-- Dresses the homes in the Blender models of art/export.py. The plain parts of the map stay where
-- they are and become see-through: they still carry the labels, prompts and collisions, and the
-- models stand exactly on them, so moving a part in Studio and dressing again moves its model.
-- Everything added to a home is in its "Look" model, which each run replaces. Run from Studio by
--   node scripts/studio-sync.js --dress
-- Models: ServerStorage.HomeModels, put there by scripts/import-models.js.
local Lighting = game:GetService("Lighting")
local ServerStorage = game:GetService("ServerStorage")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Land = require(script.Parent.Land)

local Decor = {}

local MATERIAL = {
	plain = Enum.Material.SmoothPlastic,
	team = Enum.Material.SmoothPlastic,
	wood = Enum.Material.Wood,
	stone = Enum.Material.Slate,
	metal = Enum.Material.Metal,
	grass = Enum.Material.Grass,
	neon = Enum.Material.Neon,
	glass = Enum.Material.SmoothPlastic, -- Glass would hide the bubbles behind it
}
local HIDDEN = { "WallTop", "TowerTop", "StandTop", "Start" } -- the models have their own
local WARM = Color3.fromRGB(255, 196, 120)
local GOLD = Color3.fromRGB(242, 193, 78)

local models: Instance? = nil

-- Puts a model with its foot at `at`, facing the way `at` looks.
local function place(parent: Instance, name: string, at: CFrame, scale: number, team: Color3?)
	local source = (models :: Instance):FindFirstChild(name) :: Model
	local copy = source:Clone()
	copy:ScaleTo(scale)
	copy:PivotTo(at)
	for _, piece in copy:GetChildren() do
		if piece.Name == "team" and team then
			(piece :: MeshPart).Color = team
		end
	end
	copy.Parent = parent
	return copy
end

-- A part that keeps its job but is not seen.
local function hide(part: Instance?)
	if part and part:IsA("BasePart") then
		part.Transparency = 1
		part.CastShadow = false
	end
end

local function slab(parent: Instance, name: string, size: Vector3, at: CFrame, color: Color3)
	local made = Instance.new("Part")
	made.Name = name
	made.Size = size
	made.CFrame = at
	made.Color = color
	made.Material = Enum.Material.Fabric
	made.Anchored = true
	made.CanCollide, made.CanQuery, made.CanTouch = false, false, false
	made.Parent = parent
end

local function lamp(look: Instance, at: CFrame)
	place(look, "Lantern", at, 1.05)
	local spot = Instance.new("Attachment")
	spot.Name = "Glow"
	spot.Parent = (look.Parent :: Model).PrimaryPart
	spot.WorldPosition = (at * CFrame.new(0, 5.2, -1.1)).Position
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = WARM, 14, 1.2
	light.Shadows = false
	light.Parent = spot
end

local function dressHome(home: Model, seed: number)
	local floor = home.PrimaryPart :: BasePart
	for _, old in { home:FindFirstChild("Look") :: Instance? } do
		old:Destroy()
	end
	for _, spot in floor:GetChildren() do
		if spot.Name == "Glow" then
			spot:Destroy()
		end
	end
	local random = Random.new(seed)
	local color = (home:FindFirstChild("Gate") :: BasePart).Color
	local look = Instance.new("Model")
	look.Name = "Look"
	look.Parent = home
	local ground = floor.CFrame * CFrame.new(0, floor.Size.Y / 2, 0) -- the home's own frame

	for _, part in home:GetChildren() do
		if not part:IsA("BasePart") then
			continue
		end
		local foot = part.CFrame * CFrame.new(0, -part.Size.Y / 2, 0)
		if string.match(part.Name, "^Stand_") then
			hide(part)
			place(
				look,
				string.sub(part.Name, 7),
				foot * CFrame.Angles(0, math.rad(-65), 0),
				1,
				color
			)
			local label = part:FindFirstChildOfClass("BillboardGui")
			if label then
				label.StudsOffsetWorldSpace = Vector3.new(0, 8.4, 0)
			end
		elseif string.match(part.Name, "^Bench%d") then
			hide(part)
			-- the worker stands on its -X side
			place(look, "Bench", foot * CFrame.Angles(0, math.rad(90), 0), 0.62, color)
		elseif part.Name == "Tower" then
			hide(part)
			place(look, "Tower", foot, 1.4, color)
		elseif part.Name == "Wall" then
			hide(part)
			-- blocks side by side, with the ivy side turned into the home
			local along = part.Size.X > part.Size.Z
			local long = math.max(part.Size.X, part.Size.Z)
			local count = math.round(long / 9.5)
			local inward = part.CFrame:PointToObjectSpace(ground.Position)
			inward = if along
				then Vector3.new(0, 0, math.sign(inward.Z))
				else Vector3.new(math.sign(inward.X), 0, 0)
			for each = 1, count do
				local offset = (each - 0.5) * long / count - long / 2
				local at = (if along then Vector3.xAxis else Vector3.zAxis) * offset
				place(look, "Wall", foot * CFrame.lookAlong(at, inward), long / count / 8.46, color)
			end
		elseif table.find(HIDDEN, part.Name) then
			hide(part)
		end
	end

	floor.Material = Enum.Material.Pavement
	floor.Color = Color3.fromRGB(214, 203, 178)

	local machine = home:FindFirstChild("Machine") :: Model
	local base = machine:FindFirstChild("Base") :: BasePart
	for _, part in machine:GetChildren() do
		if part.Name ~= "Tray" and part.Name ~= "TrayLight" then
			hide(part)
		end
	end
	local price = (machine:FindFirstChild("Tray") :: BasePart):FindFirstChildOfClass("BillboardGui")
	if price then -- low enough to stay clear of the goal card at the top of the screen
		price.StudsOffsetWorldSpace = Vector3.new(0, 10, 0)
		price.Size = UDim2.fromScale(11, 2.3)
	end
	local under = ground:PointToObjectSpace(base.Position)
	place(look, "Tube", ground * CFrame.new(under.X, 0, under.Z), 1.3)

	-- a carpet from the gate to the machine's step
	local tray = machine:FindFirstChild("Tray") :: BasePart
	local from = -floor.Size.Z / 2 + 3
	local to = ground:PointToObjectSpace(tray.Position).Z - tray.Size.Z / 2
	local middle = ground * CFrame.new(0, 0.05, (from + to) / 2)
	slab(look, "CarpetEdge", Vector3.new(9.4, 0.12, to - from), middle, GOLD)
	slab(
		look,
		"Carpet",
		Vector3.new(8.2, 0.2, to - from),
		middle,
		color:Lerp(Color3.new(0.35, 0.05, 0.1), 0.3)
	)

	local back = floor.Size.Z / 2
	for _, side in { -1, 1 } do
		for _, z in { -14, 6 } do
			lamp(
				look,
				ground * CFrame.new(side * 7, 0, z) * CFrame.Angles(0, side * math.rad(60), 0)
			)
		end
		place(look, "Banner", ground * CFrame.new(side * 14.5, 1.4, back - 1.7), 1.15, color)
		place(look, "Stores", ground * CFrame.new(side * 13.5, 0, back - 7), 1.1)
		for _, spot in { { 20, 3.4 }, { 26, 4.4 }, { 8.5, 3 } } do
			place(
				look,
				"Bush",
				ground
					* CFrame.new(side * spot[1], 0, back - spot[2])
					* CFrame.Angles(0, random:NextNumber(-0.5, 0.5), 0),
				random:NextNumber(0.9, 1.3)
			)
		end
	end
	for each = -2, 2 do -- a wood behind the back wall
		local spot = ground
			* CFrame.new(each * 15 + random:NextNumber(-3, 3), 0, back + random:NextNumber(12, 30))
		local y = Land.at(spot.X, spot.Z)
		place(
			look,
			"Tree",
			CFrame.new(spot.X, y - 0.4, spot.Z) * CFrame.Angles(0, random:NextNumber(0, 6), 0),
			random:NextNumber(1.4, 1.9)
		)
	end
end

local function effect(class: string, props: { [string]: any })
	local made = Lighting:FindFirstChildOfClass(class) or Instance.new(class)
	for key, value in props do
		(made :: any)[key] = value
	end
	made.Parent = Lighting
end

-- Returns false when the models are not in the place.
function Decor.dress(map: Instance): boolean
	models = ServerStorage:FindFirstChild("HomeModels")
	if not models then
		return false
	end
	for _, name in { "Army", "Work", "Training", "Sword", "Bench", "Tower", "Wall", "Tube" } do
		assert((models :: Instance):FindFirstChild(name), "HomeModels lacks " .. name)
	end
	for index = 1, #Config.Homes do
		dressHome((map :: any).Homes["Home" .. index], index)
	end
	-- the trees among the camps: a trunk keeps its collision, the model replaces what is seen
	local scenery = (map :: any).Scenery :: Instance
	local old = scenery:FindFirstChild("Trees")
	if old then
		old:Destroy()
	end
	local trees = Instance.new("Model")
	trees.Name = "Trees"
	trees.Parent = scenery
	for index, part in scenery:GetChildren() do
		if part:IsA("BasePart") and part.Name == "Trunk" then
			hide(part)
			local foot = part.Position - Vector3.new(0, part.Size.Y / 2 + 0.2, 0)
			place(
				trees,
				"Tree",
				CFrame.new(foot) * CFrame.Angles(0, index * 2.4, 0),
				part.Size.X / 1.6 * 1.25
			)
		elseif part.Name == "Leaves" then
			part:Destroy() -- hundreds of parts nobody would see
		end
	end
	effect("BloomEffect", { Intensity = 0.45, Size = 24, Threshold = 1.6 })
	effect("ColorCorrectionEffect", {
		Saturation = 0.1,
		Contrast = 0.06,
		TintColor = Color3.fromRGB(255, 250, 240),
	})
	return true
end

-- Puts the sculpted dock (art/models/boats.py) over the plain ones. The plain parts stay, unseen:
-- they carry the players, and the bell holds the prompt. Can be done again at any time.
function Decor.docks(map: Instance): number
	local all = game:GetService("ReplicatedStorage"):FindFirstChild("PeopleModels")
	local look = all and all:FindFirstChild("dock") :: MeshPart?
	assert(look, "no dock model: run scripts/import-people.js first")
	local count = 0
	for _, made in (map :: any).Ground:GetChildren() do
		if string.match(made.Name, "^Dock%d+$") then
			local deck = made:FindFirstChild("Deck") :: BasePart
			for _, each in made:GetDescendants() do
				if each.Name == "Look" then
					each:Destroy()
				elseif each:IsA("BasePart") then
					each.Transparency, each.CastShadow = 1, false
				end
			end
			local copy = look:Clone()
			copy.Name = "Look"
			-- the walkway is the top of the deck; the mesh looks to +Z, a dock's tip to -Z
			copy.CFrame = deck.CFrame
				* CFrame.new(0, deck.Size.Y / 2, 0)
				* CFrame.new(copy:GetAttribute("Middle") :: Vector3)
				* CFrame.Angles(0, math.pi, 0)
			copy.Parent = made
			count += 1
		end
	end
	return count
end

-- Turns a freshly imported FBX into HomeModels: one model for each design, a piece for each
-- material. `manifest` is art/export/home.json: sizes and middles in studs.
function Decor.assemble(import: Instance, manifest: any, name: string, parent: Instance): string
	local folder = Instance.new("Folder")
	folder.Name = name
	local problems, built = {}, 0
	local missing = table.clone(manifest)
	for _, mesh in import:GetDescendants() do
		if not mesh:IsA("MeshPart") then
			continue
		end
		local info = manifest[mesh.Name]
		if not info then
			table.insert(problems, "unknown mesh " .. mesh.Name)
			continue
		end
		missing[mesh.Name] = nil
		local model = folder:FindFirstChild(info.model)
		if not model then
			model = Instance.new("Model")
			model.Name = info.model;
			(model :: Model).WorldPivot = CFrame.identity
			model.Parent = folder
		end
		local size = Vector3.new(table.unpack(info.size))
		if (mesh.Size.Unit - size.Unit).Magnitude > 0.03 then
			table.insert(problems, `{mesh.Name}: shape {mesh.Size}, wanted {size}`)
		end
		local piece = mesh:Clone()
		piece:ClearAllChildren()
		piece.Name = info.kind
		piece.Size = size
		-- Blender's front is -Y, which the export turns to +Z. A half turn makes it face -Z, the
		-- way a CFrame looks; the importer has already turned the mesh itself.
		piece.CFrame = CFrame.new(-info.center[1], info.center[2], -info.center[3])
		piece.Material = (MATERIAL :: any)[info.kind]
		piece.Color = Color3.new(1, 1, 1)
		piece.Transparency = if info.kind == "glass" then 0.72 else 0
		piece.Anchored = true
		piece.CanCollide, piece.CanQuery, piece.CanTouch = false, false, false
		piece.CastShadow = info.kind ~= "glass" and info.kind ~= "neon"
		piece.CollisionFidelity = Enum.CollisionFidelity.Box
		piece.Parent = model
		built += 1
	end
	for lost in missing do
		table.insert(problems, "missing " .. lost)
	end
	if #problems == 0 then
		local old = parent:FindFirstChild(name)
		if old then
			old:Destroy()
		end
		folder.Parent = parent
	end
	return `{built} pieces, {#problems} problems: ` .. table.concat(problems, " | ")
end

return Decor
