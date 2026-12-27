--!strict
-- What the players' attacks look like: the plain hit, each move, and the finishing moves, which
-- are little films. The server decides what is hit and when (server/Fight.luau, Powers.Ult.windup);
-- this only draws. Everyone near sees the effects, only the one who does it gets the camera.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ground = require(ReplicatedStorage.Shared.Ground)
local Powers = require(ReplicatedStorage.Shared.Powers)
local Sounds = require(script.Parent.Sounds)
local Units = require(script.Parent.Units)
local Vfx = require(script.Parent.Vfx)

local Show = {}
-- Set by the main script.
Show.shake = function(_amount: number) end
Show.film = function(_on: boolean) end -- hides the screens during a film
Show.shout = function(_words: string, _color: Color3) end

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

-- The sky -------------------------------------------------------------------------------------

local mood = Instance.new("ColorCorrectionEffect")
mood.Name = "FilmMood"
mood.Parent = Lighting

local function sky(tint: Color3, dark: number, seconds: number)
	TweenService:Create(
		mood,
		TweenInfo.new(seconds),
		{ TintColor = tint, Brightness = -dark, Contrast = 0.1, Saturation = 0.15 }
	):Play()
end

local function clearSky(seconds: number)
	local plain = { TintColor = WHITE, Brightness = 0, Contrast = 0, Saturation = 0 }
	TweenService:Create(mood, TweenInfo.new(seconds), plain):Play()
end

-- One frozen, colourless moment on the hit, then a flash.
local function freeze()
	mood.Saturation, mood.Contrast, mood.Brightness = -1, 1.2, 0.1
	task.delay(0.11, function()
		mood.Saturation, mood.Contrast, mood.Brightness = 0.2, 0.2, 0.55
		clearSky(0.6)
	end)
end

-- The camera ----------------------------------------------------------------------------------

type Shot = { till: number, from: CFrame, to: CFrame, view: number? }
local filming = 0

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
	Units.hideClones = true
	return function()
		Units.hideClones = false
		for _, part in gone do
			part.LocalTransparencyModifier = 0
		end
	end
end

