--!strict
-- The beast bosses: sculpted in art/beasts.py, moved by code, and the show around their big moves.
-- The server decides where and when a move lands (server/Beasts.luau); this only draws it.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Ground = require(ReplicatedStorage.Shared.Ground)
local Rules = require(ReplicatedStorage.Shared.Rules)

type Node = { parent: Node?, rest: CFrame, turn: CFrame, now: CFrame }
type Look = {
	glow: Color3, -- its marks, breath and rings
	hot: Color3,
	mouth: Vector3, -- from the middle of its head
	soft: boolean?, -- squashes like jelly
	shot: "rock" | "glob" | "toy", -- what it rains
}
export type Beast = {
	model: Model,
	look: Look,
	nodes: { [string]: Node },
	order: { Node },
	parts: { BasePart },
	sizes: { Vector3 },
	offsets: { CFrame },
	owners: { Node },
	move: { name: string, at: number, windup: number }?,
}

local rgb = Color3.fromRGB
local LOOKS: { [string]: Look } = {
	["Old Kaboom"] = {
		glow = rgb(255, 106, 28),
		hot = rgb(255, 214, 90),
		mouth = Vector3.new(0, -0.8, -7),
		shot = "rock",
	},
	["King Gloop"] = {
		glow = rgb(40, 214, 140),
		hot = rgb(200, 255, 130),
		mouth = Vector3.new(0, 0, -9.5),
		soft = true,
		shot = "glob",
	},
	["Wind-Up Rex"] = {
		glow = rgb(255, 82, 60),
		hot = rgb(255, 222, 90),
		mouth = Vector3.new(0, -0.6, -10),
		shot = "toy",
	},
}
local TOYS = { rgb(255, 92, 82), rgb(63, 182, 201), rgb(255, 200, 61), rgb(126, 211, 90) }

local Beasts = {}
local PLASTIC, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon
local effects = Instance.new("Folder")
effects.Name = "BeastEffects"
effects.Parent = workspace

local function plain(class: string, size: Vector3, color: Color3, material: Enum.Material?): any
	local made: any = Instance.new(class)
	made.Size = size
	made.Color = color
	made.Material = material or PLASTIC
	made.TopSurface, made.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	made.Anchored, made.CanCollide, made.CanQuery, made.CanTouch = true, false, false, false
	return made
end

-- Building --------------------------------------------------------------------------------

function Beasts.build(name: string): Beast
	local models = ReplicatedStorage:WaitForChild("BeastModels") :: Instance
	local pieces = (models:FindFirstChild(name) :: Instance):GetChildren()
	local beast: Beast = {
		model = Instance.new("Model"),
		look = LOOKS[name],
		nodes = {},
		order = {},
		parts = {},
		sizes = {},
		offsets = {},
		owners = {},
		move = nil,
	}
	beast.model.Name = name
	local from: { [string]: Instance } = {}
	for _, piece in pieces do
		from[piece.Name] = piece
	end
	local function node(id: string): Node
		local known = beast.nodes[id]
		if known then
			return known
		end
		local info = from[id]
		local pivot = info:GetAttribute("Pivot") :: Vector3
		local above = info:GetAttribute("Parent") :: string?
		local parent = above and node(above)
		local base = if above then from[above]:GetAttribute("Pivot") :: Vector3 else Vector3.zero
		local made: Node = {
			parent = parent or nil,
			rest = CFrame.new(pivot - base),
			turn = CFrame.identity,
			now = CFrame.identity,
		}
		beast.nodes[id] = made
		table.insert(beast.order, made) -- parents always come first
		return made
	end
	local function hold(part: BasePart, on: Node, at: CFrame)
		part.Parent = beast.model
		table.insert(beast.parts, part)
		table.insert(beast.sizes, part.Size)
		table.insert(beast.offsets, at)
		table.insert(beast.owners, on)
	end
	for _, piece in pieces do
		local part = piece:Clone() :: BasePart
		hold(part, node(piece.Name), part.CFrame - piece:GetAttribute("Pivot") :: Vector3)
	end
	-- the health bar hangs on this
	local top = plain("Part", Vector3.one * 0.2, Color3.new())
	top.Name = "Head"
	top.Transparency = 1
	hold(top, beast.nodes.head1, CFrame.new(0, if beast.look.soft then 13 else 7, 0))
	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(beast.look.hot, beast.look.glow)
	sparks.LightEmission = 0.9
	sparks.Size = NumberSequence.new(0.8, 0)
	sparks.Rate = 18
	sparks.Lifetime = NumberRange.new(1, 2)
	sparks.Speed = NumberRange.new(3, 7)
	sparks.SpreadAngle = Vector2.new(50, 50)
	sparks.Parent = beast.parts[1]
	return beast
