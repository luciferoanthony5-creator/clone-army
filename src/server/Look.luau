--!strict
-- The look of the map (GAME_DESIGN.md, "Look"): crisp blocks in classic Roblox colours, without
-- grain or dirt. Only metal, glass, ice and glowing things have a surface of their own. A part's
-- first colour is kept in its "Clean" attribute, so this can run again and again and a new recipe
-- starts from the same colours. Run from Studio by
--   node scripts/studio-sync.js --look
local Lighting = game:GetService("Lighting")
local Land = require(script.Parent.Land)

local Look = {}

-- Which of the recipes below the map wears.
Look.Now = "Bright"

local M, rgb = Enum.Material, Color3.fromRGB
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

-- One whole look: light, air, ground and how strong the colours of the built parts are.
-- sat, val: times the saturation and brightness of a part's first colour. plants: shades the trees, whose colours are
-- painted on the model. cover: how much of the sky has clouds. ground: what is not named keeps the colour in Land.
type Recipe = {
	sat: number,
	val: number,
	plants: Color3?,
	ground: { [Enum.Material]: Color3 }?,
	water: Color3?,
	light: { [string]: any },
	air: { [string]: any },
	bloom: { [string]: any },
	tone: { [string]: any },
	cover: number?,
	clouds: Color3?,
}

Look.Recipes = {
	-- as it was from 2026-12-29 on
	Bright = {
		sat = 1.15,
		val = 1,
		light = {
			Ambient = rgb(104, 108, 120),
			OutdoorAmbient = rgb(134, 138, 150),
			Brightness = 2.6,
			ClockTime = 14.2,
			EnvironmentDiffuseScale = 1,
			ShadowSoftness = 0.2,
		},
		air = {
			Density = 0.26,
			Haze = 0.8,
			Color = rgb(200, 222, 245),
			Decay = rgb(120, 150, 190),
		},
		bloom = { Intensity = 0.35, Threshold = 1.8 },
		tone = { Saturation = 0.08, Contrast = 0.08, TintColor = rgb(255, 253, 248) },
	},
	-- a clear afternoon over dull earth: the few strong colours are the players, the banners and the sky
	Calm = {
		sat = 0.85,
		val = 0.88,
		plants = rgb(206, 204, 196),
		ground = {
			[M.Grass] = rgb(122, 150, 80),
			[M.LeafyGrass] = rgb(178, 116, 72),
			[M.Sand] = rgb(214, 190, 146),
			[M.Sandstone] = rgb(184, 122, 88),
			[M.Basalt] = rgb(80, 74, 82),
			[M.Snow] = rgb(212, 219, 230),
			[M.Glacier] = rgb(128, 158, 188),
			[M.Ground] = rgb(178, 154, 120),
			[M.Rock] = rgb(146, 144, 146),
		},
		water = rgb(34, 104, 164),
		light = {
			Ambient = rgb(118, 114, 112),
			OutdoorAmbient = rgb(140, 136, 132),
			Brightness = 2.3,
			ClockTime = 14.7,
			EnvironmentDiffuseScale = 0.35,
			ShadowSoftness = 0.45,
		},
		air = {
			Density = 0.24,
			Haze = 0.6,
			Color = rgb(190, 208, 228),
			Decay = rgb(110, 130, 160),
		},
		bloom = { Intensity = 0.25, Threshold = 2 },
		tone = { Saturation = -0.04, Contrast = 0.06, TintColor = rgb(255, 251, 244) },
		cover = 0.55,
		clouds = rgb(255, 255, 255),
	},
	-- late gold light on brown and olive: the gold and dark red of the screen, in the world
	Gold = {
		sat = 0.92,
		val = 0.86,
		plants = rgb(224, 198, 168),
		ground = {
			[M.Grass] = rgb(158, 154, 74),
			[M.LeafyGrass] = rgb(196, 102, 56),
			[M.Sand] = rgb(232, 190, 126),
			[M.Sandstone] = rgb(196, 110, 72),
			[M.Basalt] = rgb(86, 68, 72),
			[M.Snow] = rgb(226, 216, 210),
			[M.Glacier] = rgb(140, 150, 176),
			[M.Ground] = rgb(188, 148, 102),
			[M.Rock] = rgb(156, 138, 130),
		},
		water = rgb(48, 92, 128),
		light = {
			Ambient = rgb(132, 108, 92),
			OutdoorAmbient = rgb(152, 124, 104),
			Brightness = 2.6,
			ClockTime = 15.8,
			EnvironmentDiffuseScale = 0.2,
			ShadowSoftness = 0.45,
		},
		air = {
			Density = 0.34,
			Haze = 1.8,
			Color = rgb(238, 208, 170),
			Decay = rgb(150, 100, 84),
		},
		bloom = { Intensity = 0.35, Threshold = 1.8 },
		tone = { Saturation = 0, Contrast = 0.08, TintColor = rgb(255, 232, 202) },
		cover = 0.5,
		clouds = rgb(255, 226, 196),
	},
	-- after sunset: wine red and slate, where lamps, lava and every attack glow
	Dusk = {
		sat = 0.9,
		val = 0.8,
		plants = rgb(188, 180, 196),
		ground = {
			[M.Grass] = rgb(108, 132, 92),
			[M.LeafyGrass] = rgb(176, 88, 70),
			[M.Sand] = rgb(206, 174, 150),
			[M.Sandstone] = rgb(172, 102, 88),
			[M.Basalt] = rgb(78, 64, 80),
			[M.Snow] = rgb(196, 198, 218),
			[M.Glacier] = rgb(112, 130, 172),
			[M.Ground] = rgb(164, 130, 118),
			[M.Rock] = rgb(138, 126, 142),
		},
		water = rgb(40, 66, 112),
		light = {
			Ambient = rgb(126, 102, 122),
			OutdoorAmbient = rgb(142, 114, 136),
			Brightness = 2,
			ClockTime = 16.7,
			EnvironmentDiffuseScale = 0.5,
			ShadowSoftness = 0.6,
		},
		air = {
			Density = 0.32,
			Haze = 1.6,
			Color = rgb(206, 160, 168),
			Decay = rgb(104, 72, 104),
		},
		bloom = { Intensity = 0.5, Threshold = 1.5 },
		tone = { Saturation = 0.02, Contrast = 0.1, TintColor = rgb(255, 238, 236) },
		cover = 0.6,
		clouds = rgb(226, 176, 184),
	},
} :: { [string]: Recipe }

