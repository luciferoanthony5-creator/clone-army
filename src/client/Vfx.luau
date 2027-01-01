--!strict
-- Building blocks for every big effect: glowing parts that clean themselves up, rings, cracks,
-- streaks and bursts of broken ground. Used by the bosses (Beasts) and the players' moves (Show).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ground = require(ReplicatedStorage.Shared.Ground)

-- hot and glow: the two colours. shot: what flies out of the ground.
export type Look = { hot: Color3, glow: Color3, shot: string? }

local PLASTIC, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon

local Vfx = {}
local effects = Instance.new("Folder")
effects.Name = "Effects"
effects.Parent = workspace
Vfx.folder = effects

-- Runs `step` every frame with how far along it is, 0 to 1.
function Vfx.during(seconds: number, step: (number) -> ())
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

function Vfx.plain(class: string, size: Vector3, color: Color3, material: Enum.Material?): any
	local made: any = Instance.new(class)
	made.Size = size
	made.Color = color
	made.Material = material or PLASTIC
	made.TopSurface, made.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	made.Anchored, made.CanCollide, made.CanQuery, made.CanTouch = true, false, false, false
	return made
end

function Vfx.tween(
	part: BasePart,
	seconds: number,
	goal: any,
	style: Enum.EasingStyle?,
	way: Enum.EasingDirection?
)
	TweenService:Create(
		part,
		TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, way or Enum.EasingDirection.Out),
		goal
	):Play()
end

function Vfx.effect(
	class: string,
	size: Vector3,
	at: CFrame,
	color: Color3,
	seconds: number,
	see: number?
): any
	local part = Vfx.plain(class, size, color, NEON)
	part.CFrame = at
	part.Transparency = see or 0
	part.CastShadow = false
	part.Parent = effects
	task.delay(seconds, part.Destroy, part)
	return part
end

-- A flat ring on the ground, of short bars.
function Vfx.ring(at: Vector3, r: number, thick: number, color: Color3, seconds: number): { Part }
	local bars = {}
	local count = math.clamp(math.floor(r * 1.4), 14, 30)
	for index = 1, count do
		local turn = CFrame.Angles(0, index / count * math.pi * 2, 0)
		local size = Vector3.new(math.pi * 2 * r / count * 0.86, 0.25, thick)
		local bar =
			Vfx.effect("Part", size, CFrame.new(at) * turn * CFrame.new(0, 0, r), color, seconds)
		table.insert(bars, bar)
	end
	return bars
end

-- Jagged cracks of light that run out over the ground.
function Vfx.cracks(look: Look, at: Vector3, r: number, count: number)
	for index = 1, count do
		local angle = (index + math.random() * 0.5) / count * math.pi * 2
		local from = at
		for step = 1, 4 do
			angle += (math.random() - 0.5) * 0.9
			local to = from + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (r / 4)
			to = Ground.point(to.X, to.Z, 0.3)
			local start, goal = from, to
			task.delay(step * 0.03, function()
				local way = goal - start
				local bar = Vfx.effect(
					"Part",
					Vector3.new(0.9 - step * 0.15, 0.2, way.Magnitude + 0.3),
					CFrame.lookAt((start + goal) / 2, goal),
					if step < 3 then look.hot else look.glow,
					1.5
				)
				task.delay(
					0.7,
					Vfx.tween,
					bar,
					0.7,
					{ Transparency = 1, Size = bar.Size * Vector3.new(0.1, 1, 1) }
				)
			end)
			from = to
		end
	end
end

-- Long streaks of light thrown out of a hit.
function Vfx.streaks(look: Look, at: Vector3, r: number, count: number)
	for index = 1, count do
		local angle = index / count * math.pi * 2 + math.random() * 0.4
		local way = Vector3.new(math.cos(angle), 0.35 + math.random() * 1.3, math.sin(angle)).Unit
		local long = r * (0.5 + math.random() * 0.6)
		local color = if index % 3 == 0
			then Color3.new(1, 1, 1)
			elseif index % 3 == 1 then look.hot
			else look.glow
		local bar = Vfx.sliver(CFrame.lookAlong(at, way), Vector3.new(0.4, 0.4, 1), color, 0.42)
		Vfx.tween(bar, 0.14, {
			Size = Vector3.new(0.6, 0.6, long),
			CFrame = CFrame.lookAlong(at + way * long * 0.6, way),
		})
		task.delay(0.16, Vfx.tween, bar, 0.24, {
			Size = Vector3.new(0.05, 0.05, long * 0.7),
			CFrame = CFrame.lookAlong(at + way * long * 1.1, way),
		})
	end
