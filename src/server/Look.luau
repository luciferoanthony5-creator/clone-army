--!strict
-- The look of the map (GAME_DESIGN.md, "Look"): crisp blocks in classic Roblox colours, without
-- grain or dirt. Only metal, glass, ice and glowing things have a surface of their own. A part's
-- first colour is kept in its "Clean" attribute, so this can run again and again and a new recipe
-- starts from the same colours. Run from Studio by
--   node scripts/studio-sync.js --look
local Lighting = game:GetService("Lighting")
local Land = require(script.Parent.Land)

local Look = {}

local M = Enum.Material
-- by the name of a part; everything else is smooth
local SHINY = {
	Factory = true,
	DoorFrame = true,
	Belt = true,
	Pod = true,
	Tray = true,
	metal = true, -- a piece of a Blender model
}
local ALONE = { [M.Neon] = true, [M.Glass] = true, [M.Ice] = true }

-- Halfway to the nearest colour of Roblox's own list, so neighbours may still differ a little.
local function classic(color: Color3): Color3
	local h, s, v = color:ToHSV()
	local fresh = Color3.fromHSV(h, math.min(1, s * 1.15), v)
	return fresh:Lerp(BrickColor.new(fresh).Color, 0.5)
end

local function dressPart(part: BasePart)
	if ALONE[part.Material] or part.Transparency >= 1 or part.Name == "Look" then
		return
	end
	local clean = part:GetAttribute("Clean") :: Color3?
	if not clean then
		clean = part.Color
		part:SetAttribute("Clean", clean)
	end
	part.Material = if SHINY[part.Name] then M.Metal else M.SmoothPlastic
	-- the colours of a MeshPart are painted on the mesh; its own colour would only shade them
	part.Color = if part:IsA("MeshPart") then clean :: Color3 else classic(clean :: Color3)
end

function Look.apply(map: Instance): string
	local count = 0
	for _, part in map:GetDescendants() do
		if part:IsA("BasePart") then
			dressPart(part)
			count += 1
			if count % 2000 == 0 then
				task.wait()
			end
		end
	end
	Land.paint()
	Lighting.Ambient = Color3.fromRGB(104, 108, 120)
	Lighting.OutdoorAmbient = Color3.fromRGB(134, 138, 150)
	Lighting.Brightness = 2.6
	Lighting.ClockTime = 14.2
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if air then
		air.Density, air.Haze, air.Glare, air.Offset = 0.26, 0.8, 0, 0
		air.Color, air.Decay = Color3.fromRGB(200, 222, 245), Color3.fromRGB(120, 150, 190)
	end
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if bloom then
		bloom.Intensity, bloom.Threshold = 0.35, 1.8
	end
	for _, tone in Lighting:GetChildren() do
		if tone:IsA("ColorCorrectionEffect") and tone.Name == "ColorCorrection" then
			tone.Saturation, tone.Contrast = 0.08, 0.08
			tone.TintColor = Color3.fromRGB(255, 253, 248)
		end
	end
	return `{count} surfaces`
end

return Look