end

-- Moving ----------------------------------------------------------------------------------

local function ease(value: number): number
	value = math.clamp(value, 0, 1)
	return value * value * (3 - 2 * value)
end

-- Adds this frame's parts and places to the lists for BulkMoveTo.
-- stride: 0 standing to 1 walking; bite: 1 just struck, falling to 0; flash: 1 just hurt.
function Beasts.pose(
	beast: Beast,
	at: CFrame,
	phase: number,
	stride: number,
	bite: number,
	flash: number,
	parts: { BasePart },
	frames: { CFrame }
)
	local now = os.clock()
	local breathe = math.sin(now * 2)
	-- rear: up before a stomp. draw: head pulled back. roar: mouth open. crouch: weight dropped.
	-- charge: how far along a wind-up is.
	local rear, draw, roar, crouch, charge = 0, 0, 0, 0, 0
	local move = beast.move
	if move then
		local since = now - move.at
		local after = since - move.windup
		charge = if after < 0 then since / move.windup else 0
		if after > 0.9 then
			beast.move = nil
		elseif move.name == "stomp" then
			rear = if after < -0.12 then ease(charge * 1.3) else math.clamp(-after / 0.12, 0, 1)
			roar = rear
			crouch = if after > 0 then math.max(0, 1 - after / 0.7) else 0
		elseif move.name == "breath" then
			draw = ease(charge)
			roar = if after < 0 then 0.25 else 1 - ease((after - 0.6) / 0.3)
			crouch = if after < 0 then 0 else roar * 0.4
		else
			crouch = ease(charge * 1.2)
			roar = if after < 0 then ease(charge * 2) else 1 - ease(after / 0.6)
		end
	end
	local snap = math.sin(math.clamp(bite * 1.5, 0, 1) * math.pi)
	local shiver = math.sin(now * 55) * charge * 0.12

	local nodes = beast.nodes
	local function set(id: string, turn: CFrame)
		local node = nodes[id]
		if node then
			node.turn = turn
		end
	end
	local soft, twoLegs = beast.look.soft, nodes.shin1 ~= nil
	local squash = Vector3.one
	if soft then -- hops along, and jumps for a stomp
		local hop = math.abs(math.sin(phase)) * stride
		local tall = 1 + breathe * 0.03 + hop * 0.12 + rear * 0.2 - crouch * 0.24 - flash * 0.06
		squash = Vector3.new(1 / math.sqrt(tall), tall, 1 / math.sqrt(tall))
		set("body", CFrame.new(shiver, hop * 2 + rear * 9, 0) * CFrame.Angles(-snap * 0.12, 0, 0))
		set("inside", CFrame.Angles(math.sin(now * 0.7) * 0.12, math.sin(now * 0.4) * 0.35, 0))
		set("crown", CFrame.new(0, hop * 0.8 + rear * 1.6, 0) * CFrame.Angles(0, 0, breathe * 0.05))
	elseif twoLegs then
		local lean = rear * 0.16 + draw * 0.14 - roar * 0.1 - snap * 0.24 + flash * 0.05
		set(
			"body",
			CFrame.new(shiver, breathe * 0.1 - crouch * 1.1, 0)
				* CFrame.Angles(lean, 0, math.sin(phase) * 0.07 * stride)
		)
	else
		set(
			"body",
			CFrame.new(shiver, breathe * 0.1 - crouch * 1.5 + rear * 1.6, -rear * 0.8)
				* CFrame.Angles(rear * 0.24 - snap * 0.06, 0, math.sin(phase) * 0.03 * stride)
		)
		set("shell", CFrame.new(0, breathe * 0.12, 0) * CFrame.Angles(0, 0, shiver * 0.15))
	end
	for index = 1, 4 do
		local turn = if index == 1 or index == 4 then 0 else math.pi
		local hip = math.sin(phase + turn) * stride * 0.5
		local lift = math.max(0, math.cos(phase + turn)) * stride
		if twoLegs then
			hip += (if index == 1 then rear * 0.95 else 0) + crouch * 0.18
			set("leg" .. index, CFrame.new(0, lift * 0.7, 0) * CFrame.Angles(hip, 0, 0))
			set(
				"shin" .. index,
				CFrame.Angles(-lift * 0.5 - (if index == 1 then rear * 0.7 else 0), 0, 0)
			)
		else
			local front = index <= 2
			set(
				"leg" .. index,
				CFrame.new(0, lift * 0.9 + crouch * 1.2 + (if front then rear * 0.8 else -rear), 0)
					* CFrame.Angles(hip + (if front then rear * 0.5 else -rear * 0.24), 0, 0)
			)
		end
	end
	local sway = math.sin(now * 1.5)
	set(
		"neck1",
		CFrame.new(0, 0, draw * 1.8 - snap * 2.4 - roar * 0.8)
			* CFrame.Angles(draw * 0.2, sway * 0.09, 0)
	)
	set(
		"head1",
		CFrame.new(0, if soft then -crouch * 0.8 else 0, 0)
			* CFrame.Angles(roar * 0.14 - draw * 0.16 - snap * 0.2, sway * 0.07, sway * 0.02)
	)
	local open = math.max(roar, snap)
	set(
		"jaw1",
		if soft
			then CFrame.new(0, -open * 0.5, -open * 0.4)
			else CFrame.Angles(-0.05 - open * 0.5, 0, 0)
	)
	for index, side in { -1, 1 } do
		if soft then
			set(
				"arm" .. index,
				CFrame.new(0, rear * 2, 0)
					* CFrame.Angles(
						rear * 1.3 + draw * 0.5 + snap * 0.7 + sway * 0.05,
						side * breathe * 0.06,
						0
					)
			)
		else
			local wave = math.sin(now * 9 + index) * (0.05 + roar * 0.35)
			set("arm" .. index, CFrame.Angles(wave + rear * 0.6, 0, 0))
		end
	end
	for index = 1, 4 do
		local tilt = math.sin(now * 1.3 - index * 0.6) * 0.05 + roar * 0.06
		set("tail" .. index, CFrame.Angles(tilt, math.sin(now * 1.8 - index * 0.7) * 0.18, 0))
	end
	if nodes.key then -- winds up fast before a big move; it turns round its own slanted rod
		local axis = Vector3.new(-5.2, 0.8, 3.2).Unit
		beast.model:SetAttribute(
			"Wind",
			((beast.model:GetAttribute("Wind") :: number?) or 0) + 0.03 + charge * 0.35
		)
		set("key", CFrame.fromAxisAngle(axis, beast.model:GetAttribute("Wind") :: number))
	end

	for _, each in beast.order do
		local rest = each.rest
		if soft then
			rest = rest.Rotation + rest.Position * squash
		end
		each.now = (if each.parent then each.parent.now else at) * rest * each.turn
	end
	for index, part in beast.parts do
		local offset = beast.offsets[index]
		if soft then
			part.Size = beast.sizes[index] * squash
			offset = offset.Rotation + offset.Position * squash
		end
		table.insert(parts, part)
		table.insert(frames, beast.owners[index].now * offset)
	end
