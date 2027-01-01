--!strict
-- What the players' attacks look like: the plain hit, each move, and the finishing moves, which
-- are little films. The server decides what is hit and when (server/Fight.luau, Powers.ultTime);
-- this only draws. Everyone near sees the effects, only the one who does it gets the camera.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Ground = require(ReplicatedStorage.Shared.Ground)
local Gear = require(ReplicatedStorage.Shared.Gear)
local Powers = require(ReplicatedStorage.Shared.Powers)
local Body = require(script.Parent.Body)
local Impact = require(script.Parent.Impact)
local Sounds = require(script.Parent.Sounds)
local Units = require(script.Parent.Units)
local Vfx = require(script.Parent.Vfx)

local Show = {}
-- Set by the main script.
Show.shake = function(_amount: number) end
Show.film = function(_on: boolean) end -- hides the screens during a film
Show.shout = function(_words: string, _color: Color3, _icon: string) end

local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.yAxis
local LAND = Powers.Ult.windup
local WIDE = Powers.Ult.radius

local during = Vfx.during

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function near(at: Vector3, within: number): boolean
	return (workspace.CurrentCamera.CFrame.Position - at).Magnitude < within
end

-- The sky -------------------------------------------------------------------------------------
-- During a film the world behind the fight is one glowing two-colour sky and the ground takes its
-- light, so nothing competes with the hero. Only on the screen of the one who does the move.

type Pair = { Color3 } -- top, bottom
local BACK = 150 -- studs from the camera

local mood = Instance.new("ColorCorrectionEffect")
mood.Name = "FilmMood"
mood.Parent = Lighting

local wall = Vfx.plain("Part", Vector3.new(700, 300, 1), WHITE)
wall.Name = "FilmSky"
wall.CastShadow = false
local paint = Instance.new("UIGradient")
paint.Rotation = 90
local sheet = Instance.new("Frame")
do
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.LightInfluence = 0
	gui.CanvasSize = Vector2.new(512, 256)
	gui.Parent = wall
	sheet.Size = UDim2.fromScale(1, 1)
	sheet.BorderSizePixel = 0
	sheet.BackgroundColor3 = WHITE
	sheet.Parent = gui
	paint.Parent = sheet
end

-- seen: how much of it there is; the world melts into it and comes back.
local daylight = { Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient }
local function paintSky(from: Pair, to: Pair, share: number, seen: number)
	local top, low = from[1]:Lerp(to[1], share), from[2]:Lerp(to[2], share)
	paint.Color = ColorSequence.new(top, low)
	local light = top:Lerp(low, 0.5):Lerp(WHITE, 0.15)
	Lighting.Ambient = daylight.Ambient:Lerp(light, seen)
	Lighting.OutdoorAmbient = daylight.OutdoorAmbient:Lerp(light, seen)
	wall.Transparency, sheet.BackgroundTransparency = 1 - seen, 1 - seen
	wall.Color = light -- seen for a moment, until the picture on it is drawn
end

-- The hit: a blink of negative colours, a flash, and back. Once, and not at all for players who
-- have asked their device for less motion.
local function freeze()
	if GuiService.ReducedMotionEnabled then
		return
	end
	mood.Saturation, mood.Contrast = -1, -2.1
	task.delay(0.09, function()
		mood.Saturation, mood.Contrast, mood.Brightness = 0.15, 0.15, 0.3
		local plain = { Brightness = 0, Contrast = 0, Saturation = 0 }
		TweenService:Create(mood, TweenInfo.new(0.45), plain):Play()
	end)
end

Show.freeze = freeze

-- The camera ----------------------------------------------------------------------------------

type Shot = { till: number, from: CFrame, to: CFrame, view: number? }
local filming = 0
local finish: (() -> ())? = nil -- ends the film that is running

-- Never in the ground; away from the scene never in the tall grass either.
local function above(at: CFrame, scene: Vector3): CFrame
	local far = ((at.Position - scene) * Vector3.new(1, 0, 1)).Magnitude
	local low = Ground.at(at.X, at.Z) + 3 + 11 * math.clamp((far - 28) / 14, 0, 1)
	return if at.Y < low then at + UP * (low - at.Y) else at
end

-- Trees and bushes round the scene step aside, on this screen only. Returns how to put them back.
local function clearView(at: Vector3, reach: number): () -> ()
	local gone: { BasePart } = {}
	local map = workspace:FindFirstChild("Map")
	local scenery = map and map:FindFirstChild("Scenery")
	local function hide(part: Instance)
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = 1
			table.insert(gone, part)
		end
	end
	local function look(list: { Instance })
		for _, each in list do
			if each:IsA("BasePart") then
				if ((each.Position - at) * Vector3.new(1, 0, 1)).Magnitude < reach then
					hide(each)
				end
			elseif each:IsA("Model") then
				if ((each:GetPivot().Position - at) * Vector3.new(1, 0, 1)).Magnitude < reach then
					for _, part in each:GetChildren() do
						hide(part)
					end
				end
			end
		end
	end
	if scenery then
		look(scenery:GetChildren())
	end
	-- walls and tents too: for this moment there is only him and them, on open ground
	local signs: { BillboardGui } = {}
	for _, kind in { "Camps", "Homes" } do
		local places = map and map:FindFirstChild(kind)
		for _, place in if places then places:GetChildren() else {} do
			local spot = place:GetAttribute("At")
			if typeof(spot) == "CFrame" and (spot.Position - at).Magnitude < 220 then
				for _, each in place:GetDescendants() do
					if each:IsA("BillboardGui") and each.Enabled then
						each.Enabled = false
						table.insert(signs, each)
					elseif
						not CollectionService:HasTag(each, "Floor")
						and each.Name ~= "Ground"
						and each.Name ~= "Slab"
					then
						hide(each)
					end
				end
			end
		end
	end
	Units.hideClones = true
	return function()
		Units.hideClones = false
		for _, sign in signs do
			sign.Enabled = true
		end
		for _, part in gone do
			part.LocalTransparencyModifier = 0
		end
	end
end

-- A white line round someone, and light on them, so they stand out from the sky.
local function shine(who: Model, seconds: number)
	local line = Instance.new("Highlight")
	line.FillTransparency = 1
	line.OutlineColor = WHITE
	line.DepthMode = Enum.HighlightDepthMode.Occluded
	line.Adornee = who
	line.Parent = who
	task.delay(seconds, line.Destroy, line)
end

-- night: what the calm sky darkens into while the power gathers.
local function film(
	shots: { Shot },
	at: Vector3,
	land: number,
	length: number,
	calm: Pair,
	hit: Pair,
	night: Pair?
)
	if finish then
		finish()
	end
	local camera = workspace.CurrentCamera
	filming += 1
	local begun, view = os.clock(), camera.FieldOfView
	local step = "Film" .. filming
	local putBack = clearView(at, 165)
	local before = {
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		Brightness = Lighting.Brightness,
	}
	local character = Players.LocalPlayer.Character
	if character then
		shine(character, length)
	end
	finish = function()
		finish = nil
		RunService:UnbindFromRenderStep(step)
		camera.CameraType = Enum.CameraType.Custom
		camera.FieldOfView = view
		local human = character and character:FindFirstChildOfClass("Humanoid")
		if human then
			camera.CameraSubject = human
		end
		wall.Parent = nil
		for key, value in before do
			(Lighting :: any)[key] = value
		end
		putBack()
		Show.film(false)
	end
	Show.film(true)
	daylight.Ambient, daylight.OutdoorAmbient = before.Ambient, before.OutdoorAmbient
	paintSky(calm, hit, 0, 0)
	Lighting.Brightness = before.Brightness * 0.6
	wall.Parent = Vfx.folder
	camera.CameraType = Enum.CameraType.Scriptable
	RunService:BindToRenderStep(step, Enum.RenderPriority.Camera.Value, function()
		local now, start = os.clock() - begun, 0
		for _, shot in shots do
			if now < shot.till then
				local share = smooth((now - start) / (shot.till - start))
				camera.CFrame = above(shot.from:Lerp(shot.to, share), at)
				-- the hit kicks the picture wide open for a moment
				local kick = if now > land then 16 * math.exp((land - now) * 6) else 0
				camera.FieldOfView = (shot.view or 70) + kick
				break
			end
			start = shot.till
		end
		local high = 2 * BACK * math.tan(math.rad(camera.FieldOfView / 2)) * 1.06
		local screen = camera.ViewportSize
		wall.Size = Vector3.new(high * screen.X / math.max(screen.Y, 1), high, 1)
		wall.CFrame = camera.CFrame * CFrame.new(0, 0, -BACK)
		local turn = (now - land) / 0.15
		local seen = math.min(smooth(now / 0.45), smooth((length - now) / 0.4))
		if turn <= 0 then
			paintSky(calm, night or calm, smooth(now / (land * 0.85)), seen)
		else
			paintSky(night or calm, hit, math.min(turn, 1), seen)
		end
		if now >= length - 0.02 and finish then
			finish()
		end
	end)
end

-- People --------------------------------------------------------------------------------------

-- A still copy of a player, only on this screen.
-- `alive`: its joints can still move (Body.move).
local function copyOf(user: number, seconds: number, alive: boolean?): Model?
	local player = Players:GetPlayerByUserId(user)
	local character = player and player.Character
	if not character then
		return nil
	end
	local before = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = before
	for _, each in copy:GetDescendants() do
		if each:IsA("BasePart") then
			each.Anchored = not alive or each.Name == "HumanoidRootPart"
			each.CanCollide, each.CanQuery, each.CanTouch = false, false, false
			if each.Name == "HumanoidRootPart" then
				each.Transparency = 1
			end
		elseif each:IsA("LuaSourceContainer") or each:IsA("Sound") or each:IsA("BillboardGui") then
			each:Destroy()
		elseif each:IsA("Humanoid") then
			each.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			each.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
			each.EvaluateStateMachine = false
		end
	end
	copy.Name = "FilmCopy"
	copy.Parent = Vfx.folder
	task.delay(seconds, copy.Destroy, copy)
	return copy
