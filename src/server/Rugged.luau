--!strict
-- The rugged look (owner, 2026-12-28: "too toy like, more rugged, textured and detailed"). Gives
-- every surface of the map a real material and an earthy, uneven colour, roughs up the land's
-- colours and sets the light. The clean colour of a part is kept in its "Clean" attribute, so this
-- can run again and again and a new recipe starts from the same colours. Run from Studio by
--   node scripts/studio-sync.js --rugged
local Lighting = game:GetService("Lighting")
local Land = require(script.Parent.Land)

local Rugged = {}

local M = Enum.Material
-- by the name of a part
local SURFACE: { [string]: Enum.Material } = {
	Stake = M.Wood,
	Stem = M.Wood,
	Pole = M.Wood,
	Sign = M.Wood,
	SignPost = M.Wood,
	PassSign = M.WoodPlanks,
	Wall = M.Brick,
	Tooth = M.Brick,
	Tower = M.Cobblestone,
	Ledge = M.Rock,
	Slab = M.Rock,
	FireRing = M.Cobblestone,
	Roof = M.RoofShingles,
	Flag = M.Fabric,
	Tent = M.Fabric,
	Carpet = M.Carpet,
	Floor = M.Cobblestone,
	Rock = M.Rock,
	Factory = M.CorrodedMetal,
	Chimney = M.Brick,
	ChimneyTop = M.Concrete,
	DoorFrame = M.CorrodedMetal,
	Belt = M.DiamondPlate,
	Pod = M.DiamondPlate,
	Tray = M.DiamondPlate,
	Cactus = M.Grass,
	Flower = M.LeafyGrass,
	Pine = M.LeafyGrass,
	Crown = M.LeafyGrass,
	PineSnow = M.Snow,
	Spire = M.Basalt,
	CopyBody = M.Rock,
	CopyHead = M.Rock,
	CopyLegs = M.Rock,
}
-- the ground of a camp, by its level
local FLOOR = { M.Ground, M.Ground, M.Cobblestone, M.Cobblestone, M.Basalt }
-- the pieces of the Blender models, by what they stand for
local PIECE: { [string]: Enum.Material } = {
	wood = M.WoodPlanks,
	stone = M.Cobblestone,
	metal = M.CorrodedMetal,
	grass = M.LeafyGrass,
	plain = M.Concrete,
	team = M.Concrete,
}
local CLOTH = { Banner = true, Stores = true }
local ALONE = { [M.Neon] = true, [M.Glass] = true, [M.Ice] = true }

-- Less candy: paler, darker, and no two alike.
local function earthy(color: Color3, random: Random, uneven: number): Color3
	local h, s, v = color:ToHSV()
	local by = random:NextNumber(-uneven, uneven)
	return Color3.fromHSV(h, s * 0.72, math.clamp(v * (0.8 + by), 0, 1))
end

local function dressPart(part: BasePart, random: Random)
	if ALONE[part.Material] or part.Transparency >= 1 then
		return
	end
	local clean = part:GetAttribute("Clean") :: Color3?
	if not clean then
		clean = part.Color
		part:SetAttribute("Clean", clean)
	end
	local color = clean :: Color3
	if part:IsA("MeshPart") then -- its colours are painted on the mesh; this only shades them
		local model = part.Parent
		local surface = if part.Name ~= "wood"
				and model
				and CLOTH[model.Name]
				and part.Name ~= "metal"
			then M.Fabric
			else PIECE[part.Name]
		if surface then
			part.Material = surface
			part.Color = earthy(color, random, 0.05)
		end
		return
	end
	local surface = SURFACE[part.Name]
	if part.Name == "Ground" then
		local camp = part.Parent
		surface = FLOOR[(camp and camp:GetAttribute("Level") :: number?) or 1]
		if surface == M.Basalt then
			color = Color3.fromRGB(104, 92, 100)
		end
	end
	if surface then
		part.Material = surface
		part.Color = earthy(color, random, 0.08)
	end
end

function Rugged.apply(map: Instance): string
	local random = Random.new(7)
	local count = 0
	for _, part in map:GetDescendants() do
		if part:IsA("BasePart") then
			dressPart(part, random)
			count += 1
			if count % 2000 == 0 then
				task.wait()
			end
		end
	end
	Land.paint()
	Lighting.Ambient = Color3.fromRGB(96, 92, 98)
	Lighting.OutdoorAmbient = Color3.fromRGB(128, 124, 130)
	Lighting.Brightness = 2.7
	Lighting.ClockTime = 15.6 -- a lower sun shows every bump
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if air then
		air.Density, air.Haze, air.Glare, air.Offset = 0.32, 1.4, 0.2, 0
		air.Color, air.Decay = Color3.fromRGB(196, 202, 206), Color3.fromRGB(120, 112, 104)
	end
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if bloom then
		bloom.Intensity, bloom.Threshold = 0.3, 1.9
	end
	for _, tone in Lighting:GetChildren() do
		if tone:IsA("ColorCorrectionEffect") and tone.Name == "ColorCorrection" then
			tone.Saturation, tone.Contrast = -0.04, 0.12
			tone.TintColor = Color3.fromRGB(255, 249, 238)
		end
	end
	return `{count} surfaces`
end

return Rugged