end

-- The show --------------------------------------------------------------------------------

local function tween(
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

local function effect(
	class: string,
	size: Vector3,
	at: CFrame,
	color: Color3,
	seconds: number,
	see: number?
): any
	local part = plain(class, size, color, NEON)
	part.CFrame = at
	part.Transparency = see or 0
	part.CastShadow = false
	part.Parent = effects
	task.delay(seconds, part.Destroy, part)
	return part
end

-- A flat ring on the ground, of short bars.
local function ring(at: Vector3, r: number, thick: number, color: Color3, seconds: number): { Part }
	local bars = {}
	local count = math.clamp(math.floor(r * 1.4), 14, 30)
	for index = 1, count do
		local turn = CFrame.Angles(0, index / count * math.pi * 2, 0)
		local size = Vector3.new(math.pi * 2 * r / count * 0.86, 0.25, thick)
		local bar =
			effect("Part", size, CFrame.new(at) * turn * CFrame.new(0, 0, r), color, seconds)
		table.insert(bars, bar)
	end
	return bars
end

local function warn(look: Look, mark: Rules.Mark, seconds: number)
	local at = Ground.point(mark.x, mark.z, 0.35)
	local red = Color3.fromRGB(255, 60, 50)
	if mark.wide then
		local face = CFrame.lookAlong(at, Vector3.new(mark.dx, 0, mark.dz))
		local strips = 14
		for index = 1, strips do -- a fan that fills from the mouth outward
			local far = (index - 0.5) / strips * mark.r
			local size = Vector3.new(2 * far * math.tan(mark.wide), 0.2, mark.r / strips * 0.8)
			local spot = face * CFrame.new(0, 0, -far)
			local ground = Ground.at(spot.X, spot.Z) + 0.4
			local strip =
				effect("Part", size, spot + Vector3.yAxis * (ground - spot.Y), red, seconds, 0.8)
			task.delay(index / strips * seconds * 0.9, function()
				strip.Color, strip.Transparency = look.glow, 0.35
			end)
		end
		return
	end
	ring(at, mark.r, 0.8, red, seconds)
	local lying = CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2)
	local disc = effect("Part", Vector3.new(0.2, 1, 1), lying, red, seconds, 0.55)
	disc.Shape = Enum.PartType.Cylinder
	tween(
		disc,
		seconds,
		{ Size = Vector3.new(0.2, mark.r * 2, mark.r * 2) },
		Enum.EasingStyle.Linear
	)
	-- rays that turn on the ground, so it reads as a magic circle
	for index = 1, 8 do
		local turn = CFrame.Angles(0, index * math.pi / 4, 0)
		local ray = effect(
			"WedgePart",
			Vector3.new(0.2, mark.r * 0.16, mark.r * 0.4),
			CFrame.new(at + Vector3.yAxis * 0.1)
				* turn
				* CFrame.new(0, 0, -mark.r * 0.66)
				* CFrame.Angles(0, 0, math.pi / 2),
			look.hot,
			seconds,
			0.2
		)
		tween(ray, seconds, {
			CFrame = CFrame.new(at + Vector3.yAxis * 0.1)
				* CFrame.Angles(0, 0.9, 0)
				* turn
				* CFrame.new(0, 0, -mark.r * 0.66)
				* CFrame.Angles(0, 0, math.pi / 2),
		}, Enum.EasingStyle.Linear)
	end