end

-- Broken ground, a shock ring, cracks and streaks.
function Vfx.burst(look: Look, at: Vector3, r: number, rocks: number)
	for _, bar in Vfx.ring(at + Vector3.yAxis * 0.4, r * 0.3, 1.6, look.hot, 0.55) do
		Vfx.tween(bar, 0.5, {
			CFrame = bar.CFrame.Rotation + at + (bar.Position - at) * 4 * Vector3.new(1, 0.4, 1),
			Size = bar.Size * Vector3.new(4, 1, 0.5),
			Transparency = 1,
		})
	end
	Vfx.cracks(look, at, r * 1.15, if r > 15 then 9 else 4)
	Vfx.streaks(look, at, r, if r > 15 then 26 else 10)
	for index = 1, rocks do
		local angle = (index + math.random() * 0.6) / rocks * math.pi * 2
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
			* r
			* (0.55 + math.random() * 0.4)
		local size =
			Vector3.new(1.4 + math.random() * 2, 1.2 + math.random() * 1.6, 1.4 + math.random() * 2)
		local low = Ground.point(at.X + out.X, at.Z + out.Z, -1.5)
		local tilt = CFrame.Angles(math.random() * 2, math.random() * 6, math.random() * 2)
		local shade = 0.3 + math.random() * 0.25
		local color = Color3.new(shade, shade, shade * 1.1)
		if look.shot == "glob" then
			color = look.glow:Lerp(look.hot, math.random() * 0.6)
		end
		local rock = Vfx.effect("Part", size, CFrame.new(low) * tilt, color, 2.2)
		rock.Material = if not look.shot or look.shot == "rock"
			then Enum.Material.Slate
			else PLASTIC
		if look.shot == "glob" then
			rock.Shape = Enum.PartType.Ball
		end
		Vfx.tween(
			rock,
			0.22,
			{ CFrame = CFrame.new(low + Vector3.yAxis * (2.4 + math.random() * 5)) * tilt }
		)
		task.delay(0.24, Vfx.tween, rock, 0.3, {
			CFrame = CFrame.new(low + Vector3.yAxis * 1.9) * tilt,
		}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(
			1.6,
			Vfx.tween,
			rock,
			0.5,
			{ CFrame = CFrame.new(low - Vector3.yAxis * 2) * tilt }
		)
	end
end

-- A curved blade of light: `turn` puts it in place, `wide` is how far round it goes in radians, from
-- right to left (less than zero: left to right), opening in `sweep` seconds. With `on` it stays with
-- that part while it opens.
function Vfx.slash(
	turn: CFrame,
	radius: number,
	wide: number,
	thick: number,
	color: Color3,
	seconds: number,
	sweep: number?,
	on: BasePart?,
	pieces: number?
)
	local count = pieces or 14
	local begun = if on then on.Position else Vector3.zero
	for index = 0, count - 1 do
		local share = index / (count - 1)
		local angle = (share - 0.5) * wide
		local size = Vector3.new(
			thick * math.sin(share * math.pi) + 0.1,
			0.25,
			radius * math.abs(wide) / count * 1.25
		)
		local at = turn
			* CFrame.Angles(0, angle, 0)
			* CFrame.new(0, 0, -radius)
			* CFrame.Angles(0, math.pi / 2, 0)
		task.delay(share * (sweep or seconds * 0.3), function()
			local moved = if on then on.Position - begun else Vector3.zero
			local bar = Vfx.effect("Part", size, at + moved, color, seconds)
			Vfx.tween(
				bar,
				seconds * 0.7,
				{ Transparency = 1, Size = size * Vector3.new(0.1, 1, 1) }
			)
		end)
	end
end

-- What is left of a slash: thin strokes that fly on the way the blade went. Same words as slash.
function Vfx.strokes(turn: CFrame, radius: number, wide: number, color: Color3, count: number)
	for index = 1, count do
		local angle = (index / (count + 1) - 0.5) * wide
		local at = turn
			* CFrame.Angles(0, angle, 0)
			* CFrame.new(0, (math.random() - 0.5) * 1.2, -radius * (0.92 + math.random() * 0.2))
			* CFrame.Angles(0, if wide > 0 then math.pi / 2 else -math.pi / 2, 0)
		local stroke = Vfx.sliver(at, Vector3.new(0.3, 0.12, 2.4), color, 0.3)
		Vfx.tween(stroke, 0.29, {
			CFrame = at * CFrame.new(0, 0, -2.5 - math.random() * 2),
			Size = Vector3.new(0.04, 0.04, 1.2),
		})
	end
end

-- A ring that stands across the way and bursts open: the start of a dash.
function Vfx.hoop(at: Vector3, way: Vector3, r: number, color: Color3, seconds: number)
	local count = 18
	for index = 1, count do
		local turn = CFrame.lookAlong(at, way) * CFrame.Angles(0, 0, index / count * math.pi * 2)
		local bar = Vfx.effect(
			"Part",
			Vector3.new(math.pi * 2 * r * 0.4 / count, 0.22, 0.22),
			turn * CFrame.new(0, r * 0.35, 0),
			color,
			seconds,
			0.1
		)
		Vfx.tween(bar, seconds, {
			CFrame = turn * CFrame.new(0, r, 0),
			Size = Vector3.new(math.pi * 2 * r * 0.7 / count, 0.04, 0.04),
			Transparency = 1,
		})
	end
end

-- A jump in the air pushes itself off: two rings below the feet, the second one wider and a moment later.
function Vfx.rings(at: Vector3)
	local foot, white = at - Vector3.yAxis * 2.6, Color3.new(1, 1, 1)
	Vfx.hoop(foot, Vector3.yAxis, 3.4, white, 0.26)
	task.delay(0.06, Vfx.hoop, foot - Vector3.yAxis * 1.3, Vector3.yAxis, 5.4, white, 0.32)
end

-- The colour of the ground below: grass, snow, sand or ash.
local floor = RaycastParams.new()
floor.FilterType = Enum.RaycastFilterType.Include
function Vfx.soil(at: Vector3): Color3
	floor.FilterDescendantsInstances = { workspace.Terrain }
	local hit = workspace:Raycast(at + Vector3.yAxis * 6, Vector3.yAxis * -16, floor)
	if hit and hit.Material ~= Enum.Material.Water then
		local ok, found = pcall(workspace.Terrain.GetMaterialColor, workspace.Terrain, hit.Material)
		if ok then
			return found
		end
	end
	return Color3.fromRGB(214, 200, 176)
end

-- Soft clouds that a runner leaves behind: they come out of `on`, `low` studs under its middle.
function Vfx.clouds(on: BasePart, low: number, color: Color3, seconds: number)
	local spot = Instance.new("Attachment")
	spot.Position = Vector3.yAxis * -low
	spot.Parent = on
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(color:Lerp(Color3.fromRGB(232, 208, 164), 0.7))
	smoke.Size = NumberSequence.new(1.6, 5)
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(0.4, 0.4),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Lifetime = NumberRange.new(0.45, 0.8)
	smoke.Rate = 45
	smoke.Speed = NumberRange.new(1, 4)
	smoke.SpreadAngle = Vector2.new(70, 70)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-60, 60)
	smoke.Acceleration = Vector3.yAxis * 3
	smoke.Parent = spot
	task.delay(seconds, function()
		smoke.Enabled = false
	end)
	task.delay(seconds + 0.9, spot.Destroy, spot)
