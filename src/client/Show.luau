--!strict
-- What the players' attacks look like: the plain hit, each move, and the finishing moves, which
-- are little films. The server decides what is hit and when (server/Fight.luau, Powers.ultTime);
-- this only draws. Everyone near sees the effects, only the one who does it gets the camera.
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Ground = require(ReplicatedStorage.Shared.Ground)
local Powers = require(ReplicatedStorage.Shared.Powers)
local Body = require(script.Parent.Body)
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

-- Runs `step` every frame with how far along it is, 0 to 1.
local function during(seconds: number, step: (number) -> ())
	local begun = os.clock()
	local link: RBXScriptConnection
	link = RunService.PreRender:Connect(function()
		local share = math.min(1, (os.clock() - begun) / seconds)
		step(share)
		if share >= 1 then
			link:Disconnect()
		end
	end)
end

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
do
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.LightInfluence = 0
	gui.CanvasSize = Vector2.new(512, 256)
	gui.Parent = wall
	local sheet = Instance.new("Frame")
	sheet.Size = UDim2.fromScale(1, 1)
	sheet.BorderSizePixel = 0
	sheet.BackgroundColor3 = WHITE
	sheet.Parent = gui
	paint.Parent = sheet
end

local function paintSky(from: Pair, to: Pair, share: number)
	local top, low = from[1]:Lerp(to[1], share), from[2]:Lerp(to[2], share)
	paint.Color = ColorSequence.new(top, low)
	local light = top:Lerp(low, 0.5):Lerp(WHITE, 0.15)
	Lighting.Ambient, Lighting.OutdoorAmbient = light, light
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
			elseif each.Name == "Trees" then
				look(each:GetChildren())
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
	local signs: { BillboardGui } = {}
	local camps = map and map:FindFirstChild("Camps")
	for _, camp in if camps then camps:GetChildren() else {} do
		local spot = camp:GetAttribute("At")
		if typeof(spot) == "CFrame" and (spot.Position - at).Magnitude < 220 then
			for _, each in camp:GetDescendants() do
				if each:IsA("BillboardGui") and each.Enabled then
					each.Enabled = false
					table.insert(signs, each)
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

-- The arms go up while the power gathers and come down with the hit.
local function pose(character: Model, land: number): () -> ()
	local begun = os.clock()
	local joints = {}
	for _, each in character:GetDescendants() do
		local side = string.match(each.Name, "^(%a+) ?Shoulder$")
		if side and (each:IsA("Motor6D") or each:IsA("AnimationConstraint")) then
			table.insert(joints, { joint = each :: any, side = if side == "Right" then 1 else -1 })
		end
	end
	local link = RunService.PreSimulation:Connect(function()
		local now = os.clock() - begun
		local up = smooth(now / 0.4) * 2.75
		local down = smooth((now - land + 0.12) / 0.14) * 1.5
		for _, each in joints do
			each.joint.Transform = if string.find(each.joint.Name, " ")
				then CFrame.Angles(0, 0, each.side * (up - down)) -- the blocky body's joints lie sideways
				else CFrame.Angles(up - down, 0, each.side * 0.25)
		end
	end)
	return function()
		link:Disconnect()
	end
end

-- A white line round someone, and light on them, so they stand out from the sky.
local function shine(who: Model, seconds: number)
	local line = Instance.new("Highlight")
	line.FillTransparency = 1
	line.OutlineColor = WHITE
	line.DepthMode = Enum.HighlightDepthMode.Occluded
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
	local rest = if character then pose(character, land) else nil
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
		if rest then
			rest()
		end
		putBack()
		Show.film(false)
	end
	Show.film(true)
	paintSky(calm, hit, 0)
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
		if turn <= 0 and night then
			paintSky(calm, night, smooth(now / (land * 0.85)))
		elseif turn > 0 and turn < 1.5 then
			paintSky(night or calm, hit, math.min(turn, 1))
		end
		if now >= length and finish then
			finish()
		end
	end)
end

-- People --------------------------------------------------------------------------------------

-- A still copy of a player, only on this screen.
local function copyOf(user: number, seconds: number): Model?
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
			each.Anchored, each.CanCollide, each.CanQuery, each.CanTouch = true, false, false, false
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