end

-- Moves -----------------------------------------------------------------------------------------

type Move = { at: Vector3, from: Vector3, way: Vector3, size: number, look: Vfx.Look, info: any }

local function dust(at: Vector3, reach: number, count: number)
	for index = 1, count do
		local angle = index / count * math.pi * 2
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local cloud = Vfx.ball(
			at + out * reach * 0.3 + UP,
			3,
			rgb(240, 234, 220),
			0.7,
			0.15,
			Enum.Material.SmoothPlastic
		)
		Vfx.tween(cloud, 0.65, {
			Position = at + out * reach + UP * 2,
			Size = Vector3.one * reach * 0.35,
			Transparency = 1,
		})
	end
end

-- An arrow of light. Returns its parts: the shaft lies along the way it flies.
local function arrow(from: Vector3, to: Vector3, thick: number, look: Vfx.Look, seconds: number)
	local way = (to - from).Unit
	local shaft =
		Vfx.sliver(CFrame.lookAlong(from, way), Vector3.new(thick, thick, thick * 9), look.hot, 0.6)
	local tail = Vfx.bar(from - way * thick * 14, from, thick * 0.5, look.glow, 0.6, 0.35)
	for _, part in { shaft, tail } do
		Vfx.tween(part, seconds, { CFrame = part.CFrame + (to - from) }, Enum.EasingStyle.Linear)
		task.delay(seconds, function()
			Vfx.tween(part, 0.12, { Size = Vector3.new(0.04, 0.04, part.Size.Z), Transparency = 1 })
		end)
	end
end

-- A shield as wide as that, its front the way `at` looks.
local function shield(at: CFrame, tall: number, seconds: number): BasePart
	local source = (ReplicatedStorage :: any).PeopleModels.shield_knight :: MeshPart
	local copy = source:Clone()
	copy.Size *= tall / math.max(source.Size.X, source.Size.Y, source.Size.Z)
	copy.Anchored, copy.CanCollide, copy.CanQuery, copy.CanTouch = true, false, false, false
	copy.CFrame = at
	copy.Parent = Vfx.folder
	task.delay(seconds, copy.Destroy, copy)
	return copy
end

-- A fist, but huge, knuckles forward.
local function fist(at: CFrame, wide: number, seconds: number): { BasePart }
	local model = (ReplicatedStorage :: any).GearModels[Config.Fist]:Clone() :: Model
	model:ScaleTo(wide / 2.5)
	model:PivotTo(at)
	local parts = model:GetChildren() :: any
	model.Parent = Vfx.folder
	task.delay(seconds, model.Destroy, model)
	return parts
end

