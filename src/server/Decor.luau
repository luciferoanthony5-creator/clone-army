--!strict
-- The light of the picture, and the sculpted docks over the plain ones. Run from Studio by
--   node scripts/studio-sync.js --light and --docks
local Lighting = game:GetService("Lighting")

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

local function effect(class: string, props: { [string]: any })
	local made = Lighting:FindFirstChildOfClass(class) or Instance.new(class)
	for key, value in props do
		(made :: any)[key] = value
	end
	made.Parent = Lighting
end

-- The glow and the colours of the whole picture.
function Decor.light()
	effect("BloomEffect", { Intensity = 0.45, Size = 24, Threshold = 1.6 })
	effect("ColorCorrectionEffect", {
		Saturation = 0.1,
		Contrast = 0.06,
		TintColor = Color3.fromRGB(255, 250, 240),
	})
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