end

-- A cloud of sparkles that bursts, hangs in the air and drifts up. `size`: how big whoever is gone was.
function Vfx.sparkles(at: Vector3, color: Color3, count: number, size: number)
	local spot = Instance.new("Attachment")
	spot.WorldPosition = at
	spot.Parent = workspace.Terrain
	local function some(texture: string, each: number, wide: number, seconds: number)
		local made = Instance.new("ParticleEmitter")
		made.Texture = texture
		made.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
		made.LightEmission = 1
		made.LightInfluence = 0
		made.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, wide * size),
			NumberSequenceKeypoint.new(0.5, wide * size * 0.8),
			NumberSequenceKeypoint.new(1, 0),
		})
		made.Lifetime = NumberRange.new(seconds * 0.5, seconds)
		made.Speed = NumberRange.new(3 * size, 13 * size)
		made.Drag = 4
		made.SpreadAngle = Vector2.new(180, 180)
		made.Rotation = NumberRange.new(0, 360)
		made.RotSpeed = NumberRange.new(-120, 120)
		made.Acceleration = Vector3.yAxis * 5
		made.Rate = 0
		made.Parent = spot
		made:Emit(each)
	end
	some("rbxasset://textures/particles/sparkles_main.dds", count, 0.9, 1)
	some("rbxasset://textures/particles/smoke_main.dds", count // 4, 2.2, 0.5)
	task.delay(1.1, spot.Destroy, spot)
end

-- Thin strokes that run round a spot on a tilted circle. Takes `count` pieces.
function Vfx.swirl(at: Vector3, r: number, color: Color3, seconds: number, count: number)
	local turn = CFrame.new(at)
		* CFrame.Angles((math.random() - 0.5) * 1.6, math.random() * 6, (math.random() - 0.5) * 1.6)
	for index = 1, count do
		local angle = index / count * math.pi * 1.5
		local function on(more: number, wide: number): CFrame
			return turn * CFrame.Angles(0, angle + more, 0) * CFrame.new(wide, 0, 0)
		end
		local long = r * math.pi * 1.5 / count * 1.5
		local bar = Vfx.sliver(on(0, r * 0.8), Vector3.new(0.16, 0.16, long), color, seconds)
		Vfx.tween(bar, seconds, {
			CFrame = on(-1.3, r * 1.15),
			Size = Vector3.new(0.03, 0.03, long * 0.8),
			Transparency = 0.6,
		})
	end
end

-- Someone who is hit blinks white; `color` and `seconds` for another sign.
-- thin: how much of the body still shows through, 0.1 when left out.
function Vfx.blink(who: Model, color: Color3?, seconds: number?, thin: number?)
	local tint, lasts = color or Color3.new(1, 1, 1), seconds or 0.16
	local line = Instance.new("Highlight")
	line.FillColor, line.OutlineColor = tint, tint
	line.FillTransparency, line.OutlineTransparency = thin or 0.1, if thin then 0 else 0.4
	line.DepthMode = Enum.HighlightDepthMode.Occluded
	line.Adornee = who
	line.Parent = who
	TweenService:Create(
		line,
		TweenInfo.new(lasts, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ FillTransparency = 1, OutlineTransparency = 1 }
	):Play()
	task.delay(lasts + 0.01, line.Destroy, line)
end

-- One sharp sliver of light, thin at both ends.
function Vfx.sliver(at: CFrame, size: Vector3, color: Color3, seconds: number): Part
	local made = Vfx.effect("Part", size, at, color, seconds)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = made
	return made
end

-- A star of slivers that snaps open from one point, hangs there, then thins out.
function Vfx.nova(look: Look, at: Vector3, reach: number, count: number)
	for index = 1, count do
		local turn = index * 2.4 + math.random() * 0.4
		local lift = -0.08 + 1.05 * ((index * 0.618) % 1)
		local flat = math.sqrt(math.max(0, 1 - lift * lift))
		local way = Vector3.new(math.cos(turn) * flat, lift, math.sin(turn) * flat).Unit
		local long = reach * (0.45 + math.random() * 0.6)
		local thick = 0.5 + math.random() * 1.1
		-- mostly the deep colour: neon this bright turns pale by itself
		local color = if index % 7 == 0
			then Color3.new(1, 1, 1)
			elseif index % 7 < 5 then look.glow
			else look.hot
		local made = Vfx.sliver(CFrame.lookAlong(at, way), Vector3.one * 0.5, color, 0.95)
		Vfx.tween(made, 0.1, {
			Size = Vector3.new(thick, thick, long),
			CFrame = CFrame.lookAlong(at + way * long * 0.7, way),
		})
		task.delay(0.14 + math.random() * 0.12, Vfx.tween, made, 0.65, {
			Size = Vector3.new(0.04, 0.04, long * 0.55),
			CFrame = CFrame.lookAlong(at + way * long * 1.15, way),
		})
	end
end

-- A little sun: a ball of light that swells and thins out while tongues of fire bend off its skin.
function Vfx.sun(look: Look, at: Vector3, reach: number, tongues: number, seconds: number)
	local core = Vfx.ball(at, reach * 0.3, Color3.new(1, 1, 1), seconds * 0.6)
	Vfx.tween(core, seconds * 0.55, { Size = Vector3.one * reach * 1.1, Transparency = 1 })
	local skin = Vfx.ball(at, reach * 0.4, look.glow, seconds, 0.25)
	Vfx.tween(skin, seconds, { Size = Vector3.one * reach * 2, Transparency = 1 })
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness = look.hot, math.min(60, reach * 4), 6
	lamp.Parent = skin
	TweenService:Create(lamp, TweenInfo.new(seconds), { Brightness = 0 }):Play()
	local bits = 5
	for index = 1, tongues do
		local turn = index * 2.4 + math.random() * 0.5
		local lift = 0.95 - 1.15 * ((index * 0.618) % 1)
		local flat = math.sqrt(math.max(0, 1 - lift * lift))
		local out = Vector3.new(math.cos(turn) * flat, lift, math.sin(turn) * flat).Unit
		local bend = out:Cross(Vector3.new(math.random() - 0.5, 0.6, math.random() - 0.5)).Unit
		local long = reach * (0.5 + math.random() * 0.55)
		local start = seconds * (0.12 + math.random() * 0.3)
		local function spot(share: number, grown: number): Vector3 -- along the tongue
			local far = reach * grown + long * math.sin(share * 1.9) / 0.95
			return at + out * far + bend * long * share * share * 1.1
		end
		for bit = 1, bits do
			local from, to = (bit - 1) / bits, bit / bits
			task.delay(start + bit * 0.03, function()
				local a, b = spot(from, 0.55), spot(to, 0.55)
				local thick = reach * 0.13 * (1.15 - to)
				local lasts = seconds - start
				local made = Vfx.sliver(
					CFrame.lookAt((a + b) / 2, b),
					Vector3.new(thick, thick, (b - a).Magnitude * 1.5),
					if bit < 3 then look.hot else look.glow,
					lasts
				)
				local c, d = spot(from, 1), spot(to, 1)
				Vfx.tween(made, lasts * 0.95, {
					CFrame = CFrame.lookAt((c + d) / 2, d),
					Size = Vector3.new(0.05, 0.05, (d - c).Magnitude * 1.3),
				})
			end)
		end
	end
end

-- Thin lines of light that shoot up from the ground while something gathers.
function Vfx.rise(look: Look, at: Vector3, reach: number, count: number, seconds: number)
	for index = 1, count do
		task.delay(index / count * seconds, function()
			local turn, far = math.random() * 6.3, reach * (0.35 + math.random() * 0.65)
			local foot = Ground.point(at.X + math.cos(turn) * far, at.Z + math.sin(turn) * far, 2)
			local made = Vfx.sliver(
				CFrame.lookAlong(foot, Vector3.yAxis, Vector3.xAxis),
				Vector3.new(0.3, 0.3, 1),
				if index % 3 == 0 then look.glow else look.hot,
				0.5
			)
			Vfx.tween(made, 0.48, {
				Size = Vector3.new(0.12, 0.12, 10 + math.random() * 8),
				CFrame = made.CFrame + Vector3.yAxis * (16 + math.random() * 12),
			}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end)
	end
end

function Vfx.ball(
	at: Vector3,
	wide: number,
	color: Color3,
	seconds: number,
	see: number?,
	material: Enum.Material?
): Part
	local made = Vfx.effect("Part", Vector3.one * wide, CFrame.new(at), color, seconds, see)
	made.Shape = Enum.PartType.Ball
	made.Material = material or NEON
	return made
end

-- Small flat bits that whirl down: blossom, confetti, candy paper.
function Vfx.petals(at: Vector3, reach: number, count: number, colors: { Color3 }, seconds: number)
	for index = 1, count do
		local from = at
			+ Vector3.new(
				(math.random() - 0.5) * reach * 2,
				math.random() * 26 + 4,
				(math.random() - 0.5) * reach * 2
			)
		local spin = CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		local bit = Vfx.effect(
			"Part",
			Vector3.new(0.9, 0.08, 0.6),
			CFrame.new(from) * spin,
			colors[index % #colors + 1],
			seconds
		)
		bit.Material = PLASTIC
		Vfx.tween(bit, seconds, {
			CFrame = CFrame.new(from + Vector3.new(math.random(-8, 8), -16, math.random(-8, 8)))
				* spin
				* CFrame.Angles(5, 4, 3),
		}, Enum.EasingStyle.Linear)
	end
end

-- A straight bar of light between two points.
function Vfx.bar(
	from: Vector3,
	to: Vector3,
	thick: number,
	color: Color3,
	seconds: number,
	see: number?
): Part
	local way = to - from
	return Vfx.effect(
		"Part",
		Vector3.new(thick, thick, way.Magnitude),
		CFrame.lookAt((from + to) / 2, to + Vector3.new(0, 0, 0.001)),
		color,
		seconds,
		see
	)
end

return Vfx