-- One star falling out of the sky.
local function star(at: Vector3, wide: number, look: Vfx.Look, seconds: number, landed: () -> ())
	local from = at + Vector3.new(math.random(-20, 20), 80, math.random(-20, 20))
	local body = Vfx.ball(from, wide, look.hot, seconds)
	local tail = Vfx.bar(from, from + (from - at).Unit * 26, wide * 0.6, look.glow, seconds, 0.35)
	Vfx.tween(body, seconds, { Position = at }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	Vfx.tween(
		tail,
		seconds,
		{ CFrame = tail.CFrame + (at - from) },
		Enum.EasingStyle.Quad,
		Enum.EasingDirection.In
	)
	task.delay(seconds, landed)
end

-- A magic circle that lies on the ground, bumps and all: two rings, a six-pointed star and small
-- rings on its points.
local function circle(at: Vector3, reach: number, look: Vfx.Look, seconds: number)
	local function ring(middle: Vector3, wide: number, thick: number, color: Color3)
		for _, bar in Vfx.ring(middle, wide, thick, color, seconds) do
			bar.CFrame = bar.CFrame.Rotation + Ground.point(bar.Position.X, bar.Position.Z, 0.5)
		end
	end
	ring(at, reach, 0.8, look.hot)
	ring(at, reach * 0.55, 0.5, look.glow)
	local points = {}
	for index = 0, 5 do
		local angle = index * math.pi / 3
		points[index] = at + Vector3.new(math.cos(angle), 0, math.sin(angle)) * reach * 0.95
		if reach > 20 then
			ring(points[index], reach * 0.14, 0.4, look.hot)
		end
	end
	local pieces = math.ceil(reach / 7)
	for index = 0, 5 do
		local from, to = points[index], points[(index + 2) % 6]
		for piece = 1, pieces do
			local a, b = from:Lerp(to, (piece - 1) / pieces), from:Lerp(to, piece / pieces)
			Vfx.bar(
				Ground.point(a.X, a.Z, 0.5),
				Ground.point(b.X, b.Z, 0.5),
				0.35,
				look.hot,
				seconds,
				0.1
			)
		end
	end
end

-- The dark spot under something that falls: it grows, so the blow is felt before it lands.
local function shadow(at: Vector3, reach: number, seconds: number)
	local spot = Vfx.effect(
		"Part",
		Vector3.new(0.15, 1, 1),
		CFrame.new(Ground.point(at.X, at.Z, 0.35)) * CFrame.Angles(0, 0, math.pi / 2),
		Color3.new(),
		seconds + 0.05,
		0.85
	)
	spot.Shape = Enum.PartType.Cylinder
	spot.Material = Enum.Material.SmoothPlastic
	Vfx.tween(
		spot,
		seconds,
		{ Size = Vector3.new(0.15, reach * 2, reach * 2), Transparency = 0.35 },
		Enum.EasingStyle.Quad,
		Enum.EasingDirection.In
	)
end

-- What every heavy landing does to the place: a ring of dust, and everyone near is thrown up.
local function landed(at: Vector3, reach: number)
	dust(at, reach, 18)
	Units.hop(at, reach * 3, 5)
end

function Show.rootOf(user: number): BasePart?
	local player = Players:GetPlayerByUserId(user)
	local character = player and player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- A frozen copy of the hero, all in one colour of light: only the body, so it costs little.
local function ghost(character: Model, color: Color3, seconds: number)
	local parts = character:GetChildren()
	local gear = Gear.of(character)
	if gear then
		table.move(gear:GetChildren(), 1, #gear:GetChildren(), #parts + 1, parts)
	end
	for _, each in parts do
		if each:IsA("BasePart") and each.Transparency < 1 then -- a shield is unseen until a block
			local copy = each:Clone()
			for _, inside in copy:GetChildren() do
				if not inside:IsA("DataModelMesh") and not inside:IsA("Bone") then
					inside:Destroy()
				end
			end
			if copy:IsA("MeshPart") then
				copy.TextureID = ""
			end
			copy.Anchored, copy.CanCollide, copy.CanQuery, copy.CanTouch = true, false, false, false
			copy.CastShadow = false
			copy.Material, copy.Color, copy.Transparency = Enum.Material.Neon, color, 0.25
			copy.Parent = Vfx.folder
			Vfx.tween(
				copy,
				seconds,
				{ Transparency = 1 },
				Enum.EasingStyle.Quad,
				Enum.EasingDirection.In
			)
			task.delay(seconds, copy.Destroy, copy)
		end
	end
end

local solid = RaycastParams.new()
solid.FilterType = Enum.RaycastFilterType.Include
solid.RespectCanCollide = true

-- The dash cut: back and forth straight through one guard, pass after pass. Each pass leaves a copy
-- of the hero where it began, a thin line of light, and its own cut on the guard as he goes through.
-- `move` is called every frame with where the hero is and which way he runs (only for the player).
function Show.dash(
	user: number,
	prey: number?,
	from: Vector3,
	way: Vector3,
	move: ((Vector3, Vector3) -> ())?
)
	local info = Powers.Moves.DashCut
	local pink = info.colors[1]
	local root = Show.rootOf(user)
	local character = root and root.Parent :: Model?
	local mid, big = nil :: Vector3?, 1
	if prey then
		mid, big = Units.find(prey)
	end
	local middle = mid or from + way * info.long / 2
	local came = from - middle
	local out = info.out + (big - 1) * 5
	solid.FilterDescendantsInstances = { workspace:FindFirstChild("Map") :: Instance }
	local function stop(pass: number): Vector3 -- where a pass ends: never inside or behind a wall
		local arm = if mid then Powers.passEnd(came, pass, out) else way * info.long / 2
		local base = Ground.point(middle.X, middle.Z, 3)
		local hit = workspace:Raycast(base, arm, solid)
		local far = if hit then math.max(hit.Distance - 2, 2) else arm.Magnitude
		return middle + arm.Unit * far
	end
	dust(Ground.point(from.X, from.Z), 6, 5)
	task.wait(info.charge)
	local begin = from
	for pass = 1, if mid then info.times else 1 do
		local last = pass == info.times
		local till = os.clock() + info.every
		if prey then
			middle = Units.find(prey) or middle -- it may have moved
		end
		local goal = stop(pass)
		local run = (goal - begin) * Vector3.new(1, 0, 1)
		if character then
			ghost(character, if pass % 2 == 0 then WHITE:Lerp(pink, 0.25) else pink, 0.55)
		end
		Sounds.play(
			if pass == 1 then "DashCut" else "CutStorm",
			Ground.point(middle.X, middle.Z, 3)
		)
		local cut = false
		while true do
			local share = math.clamp(1 - (till - os.clock()) / info.every, 0, 1)
			if move then
				move(begin:Lerp(goal, share), run.Unit)
			end
			if share >= 0.5 and not cut then
				cut = true
				local a, b = Ground.point(begin.X, begin.Z, 3), Ground.point(goal.X, goal.Z, 3)
				local line =
					Vfx.bar(a, b, if last then 0.55 else 0.3, if last then WHITE else pink, 0.6)
				Vfx.tween(line, 0.55, { Size = line.Size * Vector3.new(0.05, 0.05, 1) })
				if mid then -- the cut itself, on the guard, tilted another way each time
					local at = Ground.point(middle.X, middle.Z, 3 * big)
					if big > 1.5 then -- on its skin, not inside it
						at += (workspace.CurrentCamera.CFrame.Position - at).Unit * 17
					end
					local lean = CFrame.Angles(0, 0, (pass % 2 * 2 - 1) * (0.4 + pass * 0.12))
					local slant = (CFrame.lookAlong(at, run.Unit) * lean).RightVector
					local long = (if last then 15 else 9) * math.min(big, 2.4)
					local sliver = Vfx.sliver(
						CFrame.lookAlong(at, slant),
						Vector3.new(0.6, 0.6, long * 0.3),
						if pass % 2 == 0 then pink else WHITE,
						0.34
					)
					Vfx.tween(sliver, 0.07, { Size = Vector3.new(0.6, 0.6, long) })
					task.delay(
						0.12,
						Vfx.tween,
						sliver,
						0.2,
						{ Size = Vector3.new(0.04, 0.04, long) }
					)
					Vfx.streaks(
						{ hot = WHITE, glow = pink },
						at,
						if last then 9 else 4,
						if last then 7 else 4
					)
					if move then
						Show.shake(if last then 0.3 else 0.12)
					end
				end
			end
			if share >= 1 then
				break
			end
			RunService.PreSimulation:Wait()
		end
		begin = goal
	end
end

local MOVES: { [string]: (Move) -> () } = {
	DashCut = function(move)
		Show.dash(move.info.user, move.info.prey, move.from, move.way)
	end,
	CutStorm = function(move)
		for each = 0, 7 do
			task.delay(each * 0.09, function()
				local tilt = CFrame.Angles(
					(math.random() - 0.5) * 1.1,
					math.random() * 6,
					(math.random() - 0.5) * 1.1
				)
				local root = Show.rootOf(move.info.user)
				local at = if root then root.Position else move.from + UP * 3
				Vfx.slash(
					CFrame.new(at) * tilt,
					move.info.radius * (0.7 + math.random() * 0.4),
					2.6,
					1.8,
					if each % 2 == 0 then WHITE else move.look.glow,
					0.32
				)
				Sounds.play("CutStorm", at)
			end)
		end
	end,
	Stomp = function(move)
		task.delay(move.info.delay, function()
			local reach = move.info.radius * move.size
			Vfx.burst(move.look, move.from, reach, 14)
			landed(move.from, reach)
			Sounds.play("Stomp", move.from)
		end)
	end,
	BigFist = function(move)
		local reach, fall = move.info.radius * move.size, move.info.delay
		local low = reach * 0.5
		local over = CFrame.lookAlong(move.at, -UP, move.way)
		shadow(move.at, reach, fall)
		local parts = fist(over + UP * 46, reach * 1.1, fall + 1.15)
		local rest: { { part: BasePart, at: CFrame, size: Vector3 } } = {}
		for index, part in parts do
			rest[index] = { part = part, at = part.CFrame - UP * (46 - low), size = part.Size }
		end
		during(fall + 1.1, function(share)
			local now = share * (fall + 1.1)
			local up, press = 0, 0
			if now < fall then -- slow at the top, fastest at the ground
				up = (46 - low) * (1 - (now / fall) ^ 3)
			else
				local after = now - fall
				press = 0.18 * math.exp(-after * 9) -- flat for a moment
				up = -low * 1.6 * smooth((after - 0.6) / 0.5) -- stays, then sinks away
			end
			for _, each in rest do
				local off = each.at.Position - move.at
				off = Vector3.new(off.X * (1 + press), off.Y * (1 - press), off.Z * (1 + press))
				each.part.CFrame = each.at.Rotation + move.at + off + UP * up
				-- the model lies on its knuckles: its own Z is what points down
				each.part.Size = each.size * Vector3.new(1 + press, 1 + press, 1 - press)
			end
		end)
		task.delay(fall, function()
			Vfx.burst(move.look, move.at, reach * 1.1, 16)
			landed(move.at, reach * 1.2)
			Sounds.play("BigFist", move.at)
		end)
	end,
	PowerShot = function(move)
		task.delay(move.info.delay - 0.02, function()
			local root = Show.rootOf(move.info.user)
			local from = (if root then root.Position else move.from + UP * 3)
				+ move.way * 3
				+ UP * 0.6
			local to = from + move.way * move.info.long
			arrow(from, to, 1.1, move.look, 0.18)
			local line = Vfx.bar(from, to, 0.9, WHITE, 0.4, 0.2)
			Vfx.tween(line, 0.36, { Size = line.Size * Vector3.new(0.05, 0.05, 1) })
			for ring = 0, 4 do -- the air opens where it went through
				task.delay(ring * 0.03, function()
					local at = from + move.way * (4 + ring * 12)
					local tint = if ring % 2 == 0 then move.look.hot else move.look.glow
					Vfx.hoop(at, move.way, 4.5 - ring * 0.5, tint, 0.34)
				end)
			end
			dust(move.from, 6, 7)
			Sounds.play("DashCut", from, 0.05, 1.25)
		end)
	end,
	ArrowRain = function(move)
		local info = move.info
		local lasts = info.delay + info.times * info.every
		for _, bar in Vfx.ring(move.at + UP * 0.4, info.radius, 0.7, move.look.glow, lasts) do
			bar.CFrame = bar.CFrame.Rotation + Ground.point(bar.Position.X, bar.Position.Z, 0.5)
		end
		for shot = 0, 1 do
			task.delay(0.24 + shot * 0.24, function()
				local from = move.from + UP * 5
				arrow(from, from + UP * 60 + move.way * 12, 0.5, move.look, 0.25)
				Sounds.play("Arrow", from)
			end)
		end
		for wave = 0, info.times - 1 do
			for each = 1, 9 do
				local angle, far = math.random() * 6.3, math.sqrt(math.random()) * info.radius
				local at = Ground.point(
					move.at.X + math.cos(angle) * far,
					move.at.Z + math.sin(angle) * far
				)
				local fall = 0.24
				local lands = info.delay + wave * info.every + math.random() * 0.14
				task.delay(math.max(lands - fall, 0), function()
					arrow(at + UP * 46 - move.way * 14, at, 0.42, move.look, fall)
					task.wait(fall)
					if each <= 3 then
						Vfx.streaks(move.look, at, 4, 4)
					end
				end)
			end
			task.delay(info.delay + wave * info.every, Sounds.play, "Arrow", move.at, 0.1, 0.85)
		end
	end,
	ShieldBash = function(move)
		task.delay(move.info.delay, function()
			local at = move.at + UP * 3
			for index, tint in { move.look.hot, move.look.glow } do
				Vfx.hoop(at + move.way * index * 2, move.way, 3.5 + index * 1.6, tint, 0.32)
			end
			Vfx.streaks(move.look, at, 5, 9)
			dust(move.at, 9, 8)
			Impact.ground(move.at + move.way * 4, 5, 12)
			Sounds.play("Clash", at, 0, 0.7)
			Sounds.play("Stomp", at, 0, 1.25)
		end)
	end,
	IronWall = function(move)
		local info = move.info
		task.delay(info.delay, function()
			Vfx.burst(move.look, move.from, info.radius, 8)
			landed(move.from, info.radius)
			Sounds.play("Clash", move.from, 0, 0.6)
			Sounds.play("Stomp", move.from)
			-- four shields go round him as long as it lasts
			local walls: { BasePart } = {}
			for index = 1, 4 do
				walls[index] = shield(CFrame.new(move.from), 5, info.wall + 0.3)
			end
			during(info.wall + 0.25, function(share)
				local root = Show.rootOf(info.user)
				local middle = if root then root.Position else move.from + UP * 3
				local now = share * (info.wall + 0.25)
				local out = 5.4 * smooth(now / 0.25)
				local gone = smooth((now - info.wall) / 0.25)
				for index, each in walls do
					local turn = CFrame.Angles(0, index * math.pi / 2 + now * 2.2, 0)
					each.CFrame = CFrame.new(middle + UP * 0.4)
						* turn
						* CFrame.new(0, 0, -out)
						* CFrame.Angles(0, 0, math.sin(now * 5 + index) * 0.06)
					each.Transparency = gone
				end
			end)
		end)
	end,
	StarDrop = function(move)
		Vfx.ring(move.at + UP * 0.4, move.info.radius, 0.7, move.look.glow, move.info.delay + 0.1)
		star(move.at, 7, move.look, move.info.delay, function()
			Vfx.burst(move.look, move.at, move.info.radius, 6)
			Sounds.play("StarDrop", move.at)
		end)
		Sounds.play("WizardShot", move.from)
	end,
	MagicRing = function(move)
		local info = move.info
		local lasts = info.delay + info.times * info.every
		circle(move.at, info.radius, move.look, lasts)
		Sounds.play("MagicRing", move.at)
		Vfx.rise(move.look, move.at, info.radius, 70, lasts)
		for each = 1, info.times do
			task.delay(info.delay + (each - 1) * info.every, function()
				if each == info.times then -- the last one is the whole ring
					Vfx.sun(move.look, move.at + UP * 3, info.radius, 20, 1.1)
					Vfx.nova(move.look, move.at + UP * 2, info.radius * 1.2, 24)
					landed(move.at, info.radius)
					return
				end
				for bolt = 1, 5 + each do -- more and more of them
					local angle, far = math.random() * 6.3, math.sqrt(math.random()) * info.radius
					local at = Ground.point(
						move.at.X + math.cos(angle) * far,
						move.at.Z + math.sin(angle) * far
					)
					local beam = Vfx.bar(
						at,
						at + UP * 34,
						2.2,
						if bolt % 3 == 1
							then WHITE
							elseif bolt % 3 == 2 then move.look.hot
							else move.look.glow,
						0.35,
						0.1
					)
					Vfx.tween(beam, 0.33, { Size = Vector3.new(0.05, 0.05, 34) })
					if bolt == 1 then
						Vfx.sun(move.look, at + UP, 5.5, 7, 0.65)
					end
				end
			end)
		end
	end,
}

-- Finishing moves -------------------------------------------------------------------------------

type Stage = {
	at: Vector3, -- the middle, on the ground
	from: Vector3, -- where the player stands
	way: Vector3,
	side: Vector3,
	user: number,
	foes: { any },
	mine: boolean,
}

-- The camera of every finishing move is one glide without a cut, like watching an emote: from
-- where the player was looking, close past the hero as he begins, to the side, where he and his enemies
-- are both whole in the picture, and back again. far: how wide. aim: how high it looks.
type View = { far: number, aim: number, high: number? }
local function glide(s: Stage, view: View, land: number, length: number): { Shot }
	local now = workspace.CurrentCamera.CFrame
	local side = s.side * (if (now.Position - s.from):Dot(s.side) < 0 then -1 else 1)
	local high = view.high or 7
	-- turn: 0 is square from the side, more than 0 is round toward the front of the hero
	local function eye(middle: Vector3, turn: number, far: number, up: number, aim: number): CFrame
		local out = side * math.cos(turn) + s.way * math.sin(turn)
		return CFrame.lookAt(middle + out * far + UP * up, middle + UP * aim)
	end
	local both = s.from:Lerp(s.at, 0.55)
	local hero = eye(s.from + s.way * 2, 0.75, 13, 4, 3.6)
	local wide = eye(both, 0.1, view.far, high, view.aim)
	return {
		{ till = 0.55, from = now, to = hero },
		{ till = math.min(1.5, land * 0.6), from = hero, to = wide },
		{ till = land, from = wide, to = eye(both, -0.2, view.far * 0.9, high, view.aim) },
		{
			till = length - 0.45,
			from = eye(both, -0.2, view.far * 0.9, high, view.aim),
			to = eye(both, -0.35, view.far * 1.1, high + 2, view.aim * 0.8),
		},
		{
			till = length,
			from = eye(both, -0.35, view.far * 1.1, high + 2, view.aim * 0.8),
			to = now,
		},
	}
end

local function bang(stage: Stage, colors: Vfx.Look, rocks: number, sound: string?)
	if stage.mine then
		freeze()
	end
	Vfx.burst(colors, stage.at, WIDE * 0.8, rocks)
	Vfx.nova(colors, stage.at + UP * 4, WIDE, 72)
	Show.shake(1.8)
	Sounds.play(sound or "UltHit", if stage.mine then nil else stage.at)
end

-- The painted crown of the Black Sun (art/sun.py), two pictures that turn against each other.
local SUN_ART = { crown = "rbxassetid://118023615638953", rays = "rbxassetid://133173826073794" }

-- Returns what to call each frame: how wide the sun is, the time, how bright the crown is.
local function sunCrown(sun: Part, seconds: number): (number, number, number) -> ()
	local layers: { { gui: BillboardGui, picture: ImageLabel, spin: number } } = {}
	for index, each in
		{
			{ art = SUN_ART.rays, color = rgb(150, 60, 255), spin = -9 },
			{ art = SUN_ART.crown, color = rgb(255, 160, 235), spin = 14 },
		}
	do
		if each.art == "" then
			continue
		end
		local gui = Instance.new("BillboardGui")
		gui.LightInfluence, gui.Brightness, gui.ZIndexBehavior = 0, 2, Enum.ZIndexBehavior.Sibling
		gui.Adornee = sun
		gui.StudsOffset = Vector3.new(0, 0, -index * 0.1)
		local picture = Instance.new("ImageLabel")
		picture.Size, picture.BackgroundTransparency = UDim2.fromScale(1, 1), 1
		picture.Image, picture.ImageColor3 = each.art, each.color
		picture.Parent = gui
		gui.Parent = Vfx.folder
		task.delay(seconds, gui.Destroy, gui)
		table.insert(layers, { gui = gui, picture = picture, spin = each.spin })
	end
	return function(wide, now, bright)
		for _, each in layers do
			each.gui.Size = UDim2.fromScale(wide * 2.5, wide * 2.5) -- the disc is 0.4 of the picture
			each.picture.Rotation = now * each.spin
			each.picture.ImageTransparency = 1 - bright
		end
	end
end

-- calm: the sky while the power gathers. hit: the sky it turns into.
type Ult = {
	words: string,
	color: Color3,
	calm: Pair,
	night: Pair?,
	hit: Pair,
	view: View,
	run: (Stage) -> (),
}
local ULTS: { [string]: Ult } = {
	SkyCut = {
		words = "SKY CUT!",
		color = rgb(255, 170, 214),
		calm = { rgb(60, 16, 110), rgb(236, 92, 170) },
		hit = { rgb(255, 96, 170), rgb(255, 206, 150) },
		view = { far = 27, aim = 6 },
		run = function(s)
			local pink = { rgb(255, 160, 205), rgb(255, 214, 232), WHITE }
			Vfx.petals(s.at, WIDE, 80, pink, 3.2)
			local blade = CFrame.lookAlong(s.from + UP * 4, s.way)
			for ring = 1, 5 do -- light gathers in the sword
				task.delay(ring * 0.2, function()
					local spark =
						Vfx.ring(s.from + UP * 0.5, 14 - ring * 2, 0.5, pink[ring % 3 + 1], 0.35)
					for _, bar in spark do
						Vfx.tween(
							bar,
							0.33,
							{ CFrame = CFrame.new(s.from + UP * 4), Size = Vector3.one * 0.1 }
						)
					end
				end)
			end
			for cut = 1, 9 do -- small cuts, faster and faster, each heard on its own
				task.delay(0.35 + math.sqrt(cut / 9) * 1.35, function()
					local turn = CFrame.lookAlong(s.at + UP * 5, s.way)
						* CFrame.Angles(0, 0, cut * 2.1)
						* CFrame.Angles(0, (cut % 3 - 1) * 0.5, 0)
					Vfx.slash(turn, 9 + cut, 2.6, 1.1, pink[cut % 3 + 1], 0.3, 0.08)
					Sounds.play("CutStorm", if s.mine then nil else s.at, 0.03, 0.85 + cut * 0.06)
				end)
			end
			task.delay(LAND - 0.12, function()
				local over = blade * CFrame.new(0, -2, 0) * CFrame.Angles(0, 0, math.rad(74))
				Vfx.slash(over, WIDE * 1.25, 2.9, 9, rgb(255, 130, 200), 1.1)
				Vfx.slash(over * CFrame.new(0, 0.4, 0), WIDE * 1.22, 2.8, 4.5, WHITE, 1)
				Sounds.play("SkyCut", if s.mine then nil else s.at)
			end)
			task.delay(LAND, function()
				local cut =
					Vfx.bar(s.from + UP * 0.6, s.at + s.way * WIDE + UP * 0.6, 2.2, WHITE, 1)
				Vfx.tween(cut, 0.95, { Size = cut.Size * Vector3.new(0.05, 0.2, 1) })
				bang(s, { hot = rgb(255, 224, 240), glow = rgb(255, 110, 180) }, 14)
			end)
		end,
	},
	GiantYou = {
		words = "GIANT YOU!",
		color = rgb(255, 214, 90),
		calm = { rgb(14, 96, 84), rgb(150, 214, 90) },
		hit = { rgb(255, 150, 30), rgb(255, 232, 110) },
		view = { far = 92, aim = 31, high = 14 },
		run = function(s)
			local giant = copyOf(s.user, Powers.Ult.length + 0.4, true)
			local gear = giant and giant:FindFirstChild("Gear")
			if gear then -- a staff as tall as a house would hide the face
				gear:Destroy()
			end
			dust(s.from, 16, 10)
			task.delay(1.35, shadow, s.at, WIDE * 0.6, LAND - 1.35)
			if giant then
				Body.move(giant, "GiantBody")
				if s.mine then
					shine(giant, Powers.Ult.length)
				end
				local own = giant:GetScale()
				local tall = (s.from - giant:GetPivot().Position).Y * -1 -- root height over the ground
				local shape = -1
				during(LAND + 0.05, function(share)
					local now = share * (LAND + 0.05)
					local size = 1 + 11 * smooth(now / 1.2)
					local jump = math.clamp((now - 1.35) / (LAND - 1.35), 0, 1)
					if math.abs(size - shape) > 0.25 or (share >= 1 and size ~= shape) then
						shape = size
						giant:ScaleTo(own * size) -- a few steps are enough, scaling is not free
					end
					local spot = s.from:Lerp(s.at, jump)
					local up = math.sin(jump * math.pi) * 34 + math.max(tall, 2.5) * shape
					giant:PivotTo(CFrame.lookAlong(Ground.point(spot.X, spot.Z, up), s.way))
				end)
			end
			Sounds.play("GiantYou", if s.mine then nil else s.from)
			task.delay(LAND, function()
				bang(s, { hot = rgb(255, 232, 150), glow = rgb(120, 214, 90) }, 34, "GiantYouHit")
				landed(s.at, WIDE)
			end)
		end,
	},
	ArrowStorm = {
		words = "ARROW STORM!",
		color = rgb(170, 240, 110),
		calm = { rgb(8, 74, 62), rgb(120, 206, 110) },
		hit = { rgb(40, 170, 100), rgb(240, 255, 150) },
		view = { far = 44, aim = 14, high = 9 },
		run = function(s)
			local colors = { hot = rgb(240, 255, 190), glow = rgb(80, 210, 90) }
			local cloud = s.at + UP * 58
			for ring = 1, 6 do -- the wind gathers in the bow
				task.delay(0.35 + ring * 0.14, function()
					local bow = s.from + UP * (4 + ring * 0.4) + s.way * 2
					Vfx.hoop(
						bow,
						UP,
						9 - ring * 1.2,
						if ring % 2 == 0 then WHITE else colors.glow,
						0.3
					)
				end)
			end
			task.delay(1.36, function() -- one shot, and the sky answers with hundreds
				arrow(s.from + UP * 5, cloud, 1.8, colors, 0.28)
				Sounds.play("DashCut", if s.mine then nil else s.from, 0, 0.8)
				task.wait(0.28)
				Vfx.nova(colors, cloud, 34, 40)
				for index = 1, 90 do
					local angle, far = index * 2.4, math.sqrt(index / 90) * WIDE
					local at =
						Ground.point(s.at.X + math.cos(angle) * far, s.at.Z + math.sin(angle) * far)
					local first = LAND - 1.64 - 0.22 + (index % 9) * 0.035 - 0.14
					task.delay(math.max(first, 0), function()
						if s.mine and (at - s.from):Dot(s.way) < 4 then
							return -- the camera is there
						end
						arrow(cloud + (at - s.at) * 0.45, at, 0.9, colors, 0.22)
						if index % 6 == 0 then
							task.wait(0.22)
							Vfx.streaks(colors, at, 8, 6)
							Sounds.play("Arrow", at, 0.1, 0.7)
						end
					end)
				end
			end)
			task.delay(LAND, bang, s, colors, 18, "UltHit")
		end,
	},
	ShieldFall = {
		words = "SHIELD FALL!",
		color = rgb(255, 222, 120),
		calm = { rgb(22, 44, 96), rgb(120, 150, 200) },
		hit = { rgb(255, 170, 40), rgb(255, 240, 170) },
		view = { far = 74, aim = 22, high = 12 },
		run = function(s)
			local colors = { hot = rgb(255, 240, 180), glow = rgb(255, 180, 60) }
			for _, beat in { 0.5, 0.9 } do -- he beats on his shield
				task.delay(beat, function()
					Vfx.hoop(s.from + UP * 3 + s.way * 2, s.way, 7, WHITE, 0.35)
					Vfx.streaks(colors, s.from + UP * 3 + s.way * 2, 7, 9)
					Sounds.play("Clash", if s.mine then nil else s.from, 0, 0.7)
				end)
			end
			task.delay(1.1, shadow, s.at, WIDE * 0.7, LAND - 1.1)
			local tall = 46
			-- its front to whoever watches from the side, its point down
			local upright = CFrame.lookAlong(s.at, s.side)
			task.delay(1, function()
				local big = shield(upright + UP * 130, tall, Powers.Ult.length - 1 + 0.3)
				during(Powers.Ult.length - 1, function(share)
					local now = 1 + share * (Powers.Ult.length - 1)
					local up, lean = tall * 0.4, 0
					if now < LAND then
						local t = math.clamp((now - 1) / (LAND - 1), 0, 1)
						up += 110 * (1 - t ^ 3)
						lean = (1 - t) * 1.4
					else -- it stays in the ground and hums
						lean = math.sin((now - LAND) * 34) * 0.05 * math.exp(-(now - LAND) * 4)
						up -= 3
					end
					big.CFrame = (upright + UP * up) * CFrame.Angles(0, lean, lean * 0.12)
					big.Transparency = smooth((now - Powers.Ult.length + 0.3) / 0.3)
				end)
			end)
			task.delay(LAND, function()
				bang(s, colors, 30, "GiantYouHit")
				landed(s.at, WIDE)
				Vfx.cracks(colors, s.at, WIDE * 0.9, 12)
			end)
		end,
	},
	StarFall = {
		words = "STAR FALL!",
		color = rgb(190, 225, 255),
		calm = { rgb(14, 10, 66), rgb(86, 60, 214) },
		hit = { rgb(70, 40, 200), rgb(130, 214, 255) },
		view = { far = 38, aim = 12 },
		run = function(s)
			local colors = { hot = rgb(230, 246, 255), glow = rgb(140, 110, 255) }
			circle(s.at, WIDE * 0.92, colors, Powers.Ult.length)
			for index = 1, 16 do
				local foe = s.foes[index]
				local angle, far = index * 2.4, WIDE * math.sqrt(index / 16) * 0.9
				local at = if foe
					then Ground.point(foe.x, foe.z)
					else Ground.point(
						s.at.X + math.cos(angle) * far,
						s.at.Z + math.sin(angle) * far
					)
				if s.mine and (at - s.from):Dot(s.way) < 8 then
					continue -- the camera is there; it would fill the screen
				end
				local gold = index % 4 == 0
				local tint = if gold
					then { hot = rgb(255, 246, 170), glow = rgb(255, 206, 60) }
					else colors
				local fall = 0.7
				task.delay(LAND - fall - 0.5 + index / 16 * 0.5, function()
					star(at, 4.5, tint, fall, function()
						Vfx.streaks(tint, at, 9, 7)
						Vfx.ring(at + UP * 0.4, 6, 0.6, tint.hot, 0.6)
						Sounds.play("StarFall", at)
					end)
				end)
			end
			task.delay(LAND, bang, s, colors, 16, "StarFallHit")
		end,
	},
	BlackSun = {
		words = "BLACK SUN!",
		color = rgb(205, 130, 255),
		calm = { rgb(70, 24, 130), rgb(214, 92, 170) },
		night = { rgb(5, 1, 16), rgb(46, 8, 84) },
		hit = { rgb(90, 16, 190), rgb(255, 110, 190) },
		view = { far = 64, aim = 25, high = 9 },
		run = function(s)
			local land, length = Powers.ultTime("BlackSun")
			local violet, pink = rgb(150, 60, 255), rgb(255, 130, 230)
			local beats = { 1.2, 2.2, 3.2 } -- it swells with each heartbeat
			local hush = 4.1 -- it pulls itself in and all goes still, then it falls
			local high = s.at + UP * 40
			local sun = Vfx.ball(high, 0.5, Color3.new(), land + 0.05)
			local rim = sunCrown(sun, land + 0.05)
			local rays: { Part } = {}
			for index = 1, 64 do
				local tint = if index % 5 == 0 then WHITE elseif index % 2 == 0 then pink else violet
				rays[index] = Vfx.sliver(CFrame.new(high), Vector3.one * 0.1, tint, land + 0.05)
			end
			local stones: { { part: Part, far: number, turn: number, up: number } } = {}
			for index = 1, 26 do -- torn out of the ground, they circle it
				local stone = Vfx.effect(
					"Part",
					Vector3.new(1.5 + math.random() * 3, 1.5 + math.random() * 2, 2),
					CFrame.new(s.at - UP * 20),
					rgb(70, 52, 96),
					land
				)
				stone.Material = Enum.Material.Slate
				stones[index] = {
					part = stone,
					far = 26 + math.random() * 14,
					turn = index * 2.4,
					up = math.random() * 16 - 8,
				}
			end
			during(land, function(share)
				local now = share * land
				local wide, pulse = 3 * smooth(now / 0.9), 0
				for index, beat in beats do
					wide += (8 + index * 3) * smooth((now - beat) / 0.45)
					if now > beat then
						pulse = math.exp((beat - now) * 5)
					end
				end
				local still = smooth((now - hush) / 0.3)
				local drop = math.clamp((now - land + 0.3) / 0.3, 0, 1) ^ 2
				wide *= (1 + pulse * 0.08) * (1 - still * 0.35)
				local spot = high - UP * 34 * drop
				sun.Size, sun.Position = Vector3.one * wide, spot
				rim(wide, now, 1 - still * 0.6)
				local flat = CFrame.lookAt(spot, workspace.CurrentCamera.CFrame.Position)
				for index, ray in rays do
					local flare = 0.5 + 0.5 * math.sin(index * 2.3 + now * 3)
					local long = wide * (0.12 + 0.4 * flare + pulse * 0.35) * (1 - still * 0.8)
					ray.Size = Vector3.new(wide * 0.018, wide * 0.018, math.max(long, 0.05))
					ray.CFrame = flat
						* CFrame.Angles(0, 0, index / #rays * math.pi * 2 + now * 0.35)
						* CFrame.new(0, wide * 0.49 + long * 0.35, 0)
						* CFrame.Angles(math.rad(90), 0, 0)
						* CFrame.Angles(0, math.rad(24), 0)
				end
				for index, stone in stones do
					local up = smooth((now - 1 - index * 0.05) / 1.6)
					local angle = stone.turn + now * (0.5 + share)
					local reach = stone.far * (1 - still * 0.3)
					local foot = Ground.point(
						s.at.X + math.cos(angle) * reach,
						s.at.Z + math.sin(angle) * reach,
						-3
					)
					local goal = Vector3.new(foot.X, spot.Y + stone.up, foot.Z)
					local place = foot:Lerp(goal, up)
					-- never in front of the camera
					stone.part.Transparency = if near(place, 34) then 1 else 0
					stone.part.CFrame = CFrame.new(place)
						* CFrame.Angles(now + index, now * 0.7, index)
				end
			end)
			Units.lift(s.at, WIDE, 12, 2.2, land)
			for index, beat in beats do
				task.delay(beat, function()
					if s.mine then
						Show.shake(0.25 + index * 0.2)
					end
					for _, bar in Vfx.ring(s.at + UP, WIDE, 1.6, pink, 0.7) do -- light runs inward
						Vfx.tween(bar, 0.65, {
							CFrame = bar.CFrame.Rotation + s.at + UP * 6,
							Size = Vector3.one * 0.1,
						}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
					end
				end)
			end
			for index = 1, 70 do -- faster and faster, light is pulled in
				task.delay(0.5 + math.sqrt(index / 70) * (hush - 1.1), function()
					local angle, far = math.random() * 6.3, WIDE * (0.5 + math.random() * 0.9)
					local from = Ground.point(
						s.at.X + math.cos(angle) * far,
						s.at.Z + math.sin(angle) * far,
						1
					)
					local bit = Vfx.sliver(
						CFrame.lookAt(from, high),
						Vector3.new(0.7, 0.7, 7),
						if index % 3 == 0 then WHITE elseif index % 3 == 1 then pink else violet,
						0.6
					)
					Vfx.tween(bit, 0.58, {
						CFrame = bit.CFrame.Rotation + high,
						Size = Vector3.new(0.1, 0.1, 16),
					}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				end)
			end
			task.delay(hush + 0.2, function() -- one last spark on its edge
				local spark = high + UP * 11 - s.way * 9
				for turn = 0, 3 do
					local ray = Vfx.sliver(
						CFrame.lookAlong(spark, s.way) * CFrame.Angles(0, 0, turn * math.pi / 4),
						Vector3.new(0.5, 0.5, 0.5),
						WHITE,
						0.4
					)
					local long = if turn % 2 == 0 then 26 else 11
					Vfx.tween(ray, 0.12, { Size = Vector3.new(0.6, long, 0.6) })
					task.delay(0.14, Vfx.tween, ray, 0.24, { Size = Vector3.one * 0.05 })
				end
			end)
			Sounds.play("BlackSun", if s.mine then nil else s.at)
			task.delay(land, function()
				bang(s, { hot = rgb(255, 210, 255), glow = violet }, 34, "BlackSunHit")
				local pillar = Vfx.bar(s.at, s.at + UP * 130, 26, WHITE, 0.8)
				Vfx.tween(pillar, 0.75, { Size = Vector3.new(0.2, 0.2, 130) })
				for index = 1, 4 do
					task.delay(index * 0.11, function()
						local tint = if index % 2 == 0 then pink else violet
						for _, bar in Vfx.ring(s.at + UP * (index * 3), 12, 2.4, tint, 0.9) do
							Vfx.tween(bar, 0.85, {
								CFrame = bar.CFrame + (bar.Position - s.at) * Vector3.new(4, 0, 4),
								Size = bar.Size * Vector3.new(4, 1, 1),
								Transparency = 1,
							})
						end
					end)
				end
				Vfx.petals(s.at + UP * 6, WIDE, 60, { violet, pink, WHITE }, length - land)
			end)
		end,
	},
}

-- Called by the main script -----------------------------------------------------------------------

-- What the blade passes stays for a moment as a see-through white fan with a bright edge.
local function fan(character: Model, seconds: number)
	local gear = Gear.of(character)
	local blade: BasePart? = nil
	for _, part in if gear then gear:GetChildren() else {} do
		if part:IsA("BasePart") and part.Name ~= Gear.Shield then
			if not blade or part.Size.Y > (blade :: BasePart).Size.Y then
				blade = part
			end
		end
	end
	if not blade then
		return
	end
	local made: { Instance } = {}
	local function spot(up: number): Attachment
		local at = Instance.new("Attachment")
		at.Position = UP * (blade :: BasePart).Size.Y * up
		at.Parent = blade
		table.insert(made, at)
		return at
	end
	local function trail(from: number, to: number, see: number, lasts: number, glow: number)
		local one = Instance.new("Trail")
		one.Attachment0, one.Attachment1 = spot(from), spot(to)
		one.Color = ColorSequence.new(WHITE)
		one.Transparency = NumberSequence.new(see, 1)
		one.Lifetime = lasts
		one.LightEmission, one.LightInfluence = glow, 0
		one.MinLength = 0.05
		one.Parent = blade
		table.insert(made, one)
		task.delay(seconds, function()
			one.Enabled = false
		end)
	end
	trail(-0.2, 0.5, 0.6, 0.2, 0.3)
	trail(0.44, 0.5, 0, 0.26, 1)
	task.delay(seconds + 0.3, function()
		for _, each in made do
			each:Destroy()
		end
	end)
end

-- A plain hit: the body and its light together. `step`: which hit of the row (Powers.Combo). `to` is
-- where the foe is, for a star or an arrow.
function Show.attack(
	style: string,
	root: BasePart,
	way: Vector3,
	size: number,
	step: number,
	to: Vector3?
)
	local info = Powers.Styles[style]
	local character = root.Parent :: Model
	local last = step == Powers.Combo.hits
	if style == "Archer" then
		Body.move(character, "Shoot", true)
		task.delay(0.1, function()
			local from = root.Position + way * 2.5 + UP * 0.8
			local goal = to or from + way * info.attack.range * 0.8
			arrow(from, goal, 0.5, info, math.clamp((goal - from).Magnitude / 300, 0.05, 0.16))
		end)
	elseif style == "Wizard" then
		Body.move(character, "Cast", true)
		task.delay(0.1, function()
			local from = root.Position + way * 3 + UP
			local goal = to or from + way * info.attack.range * 0.7
			local shot = Vfx.ball(from, 1.5, info.hot, 0.22)
			local tail = Vfx.bar(from - way * 5, from, 0.7, info.glow, 0.22, 0.3)
			local seconds = math.clamp((goal - from).Magnitude / 260, 0.05, 0.2)
			Vfx.tween(shot, seconds, { Position = goal }, Enum.EasingStyle.Linear)
			Vfx.tween(
				tail,
				seconds,
				{ CFrame = CFrame.lookAt(from, goal).Rotation + goal },
				Enum.EasingStyle.Linear
			)
		end)
	elseif style == "Giant" and last then -- both fists on the ground
		Body.move(character, "Hammer", true)
		task.delay(0.26, function()
			local ahead = root.Position + way * info.attack.range * 0.5 * size
			local at = Ground.point(ahead.X, ahead.Z, 0.4)
			for _, bar in Vfx.ring(at, 2.5 * size, 1.2, info.hot, 0.4) do
				Vfx.tween(bar, 0.36, {
					CFrame = bar.CFrame.Rotation + at + (bar.Position - at) * 3.4,
					Size = bar.Size * Vector3.new(3.4, 1, 0.3),
					Transparency = 1,
				})
			end
			Vfx.streaks({ hot = info.hot, glow = info.glow }, at, 9 * size, 12)
			dust(at, 5 * size, 7)
		end)
	elseif style == "Giant" then -- one fist, then the other
		Body.move(character, if step == 2 then "PunchLeft" else "PunchRight", true)
		task.delay(0.15, function()
			local from = root.Position + way * 2 * size + UP * 0.6 * size
			local hit = from + way * info.attack.range * 0.5 * size
			local push = Vfx.bar(from, hit, 2.2 * size, info.hot, 0.2, 0.35)
			Vfx.tween(
				push,
				0.18,
				{ Size = push.Size * Vector3.new(0.1, 0.1, 1.2), Transparency = 1 }
			)
			Vfx.streaks({ hot = info.hot, glow = info.glow }, hit, 6 * size, 8)
		end)
	else -- the blade and its light go round together
		local cut = Body.Cuts[step] or Body.Cuts[1]
		local turn = CFrame.lookAlong(Vector3.zero, way) * CFrame.Angles(0, 0, cut.roll)
		local wide = Body.Reach - 0.3
		if cut.spin then -- once round and on: what the blade passes is centred behind the back
			wide = Body.Reach + math.pi * 2
			turn *= CFrame.Angles(0, math.pi, 0)
		end
		Body.swing(character, step)
		if last then -- the sign before it: a cross of light at the hand
			local hand = character:FindFirstChild("RightHand") :: BasePart?
			local at = if hand then hand.Position else root.Position + way * 2
			for _, along in { UP, way:Cross(UP) } do
				local sign = Vfx.sliver(
					CFrame.lookAlong(at, along),
					Vector3.new(0.3, 0.3, 0.5) * size,
					WHITE,
					0.16
				)
				Vfx.tween(sign, 0.14, { Size = Vector3.new(0.05, 0.05, 5) * size })
			end
		end
		task.delay(cut.wind, function()
			fan(character, cut.sweep + 0.05)
			local at = turn + root.Position + UP * 0.8 * size
			local reach = info.attack.range * 0.7 * size
			local arc = if cut.back then -wide else wide
			local pieces = if cut.spin then 34 else nil
			local thick = (if last then 1.2 else 0.7) * size
			Vfx.slash(at, reach, arc, thick, info.hot, 0.24, cut.sweep, root, pieces)
			-- a thin white edge outside it, which stays a little longer
			Vfx.slash(
				at,
				reach + 0.7 * size,
				arc,
				0.35 * size,
				WHITE,
				0.34,
				cut.sweep,
				root,
				pieces
			)
			-- a thin dark edge inside it, so the light reads on snow and sand too
			Vfx.slash(
				at,
				reach - 0.55 * size,
				arc,
				0.3 * size,
				info.glow:Lerp(Color3.new(), 0.62),
				0.2,
				cut.sweep,
				root,
				pieces
			)
			task.delay(cut.sweep + 0.06, function() -- it breaks into thin strokes
				local moved = turn + root.Position + UP * 0.8 * size
				Vfx.strokes(moved, reach, arc * 0.8, info.hot, 6)
				if math.abs(cut.roll) > 0.35 then -- a steep one ends in the ground
					local side = way:Cross(UP) * (if cut.back then 1 else -1)
					Impact.scratch(root.Position + (way + side).Unit * reach * 0.85, way, WHITE)
				end
			end)
			if last then
				task.wait(cut.sweep * 0.7)
				local spot = root.Position + way * reach
				Vfx.streaks({ hot = WHITE, glow = info.glow }, spot, 8 * size, 12)
				local foot = Ground.point(root.Position.X, root.Position.Z, 0.3)
				for _, bar in Vfx.ring(foot, 3 * size, 0.5, WHITE, 0.35) do -- the ground feels it
					Vfx.tween(bar, 0.32, {
						CFrame = bar.CFrame.Rotation + foot + (bar.Position - foot) * 2.6,
						Size = bar.Size * Vector3.new(2.6, 0.4, 0.3),
						Transparency = 1,
					})
				end
			end
		end)
	end
end

-- Special plain hits: see Powers.Hits. fell: how far, for a slam.
function Show.special(
	kind: string,
	style: string,
	root: BasePart,
	way: Vector3,
	size: number,
	fell: number
)
	local info = Powers.Styles[style]
	local character = root.Parent :: Model
	local look = { hot = info.hot, glow = info.glow }
	local side = way:Cross(UP)
	local reach = info.attack.range * 0.7 * size
	local dark = info.glow:Lerp(Color3.new(), 0.6)
	-- an upright crescent before the body: `from` and `to` as the clock hand goes, over the top
	local function crescent(wide: number, thick: number, down: boolean, far: number?)
		local at = CFrame.lookAlong(root.Position + UP * 0.8 * size, way)
			* CFrame.Angles(0, 0, math.pi / 2)
		local arc = if down then -wide else wide
		local r = far or reach
		Vfx.slash(at, r, arc, thick, info.hot, 0.28, 0.1, root)
		Vfx.slash(at, r + 0.8 * size, arc, thick * 0.35, WHITE, 0.36, 0.1, root)
		Vfx.slash(at, r - 0.9 * size, arc, thick * 0.6, dark, 0.22, 0.1, root)
		task.delay(0.17, Vfx.strokes, at, r, arc * 0.8, info.hot, 7)
	end
	if kind == "up" or kind == "heavy" then
		Body.act(character, "Up", way)
		task.delay(0.09, function()
			Impact.scratch(root.Position + way * reach * 0.7, way, WHITE)
			crescent(2.8, 1.9 * size, true)
			Vfx.rise(look, root.Position + way * reach, 4, 10, 0.18)
			if kind == "heavy" then
				local foot = Ground.point(root.Position.X, root.Position.Z, 0.4)
				Vfx.cracks(look, foot + way * reach * 0.6, 7, 5)
				Impact.ground(foot + way * reach * 0.7, 5, 14)
			end
		end)
	elseif kind == "stab" or kind == "dash" then
		Body.act(character, "Stab", way)
		task.delay(if kind == "dash" then 0.03 else 0.08, function()
			local from = root.Position + way * 2 * size + UP * 0.6
			local tip = from + way * info.attack.range * 1.3 * size
			for index, tint in { info.hot, WHITE, dark } do
				local line = Vfx.sliver(
					CFrame.lookAlong(from, way) + side * (index - 2) * 0.5,
					Vector3.new(0.9, 0.9, 2) / index,
					tint,
					0.32
				)
				Vfx.tween(line, 0.09, {
					CFrame = CFrame.lookAlong(from:Lerp(tip, 0.5), way),
					Size = Vector3.new(1.1 / index, 1.1 / index, (tip - from).Magnitude * 1.3),
				})
				task.delay(0.13, Vfx.tween, line, 0.18, { Size = Vector3.new(0.04, 0.04, 12) })
			end
			Vfx.hoop(from + way * 3, way, 3.4 * size, WHITE, 0.26)
			Vfx.hoop(from + way * 7, way, 2.2 * size, info.hot, 0.3)
		end)
	elseif kind == "leap" then
		Body.act(character, "Leap", way)
		dust(root.Position - UP * 2.6, 4, 5)
		task.delay(0.2, function()
			crescent(3, 2.1 * size, false)
			Impact.ground(root.Position + way * reach, 4, 10)
		end)
	elseif kind == "spike" then
		Body.act(character, "Spike", way)
		task.delay(0.09, crescent, 3, 2 * size, false, reach * 1.1)
	elseif kind == "slam" then
		local hard = math.clamp(fell / 14, 0.7, 1.6)
		local foot = Ground.point(root.Position.X, root.Position.Z, 0.4)
		local wide = Powers.Hits.slam.radius * size
		Body.act(character, "Slam", way)
		for _, bar in Vfx.ring(foot, 2.6, 1.3, info.hot, 0.45) do
			Vfx.tween(bar, 0.4, {
				CFrame = bar.CFrame.Rotation + foot + (bar.Position - foot) * (wide / 2.6),
				Size = bar.Size * Vector3.new(wide / 2.6, 1, 0.3),
				Transparency = 1,
			})
		end
		Vfx.cracks(look, foot, wide * 0.9, 6)
		Vfx.streaks(look, foot, 8 * hard, 12)
		Impact.ground(foot, wide * 0.7, 18)
		dust(foot, wide * 0.6, 8)
		Units.hop(foot, wide * 1.6, 2.5 * hard)
		Sounds.play("Slam", foot)
	end
end

-- The button is held: light is drawn into the hand, and a star says that it is full.
function Show.gather(root: BasePart, info: any, seconds: number)
	local character = root.Parent :: Model
	local hand = (character:FindFirstChild("RightHand") or root) :: BasePart
	for index = 1, 9 do
		task.delay(index / 9 * seconds, function()
			if Body.doing(character) ~= "Gather" then
				return
			end
			local out =
				Vector3.new(math.random() - 0.5, math.random() - 0.3, math.random() - 0.5).Unit
			local bit = Vfx.sliver(
				CFrame.lookAlong(hand.Position + out * 5, -out),
				Vector3.new(0.2, 0.2, 1.6),
				if index % 2 == 0 then WHITE else info.glow,
				0.22
			)
			Vfx.tween(bit, 0.2, {
				CFrame = CFrame.lookAlong(hand.Position, -out),
				Size = Vector3.new(0.05, 0.05, 0.4),
			})
		end)
	end
	Vfx.during(
		seconds + 0.2,
		function(share) -- a ring on the ground closes in: when it is shut, let go
			if Body.doing(character) ~= "Gather" then
				return
			end
			if math.random() < 0.35 then
				local angle, far = math.random() * math.pi * 2, 7 * (1 - share) + 1.6
				local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
				local foot =
					Ground.point(root.Position.X + out.X * far, root.Position.Z + out.Z * far, 0.4)
				local bit = Vfx.sliver(
					CFrame.lookAlong(foot, out:Cross(UP)),
					Vector3.new(0.18, 0.18, 1.8),
					info.glow,
					0.3
				)
				Vfx.tween(bit, 0.28, { CFrame = bit.CFrame + UP * (1 + 3 * share) })
			end
		end
	)
	task.delay(seconds, function()
		if Body.doing(character) == "Gather" then
			for turn = 0, 1 do
				local ray = Vfx.sliver(
					CFrame.lookAt(hand.Position, workspace.CurrentCamera.CFrame.Position)
						* CFrame.Angles(0, 0, turn * math.pi / 2)
						* CFrame.Angles(math.pi / 2, 0, 0),
					Vector3.one * 0.3,
					WHITE,
					0.24
				)
				Vfx.tween(ray, 0.1, { Size = Vector3.new(0.35, 0.35, 6) })
			end
			Vfx.blink(character, info.hot, 0.2)
			Sounds.play("Perfect", nil, 0.1, 1.5)
		end
	end)
end

-- A blow is stopped by a raised weapon; `perfect`: just in time, and turned back.
function Show.blocked(data: any, perfect: boolean)
	local root = Show.rootOf(data.user)
	if not root or not near(root.Position, 140) then
		return
	end
	local way = Vector3.new(data.x - root.Position.X, 0, data.z - root.Position.Z)
	way = if way.Magnitude > 0.1 then way.Unit else root.CFrame.LookVector
	local at = root.Position + way * 2 + UP * 0.5
	local blue = { hot = WHITE, glow = rgb(120, 200, 255) }
	Vfx.hoop(at, way, if perfect then 6.5 else 3, if perfect then WHITE else blue.glow, 0.3)
	Vfx.streaks(blue, at, if perfect then 8 else 4, if perfect then 12 else 5)
	if perfect then
		local spark = Vfx.ball(at, 1.5, WHITE, 0.2)
		Vfx.tween(spark, 0.2, { Size = Vector3.one * 7, Transparency = 1 })
	end
	Sounds.play(if perfect then "Perfect" else "Block", at, 0.06)
end

function Show.ghostOf(character: Model, color: Color3, seconds: number)
	ghost(character, color, seconds)
end

-- Someone else's plain hit.
function Show.swing(data: any)
	local root = Show.rootOf(data.user)
	if root and near(root.Position, 140) then
		local way = Vector3.new(data.dx, 0, data.dz)
		if data.kind and data.kind ~= "air" then
			Show.special(data.kind, data.style, root, way, data.size, 12)
		else
			Show.attack(data.style, root, way, data.size, data.step)
		end
	end
end

-- A dash, with thin trails from hands and feet.
local TRAILED = { "LeftHand", "RightHand", "LeftFoot", "RightFoot" }
local TRAILED_BLOCKY = { "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
local KICKED = { rgb(104, 74, 48), rgb(28, 24, 24), WHITE } -- what a start throws back: brown, black, white
function Show.dashed(root: BasePart, way: Vector3, slide: boolean?, air: boolean?)
	local character = root.Parent :: Model
	local size = character:GetScale()
	if slide then -- low on the ground, with dust instead of a ring
		Body.act(character, "Slide", way)
		dust(root.Position - UP * 2.6, 5, 6)
	elseif air then -- through a ring, with thin lines along the body, then a long glide
		Vfx.hoop(root.Position + way, way, 5, WHITE, 0.3)
		Body.dash(character, way, true)
		for index = 1, 7 do
			local angle = index / 7 * math.pi * 2
			local off = way:Cross(UP) * math.cos(angle) * 2.4 + UP * math.sin(angle) * 2.4
			local from = root.Position + off * size + way * math.random() * 2
			local line = Vfx.sliver(
				CFrame.lookAlong(from, way),
				Vector3.new(0.1, 0.1, 5),
				if index % 3 == 0 then KICKED[2] else WHITE,
				0.12
			)
			Vfx.tween(line, 0.12, {
				CFrame = CFrame.lookAlong(from - way * 5, way),
				Size = Vector3.new(0.03, 0.03, 8),
			})
		end
	else -- streaks across the way at the start, then sand
		Body.dash(character, way)
		local side = way:Cross(UP)
		for index = 1, 9 do
			local from = root.Position
				- way * (0.5 + math.random() * 1.5)
				+ UP * (math.random() * 2.4 - 2.4) * size
				+ side * (math.random() - 0.5) * 2
			local streak = Vfx.sliver(
				CFrame.lookAlong(from, side),
				Vector3.new(0.25, 0.25, 3),
				KICKED[index % 3 + 1],
				0.14
			)
			Vfx.tween(streak, 0.13, {
				CFrame = CFrame.lookAlong(from - way * 2, side),
				Size = Vector3.new(0.08, 0.08, 7 + math.random() * 4),
			})
		end
		Vfx.clouds(root, 2.6 * size, Vfx.soil(root.Position), 0.34)
	end
	local lasts = if air then Powers.Dash.glide else 0.26
	for _, name in if character:FindFirstChild("LeftHand") then TRAILED else TRAILED_BLOCKY do
		local limb = character:FindFirstChild(name)
		if not limb then
			continue
		end
		local high, low = Instance.new("Attachment"), Instance.new("Attachment")
		high.Position, low.Position = Vector3.yAxis * 0.16, Vector3.yAxis * -0.16
		high.Parent, low.Parent = limb, limb
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = high, low
		trail.FaceCamera = true
		trail.LightEmission = 0.8
		trail.Lifetime = 0.22
		trail.Transparency = NumberSequence.new(0.15, 1)
		trail.WidthScale = NumberSequence.new(1, 0.1)
		trail.Parent = limb
		task.delay(lasts, function()
			trail.Enabled = false
		end)
		for _, each in { high, low, trail } :: { Instance } do
			task.delay(lasts + 0.3, each.Destroy, each)
		end
	end
end

-- Someone else's dash.
function Show.othersDash(data: any)
	local root = Show.rootOf(data.user)
	if root and near(root.Position, 140) then
		Show.dashed(root, Vector3.new(data.dx, 0, data.dz), data.slide, data.air)
		Sounds.play("Dash", root.Position)
	end
end

-- A player hit by the last of a row: everyone sees the body bend, `fly` moves it (only the own).
function Show.thrown(data: any, fly: (BasePart, Vector3) -> ())
	local root = Show.rootOf(data.user)
	if root and near(root.Position, 160) then
		Vfx.blink(root.Parent :: Model, rgb(255, 44, 52), 0.2)
		Body.move(root.Parent :: Model, "Thrown", true)
		if data.user == Players.LocalPlayer.UserId then
			fly(root, Vector3.new(data.dx, 0, data.dz))
		end
	end
end

-- Two weapons meet: a white spark, a flat cross of light and the ring of metal.
function Show.clash(data: any)
	local at = Ground.point(data.x, data.z, 3.6)
	if not near(at, 160) then
		return
	end
	local look = { hot = Color3.fromRGB(255, 236, 160), glow = Color3.fromRGB(255, 170, 60) }
	Vfx.streaks(look, at, 7, 12)
	local spark = Vfx.ball(at, 1.6, WHITE, 0.16)
	Vfx.tween(spark, 0.16, { Size = Vector3.one * 5, Transparency = 1 })
	Sounds.play("Clash", at)
end

function Show.move(data: any)
	if data.move == "DashCut" and data.user == Players.LocalPlayer.UserId then
		return -- shown with the key press already, because it carries the player
	end
	local at = Ground.point(data.atX, data.atZ)
	if not near(at, 230) then
		return
	end
	local info = table.clone(Powers.Moves[data.move])
	info.user, info.prey = data.user, data.prey
	MOVES[data.move]({
		at = at,
		from = Ground.point(data.x, data.z),
		way = Vector3.new(data.dx, 0, data.dz),
		size = data.size or 1,
		look = { hot = info.colors[1]:Lerp(WHITE, 0.4), glow = info.colors[1] },
		info = info,
	})
	if data.user ~= Players.LocalPlayer.UserId then
		local root = Show.rootOf(data.user)
		if root then
			Body.move(root.Parent :: Model, data.move)
		end
	else
		local heavy = data.move == "Stomp" or data.move == "BigFist"
		task.delay(info.delay, Show.shake, if heavy then 0.4 else 0.25)
	end
end

-- What every finishing move shares: shards of light circle the hero, closer and faster, the ground
-- cracks and trembles, then everything holds its breath for a moment before the blast.
local function buildUp(s: Stage, color: Color3, land: number)
	local hush = land - 0.32
	local shards: { Part } = {}
	for index = 1, 18 do
		shards[index] = Vfx.sliver(
			CFrame.new(s.from),
			Vector3.one * 0.1,
			if index % 3 == 0 then WHITE else color,
			land
		)
	end
	during(land - 0.02, function(share)
		local now = share * land
		local near_ = smooth(now / hush) -- 0 far out, 1 at the body
		local left = 1 - smooth((now - hush) / 0.12)
		for index, shard in shards do
			local angle = index * 2.4 + now * now * 2.6
			local far = 15 * (1 - near_) + 2.4
			local up = 0.6 + (index * 0.618 % 1) * (7 - 3 * near_)
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
			shard.CFrame = CFrame.lookAlong(s.from + out * far + UP * up, out:Cross(UP))
			shard.Size = Vector3.new(0.22, 0.22, 1.2 + 2.6 * near_) * math.max(left, 0.02)
		end
	end)
	for beat = 1, 4 do
		task.delay(hush * math.sqrt(beat / 4) - 0.1, function()
			Vfx.cracks({ hot = WHITE, glow = color }, s.from, 5 + beat * 2.5, 3 + beat)
			if s.mine then
				Show.shake(0.12 * beat)
			end
			for _, bar in Vfx.ring(s.from + UP * 0.4, 16, 0.5, color, 0.36) do -- inward
				Vfx.tween(bar, 0.34, {
					CFrame = bar.CFrame.Rotation + s.from + UP,
					Size = Vector3.one * 0.1,
				}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			end
		end)
	end
end

function Show.ult(data: any)
	local ult = ULTS[data.ult]
	local at = Ground.point(data.x, data.z)
	if not ult or not near(at, 330) then
		return
	end
	local way = Vector3.new(data.dx, 0, data.dz)
	local land, length = Powers.ultTime(data.ult)
	local stage: Stage = {
		at = at,
		from = Ground.point(data.fx, data.fz),
		way = way,
		side = way:Cross(UP),
		user = data.user,
		foes = data.foes,
		mine = data.user == Players.LocalPlayer.UserId,
	}
	if stage.mine then
		film(
			glide(stage, ult.view, land, length),
			stage.at,
			land,
			length,
			ult.calm,
			ult.hit,
			ult.night
		)
		task.delay(0.35, Show.shout, ult.words, ult.color, Powers.Ults[data.ult].icon)
		local root = Show.rootOf(data.user)
		if root then -- stands still for the film
			root.Anchored = true
			-- on the ground, also when it was called out in the middle of a jump
			local tall = 3 * (root.Parent :: Model):GetScale()
			root.CFrame = CFrame.lookAlong(stage.from + UP * tall, way)
			task.delay(length - 0.2, function()
				root.Anchored = false
			end)
		end
	end
	if data.ult ~= "GiantYou" and data.ult ~= "BlackSun" then
		Sounds.play("UltCharge", if stage.mine then nil else stage.from) -- those two have their own
	end
	local hero = Show.rootOf(data.user)
	if hero then
		Body.move(hero.Parent :: Model, data.ult)
	end
	Vfx.rise({ hot = WHITE, glow = ult.color }, stage.from, 20, 40, land - 0.3)
	buildUp(stage, ult.color, land)
	ult.run(stage)
end

return Show