-- The Giant's own fist, but huge, knuckles forward.
local function fist(at: CFrame, wide: number, seconds: number): { BasePart }
	local model = (ReplicatedStorage :: any).GearModels[Config.Gear.Fist .. "R"]:Clone() :: Model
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
	for _, each in character:GetChildren() do
		if each:IsA("BasePart") and each.Name ~= "HumanoidRootPart" then
			local copy = each:Clone()
			for _, inside in copy:GetChildren() do
				if not inside:IsA("DataModelMesh") then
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
						Show.shake(if last then 0.7 else 0.2)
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
		for each = 0, info.times - 1 do
			task.delay(info.delay + each * info.every, function()
				for _ = 1, 3 do
					local angle, far = math.random() * 6.3, math.random() * info.radius
					local at = Ground.point(
						move.at.X + math.cos(angle) * far,
						move.at.Z + math.sin(angle) * far
					)
					local beam = Vfx.bar(
						at,
						at + UP * 22,
						1.5,
						if math.random() < 0.5 then move.look.hot else move.look.glow,
						0.35,
						0.2
					)
					Vfx.tween(beam, 0.33, { Size = Vector3.new(0.05, 0.05, 22) })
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

local function look(at: Vector3, to: Vector3): CFrame
	return CFrame.lookAt(at, to)
end

-- Low behind the hero, who stands large at the side of the picture while it all goes off ahead.
local function behind(s: Stage, till: number, back: number, aside: number, high: number): Shot
	local eye = s.from - s.way * back + s.side * aside
	return {
		till = till,
		from = look(eye + UP * 3.5, s.at + UP * high),
		to = look(eye - s.way * 5 + s.side * aside * 0.25 + UP * 6, s.at + UP * high),
	}
end

-- Close on the hero's face, sliding past.
local function face(s: Stage, till: number): Shot
	local head = s.from + UP * 5.5
	return {
		till = till,
		from = look(head + s.way * 14 + s.side * 6 - UP * 2, head + UP),
		to = look(head + s.way * 11 - s.side * 3 - UP * 3, head + UP * 1.5),
		view = 55,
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
	film: (Stage) -> { Shot },
	run: (Stage) -> (),
}
local ULTS: { [string]: Ult } = {
	SkyCut = {
		words = "SKY CUT!",
		color = rgb(255, 170, 214),
		calm = { rgb(60, 16, 110), rgb(236, 92, 170) },
		hit = { rgb(255, 96, 170), rgb(255, 206, 150) },
		film = function(s)
			return { face(s, 1.1), behind(s, 9, 13, 9, 8) }
		end,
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
		film = function(s)
			return {
				{
					till = 1.35,
					from = look(s.from + s.way * 16 + s.side * 4 + UP * 3, s.from + UP * 5),
					to = look(s.from + s.way * 62 + s.side * 14 + UP * 5, s.from + UP * 34),
				},
				{
					till = 9,
					from = look(s.at + s.way * 58 + s.side * 22 + UP * 7, s.at + UP * 38),
					to = look(s.at + s.way * 64 + s.side * 26 + UP * 12, s.at + UP * 22),
				},
			}
		end,
		run = function(s)
			local giant = copyOf(s.user, Powers.Ult.length + 0.4)
			local gear = giant and giant:FindFirstChild("Gear")
			if gear then -- a staff as tall as a house would hide the face
				gear:Destroy()
			end
			dust(s.from, 16, 10)
			task.delay(1.35, shadow, s.at, WIDE * 0.6, LAND - 1.35)
			if giant then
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
	StarFall = {
		words = "STAR FALL!",
		color = rgb(190, 225, 255),
		calm = { rgb(14, 10, 66), rgb(86, 60, 214) },
		hit = { rgb(70, 40, 200), rgb(130, 214, 255) },
		film = function(s)
			local top = s.from - s.way * 26 + UP * 62
			return {
				face(s, 0.75),
				{ till = 1.35, from = look(top, s.at), to = look(top + UP * 12, s.at) },
				behind(s, 9, 15, -10, 9),
			}
		end,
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
	BubblePop = {
		words = "BUBBLE POP!",
		color = rgb(130, 235, 255),
		calm = { rgb(12, 96, 170), rgb(110, 226, 232) },
		hit = { rgb(255, 120, 200), rgb(255, 226, 170) },
		film = function(s)
			return { face(s, 0.6), behind(s, 9, 15, 10, 8) }
		end,
		run = function(s)
			local tints = {
				rgb(130, 235, 255),
				rgb(255, 170, 230),
				rgb(190, 255, 170),
				rgb(255, 235, 140),
			}
			Units.lift(s.at, WIDE, 16, 0.5, LAND)
			local function bubble(at: Vector3, wide: number, tint: Color3, up: number)
				local ball = Vfx.ball(at, 0.5, tint, LAND, 0.55, Enum.Material.Glass)
				local gleam = Vfx.ball(at, 0.2, WHITE, LAND, 0.1)
				during(LAND - 0.02, function(share)
					local grow = smooth(share * 2.6) * wide
					local rise = smooth((share * LAND - 0.5) / 1.1) * up
					local spot = at
						+ UP * (rise + grow * 0.45)
						+ s.side * math.sin(share * 7 + at.X) * 0.8
					ball.Size, ball.Position = Vector3.one * math.max(grow, 0.1), spot
					gleam.Size, gleam.Position =
						Vector3.one * math.max(grow * 0.14, 0.05),
						spot + Vector3.new(-0.2, 0.3, -0.2) * grow
				end)
				task.delay(LAND, function()
					local look_ = { hot = WHITE, glow = tint, shot = "glob" }
					Vfx.streaks(look_, at + UP * up, wide * 1.6, 9)
				end)
			end
			for index, foe in s.foes do
				bubble(Ground.point(foe.x, foe.z), 9, tints[index % 4 + 1], 14)
			end
			for index = 1, 12 do
				local angle, far = index * 2.4, WIDE * (0.3 + math.random() * 0.6)
				bubble(
					Ground.point(s.at.X + math.cos(angle) * far, s.at.Z + math.sin(angle) * far),
					3 + math.random() * 5,
					tints[index % 4 + 1],
					10 + math.random() * 16
				)
			end
			task.delay(LAND, Sounds.play, "BubblePop", if s.mine then nil else s.at)
			task.delay(LAND, bang, s, { hot = WHITE, glow = rgb(90, 215, 255), shot = "glob" }, 20)
		end,
	},
	CandyCrash = {
		words = "CANDY CRASH!",
		color = rgb(255, 150, 200),
		calm = { rgb(120, 40, 170), rgb(255, 140, 190) },
		hit = { rgb(255, 84, 130), rgb(255, 214, 90) },
		film = function(s)
			local eye = s.at - s.way * 54 + s.side * 24
			return {
				{
					till = 1.2,
					from = look(eye + UP * 5, s.at + UP * 70),
					to = look(eye + UP * 8, s.at + UP * 50),
				},
				behind(s, 9, 15, 10, 9),
			}
		end,
		run = function(s)
			local tints = Vfx.Bright
			local parts: { { part: Part, at: CFrame } } = {}
			local function block(size: Vector3, at: Vector3, tint: Color3, turn: CFrame?)
				local made = Vfx.effect("Part", size, CFrame.new(s.at + UP * 120), tint, LAND)
				made.Material = Enum.Material.SmoothPlastic
				table.insert(
					parts,
					{ part = made, at = CFrame.new(at) * (turn or CFrame.identity) }
				)
			end
			for stripe = -2, 2 do -- a striped paper donkey
				block(
					Vector3.new(10, 11, 4),
					Vector3.new(0, 0, stripe * 4),
					tints[(stripe + 2) % #tints + 1]
				)
			end
			for _, x in { -3.4, 3.4 } do
				for _, z in { -7.5, 7.5 } do
					block(Vector3.new(3, 9, 3), Vector3.new(x, -9, z), tints[2])
				end
			end
			block(
				Vector3.new(5, 12, 5),
				Vector3.new(0, 8, -10),
				tints[1],
				CFrame.Angles(-0.5, 0, 0)
			)
			block(Vector3.new(6, 6, 10), Vector3.new(0, 14, -15), tints[3])
			for _, x in { -2, 2 } do
				block(Vector3.new(1.6, 6, 1.6), Vector3.new(x, 19, -12), tints[4])
				block(Vector3.new(0.6, 1.8, 1.8), Vector3.new(x * 1.6, 15, -17), rgb(24, 24, 30))
			end
			during(LAND, function(share)
				local swing = math.sin(share * 9) * (1 - share) * 0.7
				local drop = smooth(math.clamp((share - 0.55) / 0.45, 0, 1)) ^ 1.6
				local middle = CFrame.new(s.at + UP * (62 * (1 - drop) + 14))
					* CFrame.lookAlong(Vector3.zero, s.side)
					* CFrame.Angles(0, 0, swing)
				for _, each in parts do
					each.part.CFrame = middle * each.at
				end
			end)
			task.delay(LAND, Sounds.play, "CandyCrash", if s.mine then nil else s.at)
			task.delay(LAND, function()
				bang(s, { hot = rgb(255, 226, 120), glow = rgb(255, 120, 190), shot = "toy" }, 20)
				Vfx.petals(s.at + UP * 4, WIDE, 50, tints, 2)
				for index = 1, 44 do -- sweets everywhere
					local angle, far = math.random() * 6.3, WIDE * math.random()
					local goal = Ground.point(
						s.at.X + math.cos(angle) * far,
						s.at.Z + math.sin(angle) * far,
						1
					)
					local sweet = Vfx.ball(
						s.at + UP * 8,
						1.6 + math.random() * 1.6,
						tints[index % #tints + 1],
						1.3,
						0,
						Enum.Material.SmoothPlastic
					)
					local high = 14 + math.random() * 22
					during(0.75, function(share)
						sweet.Position = (s.at + UP * 8):Lerp(goal, share)
							+ UP * math.sin(share * math.pi) * high
					end)
				end
			end)
		end,
	},
	ThunderDrum = {
		words = "THUNDER DRUM!",
		color = rgb(255, 236, 110),
		calm = { rgb(20, 24, 70), rgb(70, 96, 190) },
		hit = { rgb(60, 80, 220), rgb(255, 226, 110) },
		film = function(s)
			local eye = s.at + s.way * 50 + s.side * 36
			return {
				{
					till = 1,
					from = look(eye + UP * 34, s.at + UP * 26),
					to = look(eye + UP * 26, s.at + UP * 22),
				},
				behind(s, 9, 22, -12, 12),
			}
		end,
		run = function(s)
			local yellow, blue = rgb(255, 240, 130), rgb(120, 190, 255)
			local lie = CFrame.Angles(0, 0, math.pi / 2)
			local hang = s.at + UP * 40
			local drum: { Part } = {}
			for _, piece in
				{
					{ 14, 30, rgb(206, 58, 62), 0 },
					{ 1.6, 31.5, rgb(255, 200, 61), 6.6 },
					{ 1.6, 31.5, rgb(255, 200, 61), -6.6 },
					{ 0.8, 28, rgb(255, 246, 226), 7.4 },
					{ 0.8, 28, rgb(255, 246, 226), -7.4 },
				} :: { any }
			do
				local made = Vfx.effect(
					"Part",
					Vector3.new(piece[1], piece[2], piece[2]),
					CFrame.new(hang + UP * piece[4]) * lie,
					piece[3],
					Powers.Ult.length
				)
				made.Shape = Enum.PartType.Cylinder
				made.Material = Enum.Material.SmoothPlastic
				table.insert(drum, made)
			end
			local function bolt(to: Vector3, thick: number)
				local from = hang + Vector3.new(math.random(-8, 8), -8, math.random(-8, 8))
				for step = 1, 5 do
					local next = hang:Lerp(to, step / 5)
						+ (
							if step < 5
								then Vector3.new(math.random(-7, 7), 0, math.random(-7, 7))
								else Vector3.zero
						)
					Vfx.bar(from, next, thick, if step % 2 == 0 then WHITE else yellow, 0.24)
					from = next
				end
				Vfx.streaks({ hot = yellow, glow = blue }, to, 10, 8)
			end
			for beat, at in { LAND - 1.4, LAND - 0.7, LAND } do
				task.delay(at, function()
					for _, part in drum do -- the drum jumps
						local home = part.CFrame
						part.CFrame = home - UP * 5
						Vfx.tween(part, 0.3, { CFrame = home }, Enum.EasingStyle.Back)
					end
					for _, bar in Vfx.ring(hang - UP * 8, 14, 1.4, yellow, 0.5) do
						Vfx.tween(bar, 0.45, {
							CFrame = bar.CFrame + (bar.Position - hang) * Vector3.new(2, 0, 2),
							Transparency = 1,
						})
					end
					for index = 1, beat * 3 do
						local foe = s.foes[(index - 1) % math.max(#s.foes, 1) + 1]
						local angle = math.random() * 6.3
						local far = WIDE * math.random() * 0.9
						bolt(
							if foe and index <= #s.foes
								then Ground.point(foe.x, foe.z)
								else Ground.point(
									s.at.X + math.cos(angle) * far,
									s.at.Z + math.sin(angle) * far
								),
							0.8 + beat * 0.4
						)
					end
					Show.shake(0.5 + beat * 0.2)
					Sounds.play("ThunderDrum", if s.mine then nil else s.at)
				end)
			end
			task.delay(LAND, bang, s, { hot = yellow, glow = blue }, 16)
		end,
	},
	CloneWave = {
		words = "CLONE WAVE!",
		color = rgb(120, 200, 255),
		calm = { rgb(8, 40, 130), rgb(40, 160, 230) },
		hit = { rgb(0, 140, 210), rgb(150, 250, 226) },
		film = function(s)
			local eye = s.at + s.way * 48 + s.side * 34
			return {
				{
					till = 1.1,
					from = look(s.from + s.way * 14 + UP * 4, s.from - s.way * 30 + UP * 16),
					to = look(
						s.from + s.way * 26 + s.side * 6 + UP * 5,
						s.from - s.way * 20 + UP * 20
					),
				},
				{
					till = 9,
					from = look(eye + UP * 9, s.from + UP * 22),
					to = look(eye + s.way * 8 + UP * 15, s.at + UP * 10),
				},
			}
		end,
		run = function(s)
			local sea = { hot = WHITE, glow = rgb(70, 170, 255), shot = "glob" }
			local crowd = {}
			for index = 1, 16 do
				local copy = copyOf(s.user, Powers.Ult.length)
				if copy then
					copy:ScaleTo(copy:GetScale() * (1.6 + index % 3 * 0.5))
					table.insert(crowd, {
						model = copy,
						lane = ((index - 1) % 8 - 3.5) * 9,
						row = (index - 1) // 8,
						spin = math.random() * 6,
					})
				end
			end
			local foam: { Part } = {}
			for index = 1, 26 do
				local ball = Vfx.ball(
					s.from,
					7 + index % 4 * 2,
					if index % 3 == 0 then WHITE else rgb(70, 170, 255),
					Powers.Ult.length,
					0.15,
					Enum.Material.SmoothPlastic
				)
				table.insert(foam, ball)
			end
			local start = s.from - s.way * 74
			during(Powers.Ult.length - 0.4, function(share)
				local now = share * (Powers.Ult.length - 0.4)
				local run = smooth(now / LAND) * 0.75 + now / LAND * 0.25 -- reaches the middle at the hit
				local middle = start:Lerp(s.at, math.min(run, 1))
					+ s.way * math.max(0, now - LAND) * 30
				local tall = 26
					* math.min(1, now * 1.6)
					* (if now > LAND then math.max(0, 1 - (now - LAND) * 2) else 1)
				for index, each in crowd do
					local bob = math.sin(now * 9 + each.spin) * 2
					local spot = middle + s.side * each.lane + s.way * (each.row * 9)
					local up = tall * (1 - each.row * 0.3) + bob + 4
					each.model:PivotTo(
						CFrame.lookAlong(Ground.point(spot.X, spot.Z, up), s.way)
							* CFrame.Angles(
								-0.7 - math.sin(now * 7 + index) * 0.3,
								0,
								math.sin(now * 5 + each.spin) * 0.4
							)
					)
				end
				for index, ball in foam do
					local lane = (index / #foam - 0.5) * 78
					local curl = (index % 4) / 4
					local spot = middle + s.side * lane - s.way * (curl * 14)
					ball.Position = Ground.point(
						spot.X,
						spot.Z,
						tall * (1 - curl * 0.8) + math.sin(now * 8 + index) * 1.5
					)
				end
			end)
			Sounds.play("CloneWave", if s.mine then nil else s.from)
			task.delay(LAND, function()
				bang(s, sea, 26)
				dust(s.at, WIDE, 14)
			end)
		end,
	},
	BlackSun = {
		words = "BLACK SUN!",
		color = rgb(205, 130, 255),
		calm = { rgb(70, 24, 130), rgb(214, 92, 170) },
		night = { rgb(5, 1, 16), rgb(46, 8, 84) },
		hit = { rgb(90, 16, 190), rgb(255, 110, 190) },
		film = function(s)
			local far = s.at - s.way * 78 + s.side * 34
			local low = s.from - s.way * 13 + s.side * 6
			return {
				face(s, 1),
				{ -- from the grass, up past the hero, while it wakes
					till = 2.7,
					from = look(low + UP * 3, s.at + UP * 30),
					to = look(low - s.way * 9 + UP * 4, s.at + UP * 33),
				},
				{ -- far off: how big it has become
					till = 4.25,
					from = look(far + UP * 16, s.at + UP * 30),
					to = look(far - s.way * 12 + UP * 18, s.at + UP * 32),
				},
				behind(s, 9, 32, -14, 17),
			}
		end,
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

local backhand: { [BasePart]: boolean } = setmetatable({}, { __mode = "k" }) :: any

-- A plain hit. `to` is where the foe is, for the wizard's star.
function Show.attack(style: string, root: BasePart, way: Vector3, size: number, to: Vector3?)
	local info = Powers.Styles[style]
	if style == "Wizard" then
		local from = root.Position + way * 2 + UP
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
		return
	end
	local flip = if math.random() < 0.5 then 1 else -1
	local roll = flip * (0.25 + math.random() * 0.4)
	local turn = CFrame.lookAlong(root.Position, way) * CFrame.Angles(0, 0, roll)
	if style == "Sword" then -- the blade and its light go round together, to and fro
		local back = backhand[root] == true
		backhand[root] = not back
		Body.swing(root.Parent :: Model, roll, back)
		task.delay(Body.Wind, function()
			Vfx.slash(
				turn.Rotation + root.Position + UP * 0.8 * size,
				info.attack.range * 0.7 * size,
				if back then -2.4 else 2.4,
				1.1 * size,
				info.hot,
				0.24,
				Body.Sweep,
				root
			)
		end)
		return
	end
	Vfx.slash(turn, info.attack.range * 0.75 * size, 2.2, 1.1 * size, info.hot, 0.22)
end

-- Someone else's sword cut.
function Show.swing(data: any)
	local root = Show.rootOf(data.user)
	if root and near(root.Position, 140) then
		Show.attack("Sword", root, Vector3.new(data.dx, 0, data.dz), data.size)
	end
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
		task.delay(info.delay, Show.shake, if heavy then 0.9 else 0.45)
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
	local from = at - way * Powers.Ult.ahead
	local stage: Stage = {
		at = at,
		from = Ground.point(from.X, from.Z),
		way = way,
		side = way:Cross(UP),
		user = data.user,
		foes = data.foes,
		mine = data.user == Players.LocalPlayer.UserId,
	}
	if stage.mine then
		film(ult.film(stage), stage.at, land, length, ult.calm, ult.hit, ult.night)
		task.delay(0.35, Show.shout, ult.words, ult.color, Powers.Ults[data.ult].icon)
		local root = Show.rootOf(data.user)
		if root then -- stands still for the film
			root.Anchored = true
			root.CFrame = CFrame.lookAlong(root.Position, way)
			task.delay(length - 0.2, function()
				root.Anchored = false
			end)
		end
	end
	if data.ult ~= "GiantYou" and data.ult ~= "CloneWave" and data.ult ~= "BlackSun" then
		Sounds.play("UltCharge", if stage.mine then nil else stage.from) -- those three have their own
	end
	Vfx.rise({ hot = WHITE, glow = ult.color }, stage.from, 20, 40, land - 0.3)
	ult.run(stage)
end

return Show