-- Halfway to the nearest colour of Roblox's own list, so neighbours may still differ a little.
local function classic(color: Color3, recipe: Recipe): Color3
	local h, s, v = color:ToHSV()
	local fresh = Color3.fromHSV(h, math.min(1, s * 1.15), v)
	h, s, v = fresh:Lerp(BrickColor.new(fresh).Color, 0.5):ToHSV()
	return Color3.fromHSV(h, math.min(1, s * recipe.sat / 1.15), math.min(1, v * recipe.val))
end

local function dressPart(part: BasePart, recipe: Recipe)
	local mesh = part:IsA("MeshPart")
	if part.Name == "Look" and mesh and part.Parent and part.Parent.Name == "Scenery" then
		part.Color = recipe.plants or Color3.new(1, 1, 1) -- the painted colours times this one
		return
	end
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
	part.Color = if mesh then clean :: Color3 else classic(clean :: Color3, recipe)
end

local function set(on: Instance?, values: { [string]: any })
	if on then
		for key, value in values do
			(on :: any)[key] = value
		end
	end
end

-- `name`: one of the recipes, to try it out; otherwise the one that is chosen.
function Look.apply(map: Instance, name: string?): string
	local recipe = Look.Recipes[name or Look.Now]
	local count = 0
	for _, part in map:GetDescendants() do
		if part:IsA("BasePart") then
			dressPart(part, recipe)
			count += 1
			if count % 2000 == 0 then
				task.wait()
			end
		end
	end
	Land.paint(recipe.ground, recipe.water)
	set(Lighting, recipe.light)
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	set(air, recipe.air)
	set(air, { Glare = 0, Offset = 0 })
	set(Lighting:FindFirstChildOfClass("BloomEffect"), recipe.bloom)
	for _, tone in Lighting:GetChildren() do
		if tone:IsA("ColorCorrectionEffect") and tone.Name == "ColorCorrection" then
			set(tone, recipe.tone)
		end
	end
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if recipe.cover then
		clouds = clouds or Instance.new("Clouds")
		set(clouds, { Cover = recipe.cover, Density = 0.55, Color = recipe.clouds })
		clouds.Parent = workspace.Terrain
	elseif clouds then
		clouds:Destroy()
	end
	return `{count} surfaces`
end

return Look