local function film(shots: { Shot }, at: Vector3)
	local camera = workspace.CurrentCamera
	filming += 1
	local mine, begun, view = filming, os.clock(), camera.FieldOfView
	local length = Powers.Ult.length
	local putBack = clearView(at, 85)
	Show.film(true)
	camera.CameraType = Enum.CameraType.Scriptable
	RunService:BindToRenderStep("Film", Enum.RenderPriority.Camera.Value, function()
		local now, start = os.clock() - begun, 0
		for _, shot in shots do
			if now < shot.till then
				local share = smooth((now - start) / (shot.till - start))
				camera.CFrame = above(shot.from:Lerp(shot.to, share), at)
				camera.FieldOfView = shot.view or 70
				break
			end
			start = shot.till
		end
		if now >= length or filming ~= mine then
			RunService:UnbindFromRenderStep("Film")
			camera.CameraType = Enum.CameraType.Custom
			camera.FieldOfView = view
			local human = Players.LocalPlayer.Character
				and Players.LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
			if human then
				camera.CameraSubject = human
			end
			putBack()
			Show.film(false)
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

-- A big blocky fist, knuckles forward.
local function fist(at: CFrame, wide: number, color: Color3, seconds: number): { Part }
	local parts = {}
	local function block(size: Vector3, off: Vector3, tint: Color3)
		local made = Vfx.effect("Part", size * wide, at * CFrame.new(off * wide), tint, seconds)
		made.Material = Enum.Material.SmoothPlastic
		table.insert(parts, made)
	end
	block(Vector3.new(1, 0.8, 0.9), Vector3.zero, color)
	for finger = -1.5, 1.5 do
		block(
			Vector3.new(0.23, 0.42, 0.3),
			Vector3.new(finger * 0.25, 0.12, -0.52),
			color:Lerp(WHITE, 0.25)
		)
	end
	block(Vector3.new(0.3, 0.3, 0.7), Vector3.new(-0.5, -0.1, -0.25), color:Lerp(WHITE, 0.15))
	block(Vector3.new(0.75, 0.6, 0.6), Vector3.new(0, 0, 0.7), rgb(255, 200, 61))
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

local MOVES: { [string]: (Move) -> () } = {
	DashCut = function(move)
		local long = move.info.long
		local low, high = move.from + UP * 3, move.from + move.way * long + UP * 3
		for index, lane in { 0, -2.6, 2.6 } do
			local side = move.way:Cross(UP) * lane
			local bar = Vfx.bar(
				low + side,
				high + side,
				if index == 1 then 1.2 else 0.4,
				if index == 1 then WHITE else move.look.glow,
				0.45
			)
			Vfx.tween(
				bar,
				0.42,
				{ Size = bar.Size * Vector3.new(0.05, 0.05, 1.1), Transparency = 0.6 }
			)
		end
		Vfx.petals(
			move.from + move.way * long / 2 - UP * 2,
			12,
			16,
			{ move.look.hot, move.look.glow, WHITE },
			0.9
		)
		Sounds.play("Swing", move.from)
		Sounds.play("Hit", high)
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
				Sounds.play("Swing", at)
			end)
		end
	end,
	Stomp = function(move)
		task.delay(move.info.delay, function()
			local reach = move.info.radius * move.size
			Vfx.burst(move.look, move.from, reach, 14)
			dust(move.from, reach, 10)
			Sounds.play("KnockedOut", move.from)
		end)
	end,
	BigFist = function(move)
		local reach = move.info.radius * move.size
		local over = CFrame.lookAlong(move.at + UP * 34, -UP, move.way)
		local parts = fist(over, reach * 1.1, rgb(255, 176, 120), 0.95)
		for _, part in parts do
			Vfx.tween(
				part,
				move.info.delay,
				{ CFrame = part.CFrame - UP * (34 - reach * 0.5) },
				Enum.EasingStyle.Quad,
				Enum.EasingDirection.In
			)
		end
		task.delay(move.info.delay, function()
			Vfx.burst(move.look, move.at, reach * 1.1, 16)
			dust(move.at, reach, 8)
			Sounds.play("KnockedOut", move.at)
			Sounds.play("Hit", move.at)
		end)
	end,
	StarDrop = function(move)
		Vfx.ring(move.at + UP * 0.4, move.info.radius, 0.7, move.look.glow, move.info.delay + 0.1)
		star(move.at, 7, move.look, move.info.delay, function()
			Vfx.burst(move.look, move.at, move.info.radius, 6)
			Sounds.play("KnockedOut", move.at)
		end)
		Sounds.play("Swing", move.from)
	end,
	MagicRing = function(move)
		local info = move.info
		local lasts = info.delay + info.times * info.every
		circle(move.at, info.radius, move.look, lasts)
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
				Sounds.play("Hit", move.at, 0.1)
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

local function bang(stage: Stage, colors: Vfx.Look, rocks: number)
	if stage.mine then
		freeze()
	end
	Vfx.burst(colors, stage.at, WIDE * 0.8, rocks)
	Show.shake(1.8)
	Sounds.play("KnockedOut", stage.at)
	Sounds.play("Hit", stage.at)
end

local ULTS: { [string]: { words: string, color: Color3, film: (Stage) -> { Shot }, run: (Stage) -> () } } =
	{
		SkyCut = {
			words = "SKY CUT!",
			color = rgb(255, 170, 214),
			film = function(s)
				local head = s.from + UP * 5
				return {
					{
						till = 1.1,
						from = look(head + s.way * 9 + s.side * 5, head),
						to = look(head + s.way * 7 - s.side * 3 - UP * 2, head),
						view = 50,
					},
					{
						till = 9,
						from = look(s.from - s.way * 26 + s.side * 30 + UP * 9, s.at + UP * 10),
						to = look(s.from - s.way * 38 + s.side * 34 + UP * 14, s.at + UP * 9),
					},
				}
			end,
			run = function(s)
				local pink = { rgb(255, 160, 205), rgb(255, 214, 232), WHITE }
				if s.mine then
					sky(rgb(255, 196, 222), 0, 0.5)
				end
				Vfx.petals(s.at, WIDE, 80, pink, 3.2)
				local blade = CFrame.lookAlong(s.from + UP * 4, s.way)
				for ring = 1, 5 do -- light gathers in the sword
					task.delay(ring * 0.2, function()
						local spark = Vfx.ring(
							s.from + UP * 0.5,
							14 - ring * 2,
							0.5,
							pink[ring % 3 + 1],
							0.35
						)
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
					Sounds.play("Swing")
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
				if giant then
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
				Sounds.play("Charge", s.from)
				task.delay(LAND, function()
					bang(s, { hot = rgb(255, 232, 150), glow = rgb(120, 214, 90) }, 34)
					dust(s.at, WIDE, 16)
				end)
			end,
		},
		StarFall = {
			words = "STAR FALL!",
			color = rgb(190, 225, 255),
			film = function(s)
				local top = s.at - s.way * 12 + UP * 92
				return {
					{
						till = 0.8,
						from = look(s.from + s.way * 10 + UP * 6, s.from + UP * 6),
						to = look(s.from - s.way * 22 + UP * 44, s.at),
					},
					{
						till = 9,
						from = look(s.from - s.way * 22 + UP * 44, s.at),
						to = look(top, s.at),
					},
				}
			end,
			run = function(s)
				local colors = { hot = rgb(230, 246, 255), glow = rgb(140, 110, 255) }
				if s.mine then
					sky(rgb(176, 170, 255), 0.06, 0.7)
				end
				circle(s.at, WIDE * 0.92, colors, Powers.Ult.length)
				Sounds.play("Charge", s.at)
				for index = 1, 16 do
					local foe = s.foes[index]
					local angle, far = index * 2.4, WIDE * math.sqrt(index / 16) * 0.9
					local at = if foe
						then Ground.point(foe.x, foe.z)
						else Ground.point(
							s.at.X + math.cos(angle) * far,
							s.at.Z + math.sin(angle) * far
						)
					local gold = index % 4 == 0
					local tint = if gold
						then { hot = rgb(255, 246, 170), glow = rgb(255, 206, 60) }
						else colors
					local fall = 0.7
					task.delay(LAND - fall - 0.5 + index / 16 * 0.5, function()
						star(at, 4.5, tint, fall, function()
							Vfx.streaks(tint, at, 9, 7)
							Vfx.ring(at + UP * 0.4, 6, 0.6, tint.hot, 0.6)
							Sounds.play("Hit", at)
						end)
					end)
				end
				task.delay(LAND, bang, s, colors, 16)
			end,
		},
		BubblePop = {
			words = "BUBBLE POP!",
			color = rgb(130, 235, 255),
			film = function(s)
				local eye = s.at + s.side * 52 - s.way * 20
				return {
					{
						till = LAND,
						from = look(eye + UP * 8, s.at + UP * 4),
						to = look(eye + UP * 14, s.at + UP * 17),
					},
					{
						till = 9,
						from = look(eye + UP * 14, s.at + UP * 17),
						to = look(eye + s.side * 10 + UP * 12, s.at + UP * 9),
					},
				}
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
					local shine = Vfx.ball(at, 0.2, WHITE, LAND, 0.1)
					during(LAND - 0.02, function(share)
						local grow = smooth(share * 2.6) * wide
						local rise = smooth((share * LAND - 0.5) / 1.1) * up
						local spot = at
							+ UP * (rise + grow * 0.45)
							+ s.side * math.sin(share * 7 + at.X) * 0.8
						ball.Size, ball.Position = Vector3.one * math.max(grow, 0.1), spot
						shine.Size, shine.Position =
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
				Sounds.play("Follow", s.at)
				task.delay(
					LAND,
					bang,
					s,
					{ hot = WHITE, glow = rgb(90, 215, 255), shot = "glob" },
					20
				)
			end,
		},
		CandyCrash = {
			words = "CANDY CRASH!",
			color = rgb(255, 150, 200),
			film = function(s)
				local eye = s.at - s.way * 54 + s.side * 24
				return {
					{
						till = 1.2,
						from = look(eye + UP * 5, s.at + UP * 70),
						to = look(eye + UP * 8, s.at + UP * 50),
					},
					{
						till = 9,
						from = look(eye + UP * 8, s.at + UP * 34),
						to = look(eye - s.way * 6 + UP * 12, s.at + UP * 8),
					},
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
					block(
						Vector3.new(0.6, 1.8, 1.8),
						Vector3.new(x * 1.6, 15, -17),
						rgb(24, 24, 30)
					)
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
				Sounds.play("Charge", s.at)
				task.delay(LAND, function()
					bang(
						s,
						{ hot = rgb(255, 226, 120), glow = rgb(255, 120, 190), shot = "toy" },
						20
					)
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
			film = function(s)
				local eye = s.at + s.way * 50 + s.side * 36
				return {
					{
						till = 1,
						from = look(eye + UP * 34, s.at + UP * 26),
						to = look(eye + UP * 26, s.at + UP * 22),
					},
					{
						till = 9,
						from = look(s.from - s.way * 34 + UP * 12, s.at + UP * 20),
						to = look(s.from - s.way * 44 + UP * 20, s.at + UP * 14),
					},
				}
			end,
			run = function(s)
				local yellow, blue = rgb(255, 240, 130), rgb(120, 190, 255)
				if s.mine then
					sky(rgb(170, 190, 235), 0.06, 0.5)
				end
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
						Sounds.play("KnockedOut", s.at)
					end)
				end
				task.delay(LAND, bang, s, { hot = yellow, glow = blue }, 16)
			end,
		},
		CloneWave = {
			words = "CLONE WAVE!",
			color = rgb(120, 200, 255),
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
				Sounds.play("Charge", s.from)
				task.delay(LAND, function()
					bang(s, sea, 26)
					dust(s.at, WIDE, 14)
				end)
			end,
		},
		BlackSun = {
			words = "BLACK SUN!",
			color = rgb(205, 130, 255),
			film = function(s)
				local eye = s.from - s.way * 40 - s.side * 26
				return {
					{
						till = LAND,
						from = look(eye + UP * 5, s.at + UP * 24),
						to = look(eye - s.way * 12 + UP * 8, s.at + UP * 40),
					},
					{
						till = 9,
						from = look(eye - s.way * 14 + UP * 16, s.at + UP * 14),
						to = look(eye - s.way * 26 + UP * 24, s.at + UP * 10),
					},
				}
			end,
			run = function(s)
				local violet, pink = rgb(150, 60, 255), rgb(255, 130, 230)
				if s.mine then
					sky(rgb(176, 130, 235), 0.1, 0.8)
				end
				local high = s.at + UP * 46
				local sun =
					Vfx.ball(high, 1, rgb(8, 4, 14), LAND + 0.05, 0, Enum.Material.SmoothPlastic)
				local glow = Vfx.ball(high, 1, violet, LAND + 0.05, 0.55)
				during(LAND, function(share)
					local grow = smooth(share * 1.25) * 38
					local drop = math.clamp((share - 0.86) / 0.14, 0, 1) ^ 2
					local beat = 1 + math.sin(share * 40) * 0.03
					local spot = high - UP * 40 * drop
					sun.Size, sun.Position = Vector3.one * grow * (1 - drop * 0.4), spot
					glow.Size, glow.Position = Vector3.one * grow * 1.22 * beat, spot
				end)
				Units.lift(s.at, WIDE, 9, 0.9, LAND)
				for index = 1, 46 do -- light and stones are pulled in
					task.delay(index / 46 * (LAND - 0.7), function()
						local angle, far = math.random() * 6.3, WIDE * (0.4 + math.random() * 0.9)
						local from = Ground.point(
							s.at.X + math.cos(angle) * far,
							s.at.Z + math.sin(angle) * far,
							1
						)
						local bit = Vfx.bar(
							from,
							from + (high - from).Unit * 7,
							0.6 + math.random() * 0.6,
							if index % 3 == 0 then WHITE elseif index % 3 == 1 then pink else violet,
							0.6
						)
						Vfx.tween(bit, 0.58, {
							CFrame = bit.CFrame.Rotation + high,
							Size = Vector3.new(0.1, 0.1, 12),
						}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
					end)
				end
				Sounds.play("Charge", s.at)
				task.delay(LAND, function()
					bang(s, { hot = rgb(255, 210, 255), glow = violet }, 30)
					for index = 1, 3 do
						task.delay(index * 0.09, function()
							for _, bar in
								Vfx.ring(
									s.at + UP * (index * 3),
									12,
									2,
									if index == 2 then pink else violet,
									0.7
								)
							do
								Vfx.tween(bar, 0.65, {
									CFrame = bar.CFrame
										+ (bar.Position - s.at) * Vector3.new(3.4, 0, 3.4),
									Transparency = 1,
								})
							end
						end)
					end
				end)
			end,
		},
	}

-- Called by the main script -----------------------------------------------------------------------

function Show.rootOf(user: number): BasePart?
	local player = Players:GetPlayerByUserId(user)
	local character = player and player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function near(at: Vector3, within: number): boolean
	return (workspace.CurrentCamera.CFrame.Position - at).Magnitude < within
end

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
	local turn = CFrame.lookAlong(root.Position, way)
		* CFrame.Angles(0, 0, flip * (0.25 + math.random() * 0.4))
	Vfx.slash(turn, info.attack.range * 0.75 * size, 2.2, 1.1 * size, info.hot, 0.22)
end

function Show.move(data: any)
	local at = Ground.point(data.atX, data.atZ)
	if not near(at, 230) then
		return
	end
	local info = table.clone(Powers.Moves[data.move])
	info.user = data.user
	MOVES[data.move]({
		at = at,
		from = Ground.point(data.x, data.z),
		way = Vector3.new(data.dx, 0, data.dz),
		size = data.size or 1,
		look = { hot = info.colors[1]:Lerp(WHITE, 0.4), glow = info.colors[1] },
		info = info,
	})
	if data.user == Players.LocalPlayer.UserId then
		task.delay(info.delay, Show.shake, 0.45)
	end
end

function Show.ult(data: any)
	local ult = ULTS[data.ult]
	local at = Ground.point(data.x, data.z)
	if not ult or not near(at, 330) then
		return
	end
	local way = Vector3.new(data.dx, 0, data.dz)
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
		film(ult.film(stage), stage.at)
		task.delay(0.35, Show.shout, ult.words, ult.color)
		task.delay(Powers.Ult.length - 0.3, clearSky, 0.4)
		local root = Show.rootOf(data.user)
		if root then -- stands still for the film
			root.Anchored = true
			root.CFrame = CFrame.lookAlong(root.Position, way)
			task.delay(Powers.Ult.length - 0.2, function()
				root.Anchored = false
			end)
		end
	end
	ult.run(stage)
end

return Show