end

-- The world darkens while a big move builds up, then blinks as it lands.
local mood: ColorCorrectionEffect? = nil
local function darken(seconds: number, tint: Color3)
	local shade = mood
	if not shade then
		shade = Instance.new("ColorCorrectionEffect")
		shade.Name = "BeastMood"
		shade.Parent = Lighting
		mood = shade
	end
	local dark =
		{ Brightness = -0.12, Contrast = 0.2, TintColor = Color3.new(1, 1, 1):Lerp(tint, 0.3) }
	TweenService:Create(shade :: any, TweenInfo.new(seconds * 0.7), dark):Play()
	task.delay(seconds, function()
		(shade :: any).Brightness, (shade :: any).Contrast = 0.22, 0.5
		local clear = { Brightness = 0, Contrast = 0, TintColor = Color3.new(1, 1, 1) }
		TweenService:Create(shade :: any, TweenInfo.new(0.5), clear):Play()
	end)
end

-- Jagged cracks of light that run out over the ground.
local function cracks(look: Look, at: Vector3, r: number, count: number)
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
				local bar = effect(
					"Part",
					Vector3.new(0.9 - step * 0.15, 0.2, way.Magnitude + 0.3),
					CFrame.lookAt((start + goal) / 2, goal),
					if step < 3 then look.hot else look.glow,
					1.5
				)
				task.delay(
					0.7,
					tween,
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
local function streaks(look: Look, at: Vector3, r: number, count: number)
	for index = 1, count do
		local angle = index / count * math.pi * 2 + math.random() * 0.4
		local way = Vector3.new(math.cos(angle), 0.35 + math.random() * 1.3, math.sin(angle)).Unit
		local long = r * (0.5 + math.random() * 0.6)
		local color = if index % 3 == 0
			then Color3.new(1, 1, 1)
			elseif index % 3 == 1 then look.hot
			else look.glow
		local bar = effect("Part", Vector3.new(0.5, 0.5, 1), CFrame.lookAlong(at, way), color, 0.42)
		tween(bar, 0.14, {
			Size = Vector3.new(0.7, 0.7, long),
			CFrame = CFrame.lookAlong(at + way * long * 0.6, way),
		})
		task.delay(0.16, tween, bar, 0.24, {
			Size = Vector3.new(0.05, 0.05, long * 0.7),
			CFrame = CFrame.lookAlong(at + way * long * 1.1, way),
		})
	end
end

-- Broken ground, a shock ring, cracks and streaks.
local function burst(look: Look, at: Vector3, r: number, rocks: number)
	for _, bar in ring(at + Vector3.yAxis * 0.4, r * 0.3, 1.6, look.hot, 0.55) do
		tween(bar, 0.5, {
			CFrame = bar.CFrame.Rotation + at + (bar.Position - at) * 4 * Vector3.new(1, 0.4, 1),
			Size = bar.Size * Vector3.new(4, 1, 0.5),
			Transparency = 1,
		})
	end
	cracks(look, at, r * 1.15, if r > 15 then 9 else 4)
	streaks(look, at, r, if r > 15 then 26 else 10)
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
		if look.shot == "toy" then
			color = TOYS[index % #TOYS + 1]
		elseif look.shot == "glob" then
			color = look.glow:Lerp(look.hot, math.random() * 0.6)
		end
		local rock = effect("Part", size, CFrame.new(low) * tilt, color, 2.2)
		rock.Material = if look.shot == "rock" then Enum.Material.Slate else PLASTIC
		if look.shot == "glob" then
			rock.Shape = Enum.PartType.Ball
		end
		tween(
			rock,
			0.22,
			{ CFrame = CFrame.new(low + Vector3.yAxis * (2.4 + math.random() * 5)) * tilt }
		)
		task.delay(0.24, tween, rock, 0.3, {
			CFrame = CFrame.new(low + Vector3.yAxis * 1.9) * tilt,
		}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(1.6, tween, rock, 0.5, { CFrame = CFrame.new(low - Vector3.yAxis * 2) * tilt })
	end
end

-- One thing falling out of the sky onto a mark: lava rock, slime glob or a giant toy block.
local function fall(look: Look, mark: Rules.Mark, index: number)
	local at = Ground.point(mark.x, mark.z, 2)
	local from = at + Vector3.new(math.random(-14, 14), 75, math.random(-14, 14))
	local wide = mark.r * 0.8
	local color = if look.shot == "toy"
		then TOYS[index % #TOYS + 1]
		elseif look.shot == "glob" then look.glow
		else rgb(84, 62, 62)
	local spin = CFrame.Angles(math.random() * 3, math.random() * 3, 0)
	local body = effect("Part", Vector3.one * wide, CFrame.new(from) * spin, color, 0.5)
	body.Material = if look.shot == "rock" then Enum.Material.CrackedLava else PLASTIC
	if look.shot ~= "toy" then
		body.Shape = Enum.PartType.Ball
	end
	local way = at - from
	local trail = effect(
		"WedgePart",
		Vector3.new(wide * 0.6, wide * 0.6, 22),
		CFrame.lookAlong(from - way.Unit * 11, -way),
		look.glow,
		0.5,
		0.3
	)
	local turned = CFrame.new(at) * spin * CFrame.Angles(2, 1, 0)
	tween(body, 0.45, { CFrame = turned }, Enum.EasingStyle.Linear)
	tween(trail, 0.45, { CFrame = trail.CFrame + way }, Enum.EasingStyle.Linear)
end

-- What shoots up out of the beast before things fall.
local function erupt(look: Look, at: CFrame, seconds: number)
	local top = at.Position + Vector3.yAxis * 22
	for index = 1, 18 do
		task.delay(index / 18 * seconds * 0.6, function()
			local color = if look.shot == "toy"
				then TOYS[index % #TOYS + 1]
				elseif index % 2 == 0 then look.hot
				else look.glow
			local up = Vector3.new(math.random(-10, 10), 55, math.random(-10, 10))
			local bit =
				effect("Part", Vector3.one * (1.5 + math.random() * 2), CFrame.new(top), color, 0.7)
			if look.shot ~= "toy" then
				bit.Shape = Enum.PartType.Ball
			end
			tween(bit, 0.65, { CFrame = CFrame.new(top + up) * CFrame.Angles(4, 3, 0) })
		end)
	end
end

local function breath(look: Look, beast: Beast, mark: Rules.Mark)
	local way = Vector3.new(mark.dx, 0, mark.dz)
	for wave = 0, 15 do
		task.delay(wave * 0.045, function()
			for _ = 1, 3 do
				local from = beast.nodes.head1.now * look.mouth
				local spread = (math.random() - 0.5) * 1.8 * (mark.wide :: number)
				local to = CFrame.Angles(0, spread, 0):VectorToWorldSpace(way) * mark.r
				local goal = Ground.point(mark.x + to.X, mark.z + to.Z, 1)
				local color = if math.random() < 0.4 then look.hot else look.glow
				local size = Vector3.new(1, 1, 4)
				local bit = effect(
					if look.shot == "glob" then "Part" else "WedgePart",
					if look.shot == "glob" then Vector3.one else size,
					CFrame.lookAt(from, goal),
					color,
					0.5
				)
				if look.shot == "glob" then
					bit.Shape = Enum.PartType.Ball
					bit.Material = PLASTIC
				end
				tween(bit, 0.48, {
					CFrame = CFrame.lookAt(goal, goal + (goal - from)),
					Size = if look.shot == "glob" then Vector3.one * 5 else Vector3.new(5, 5, 9),
					Transparency = 0.6,
				}, Enum.EasingStyle.Linear)
			end
		end)
	end
end

-- Plays one big move; `landed` runs when it hits. `close`: near enough for the sky to change.
function Beasts.act(beast: Beast, at: CFrame, data: any, close: boolean, landed: () -> ())
	local look = beast.look
	beast.move = { name = data.move, at = os.clock(), windup = data.windup }
	for _, mark in data.marks do
		warn(look, mark, data.windup)
	end
	if close then
		darken(data.windup, look.glow)
	end
	if data.move == "stars" then
		erupt(look, at, data.windup)
		for index, mark in data.marks do
			task.delay(math.max(0, data.windup - 0.45), fall, look, mark, index)
		end
	end
	task.delay(data.windup, function()
		if data.move == "breath" then
			breath(look, beast, data.marks[1])
		else
			for _, mark in data.marks do
				local rocks = if data.move == "stomp" then 22 else 7
				burst(look, Ground.point(mark.x, mark.z), mark.r, rocks)
			end
		end
		landed()
	end)
end

return Beasts
