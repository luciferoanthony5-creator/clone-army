--!strict
-- The beast bosses: sculpted in art/models/bosses.py, moved by code, and the show around their big moves.
-- The server decides where and when a move lands (server/Beasts.luau); this only draws it.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Ground = require(ReplicatedStorage.Shared.Ground)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Vfx = require(script.Parent.Vfx)

-- A foot stands where it was put until the body has moved too far from it, then steps over.
type Foot = {
	rest: Vector3, -- under its hip, on the ground, from the middle of the beast
	reach: Vector3, -- from the hip to there
	at: Vector3,
	from: Vector3,
	to: Vector3,
	since: number?, -- when it left the ground
	held: boolean, -- up with the body, as when it rears
	hung: boolean, -- was up a moment ago
	pair: number, -- feet of one pair may be up together
	knee: { node: any, thigh: Vector3, shin: Vector3 }?, -- from hip to knee, from knee to the ground
}
type Node = {
	parent: Node?,
	rest: CFrame,
	turn: CFrame,
	now: CFrame,
	foot: Foot?,
	level: boolean?, -- a sole: stays flat however the shin leans
}
type Spring = { x: number, v: number }
type Look = {
	glow: Color3, -- its marks, breath and rings
	hot: Color3,
	mouth: Vector3, -- from the middle of its head
	top: number, -- where the health bar hangs over the joint of the head
	crater: Vector3?, -- where it erupts, from the middle of its body
	stoop: number?, -- how far it sinks into its knees when standing
	soft: boolean?, -- squashes like jelly
	shot: "rock" | "glob", -- what it rains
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
	feet: { Foot },
	springs: { [string]: Spring },
	last: CFrame?, -- where it was the frame before
	speed: Vector3,
	spin: number, -- how fast it turns
	hop: number, -- how far along a hop is; from 1 on it is in the air
	move: any?, -- { name, at, windup, travel }
	faint: number?, -- how see-through it is now
}

local rgb = Color3.fromRGB
local LOOKS: { [string]: Look } = {
	["Old Kaboom"] = {
		glow = rgb(255, 106, 28),
		hot = rgb(255, 214, 90),
		mouth = Vector3.new(0, -0.8, -5.8),
		top = 8,
		crater = Vector3.new(0, 14, 0),
		stoop = 1.5,
		shot = "rock",
	},
	["Bonejaw"] = {
		glow = rgb(255, 92, 40),
		hot = rgb(255, 196, 110),
		mouth = Vector3.new(0, -1, -6),
		top = 12,
		stoop = 0.9,
		shot = "rock",
	},
	["King Gloop"] = {
		glow = rgb(40, 214, 140),
		hot = rgb(200, 255, 130),
		mouth = Vector3.new(0, -1, -8.5),
		top = 18,
		soft = true,
		shot = "glob",
	},
}

local Beasts = {}
-- Set by the game: a foot or a whole jelly comes down. `weight`: 1 for a plain step.
Beasts.onStep = function(_at: Vector3, _weight: number) end
local PLASTIC = Enum.Material.SmoothPlastic
local plain, tween, effect, ring, burst = Vfx.plain, Vfx.tween, Vfx.effect, Vfx.ring, Vfx.burst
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
		feet = {},
		springs = {},
		last = nil,
		speed = Vector3.zero,
		spin = 0,
		hop = 0,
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
	for index = 1, 4 do
		local sole = beast.nodes["foot" .. index]
		if sole then
			sole.level = true
		end
		local leg = from["leg" .. index] :: BasePart?
		if leg then
			local hip = leg:GetAttribute("Pivot") :: Vector3
			local shin = from["shin" .. index] :: BasePart?
			local under = shin or leg
			local rest = Vector3.new(under.Position.X, 0, under.Position.Z)
			local foot: Foot = {
				rest = rest,
				reach = rest - hip,
				at = Vector3.zero,
				from = Vector3.zero,
				to = Vector3.zero,
				since = nil,
				held = false,
				hung = false,
				pair = if index == 1 or index == 4 then 1 else 2,
				knee = nil,
			}
			if shin then
				local bend = shin:GetAttribute("Pivot") :: Vector3
				foot.knee =
					{ node = beast.nodes["shin" .. index], thigh = bend - hip, shin = rest - bend }
			end
			beast.nodes["leg" .. index].foot = foot
			table.insert(beast.feet, foot)
		end
	end
	-- the health bar hangs on this
	local top = plain("Part", Vector3.one * 0.2, Color3.new())
	top.Name = "Head"
	top.Transparency = 1
	hold(top, beast.nodes.head1, CFrame.new(0, beast.look.top, 0))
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

-- A weight on a spring: `rate` is how fast it swings, `calm` how soon it stops (1: no swing).
local function spring(
	beast: Beast,
	name: string,
	goal: number,
	rate: number,
	calm: number,
	dt: number
): number
	local it = beast.springs[name]
	if not it then
		it = { x = goal, v = 0 }
		beast.springs[name] = it
	end
	local steps = math.ceil(dt * 120)
	local slice = dt / steps
	for _ = 1, steps do
		it.v += (rate * rate * (goal - it.x) - 2 * calm * rate * it.v) * slice
		it.x += it.v * slice
	end
	return it.x
end

local function push(beast: Beast, name: string, by: number)
	local it = beast.springs[name]
	if it then
		it.v += by
	end
end

local FRONT = -1 -- a foot whose rest is on this side of 0 is a front foot
-- Moves the feet; each one that lands jolts the body and tells the game.
local function walk(beast: Beast, at: CFrame, now: number)
	local pace = beast.speed.Magnitude
	local swing = math.clamp(0.42 - pace * 0.009, 0.24, 0.42) -- seconds a foot is up
	local up = 0 -- the pair that is in the air
	for _, foot in beast.feet do
		if foot.hung and not foot.held then -- the body came down, and the foot with it
			foot.at, foot.hung = Ground.point(foot.at.X, foot.at.Z), false
		end
		if foot.since then
			up = foot.pair
		end
	end
	-- the pair that is furthest behind goes first
	local worst, far = 0, if pace > 1.5 then 2.6 else 3.4
	for _, foot in beast.feet do
		local goal = at * foot.rest
		local off = ((goal - foot.at) * Vector3.new(1, 0, 1)).Magnitude
		if off > 16 then -- it was moved there, or came into view
			foot.at, foot.since = Ground.point(goal.X, goal.Z), nil
		elseif off > far and up == 0 and not foot.held then
			worst, far = foot.pair, off
		end
	end
	for index, foot in beast.feet do
		if foot.pair == worst then
			local goal = at * foot.rest + beast.speed * (swing + 0.1)
			foot.from, foot.to = foot.at, Ground.point(goal.X, goal.Z)
			foot.since = now + (if index > 2 then 0 else 0.07) -- the hind one leads a little
		end
		local since = foot.since
		if since and now > since then
			local share = (now - since) / swing
			if share < 1 then
				foot.at = foot.from:Lerp(foot.to, ease(share))
					+ Vector3.yAxis * 2.6 * math.sin(share ^ 0.8 * math.pi)
			else
				foot.at, foot.since = foot.to, nil
				local ahead = if foot.rest.Z * FRONT > 0 then 1 else -1
				local side = if foot.rest.X > 0 then 1 else -1
				push(beast, "drop", -5 - pace * 0.25)
				push(beast, "pitch", -ahead * (0.25 + pace * 0.02))
				push(beast, "roll", -side * (0.3 + pace * 0.02))
				Beasts.onStep(foot.at, 0.6 + pace * 0.03)
			end
		end
	end
end

local function onto(from: Vector3, to: Vector3): CFrame -- the turn that brings one way onto another
	local axis = from:Cross(to)
	return if axis.Magnitude > 0.01
		then CFrame.fromAxisAngle(axis.Unit, from:Angle(to))
		else CFrame.identity
end

-- Puts a leg between its hip and its foot, wherever the body has gone.
local function stretch(node: Node, hip: CFrame, foot: Foot)
	local want = hip:PointToObjectSpace(foot.at)
	local knee = foot.knee
	if knee then -- the knee gives way forward, as far as the distance asks
		local a, b = knee.thigh.Magnitude, knee.shin.Magnitude
		local far = math.clamp(want.Magnitude, math.abs(a - b) + 0.3, a + b - 0.05)
		local along = (a * a - b * b + far * far) / (2 * far)
		local out = math.sqrt(math.max(0, a * a - along * along))
		local way = want.Unit
		local ahead = -Vector3.zAxis
		ahead = (ahead - way * ahead:Dot(way)).Unit
		node.turn = onto(knee.thigh, way * along + ahead * out)
		local joint = hip * node.turn * knee.node.rest
		knee.node.turn = onto(knee.shin, joint:PointToObjectSpace(foot.at))
		return
	end
	local turn = onto(foot.reach, want)
	local more = math.clamp(want.Magnitude - foot.reach.Magnitude, -2, 2)
	node.turn = CFrame.new(want.Unit * more) * turn
end

-- Adds this frame's parts and places to the lists for BulkMoveTo. Nothing here is a loop played
-- over and over: the feet carry the body, and the rest hangs on springs.
-- bite: 1 just struck, falling to 0; flash: 1 just hurt.
-- A boss between the camera and the player, or round the camera, turns see-through: it would fill the screen.
function Beasts.clear(beast: Beast, eye: Vector3, hero: Vector3?, dt: number)
	local at, size = beast.model:GetBoundingBox()
	local wide = math.max(size.X, size.Z) * 0.45
	local away = at.Position - eye
	local hides = (away * Vector3.new(1, 0, 1)).Magnitude < wide
		and eye.Y < at.Position.Y + size.Y * 0.55
	if hero and not hides then
		local way = hero - eye
		local along = away:Dot(way.Unit)
		if along > 0 and along < way.Magnitude - 2 then
			hides = (away - way.Unit * along).Magnitude < wide
		end
	end
	local old = beast.faint or 0
	local now = math.clamp(old + (if hides then dt else -dt) * 5, 0, 0.75)
	if now ~= old then
		beast.faint = now
		for _, part in beast.parts do
			part.LocalTransparencyModifier = now
		end
	end
end

function Beasts.pose(
	beast: Beast,
	at: CFrame,
	dt: number,
	bite: number,
	flash: number,
	parts: { BasePart },
	frames: { CFrame }
)
	local now = os.clock()
	dt = math.clamp(dt, 0.001, 0.1)
	local last = beast.last or at
	local gone = at.Position - last.Position
	local slow = math.min(1, dt * 8)
	if gone.Magnitude > 20 then
		beast.speed = Vector3.zero
	else
		beast.speed = beast.speed:Lerp(gone * Vector3.new(1, 0, 1) / dt, slow)
	end
	local _, yaw = last:ToObjectSpace(at):ToOrientation()
	beast.spin += (math.clamp(yaw / dt, -6, 6) - beast.spin) * slow
	beast.last = at
	local pace = beast.speed.Magnitude
	local breathe = math.sin(now * 2)

	-- rear: up on the hind legs. draw: head pulled back. roar: mouth open. crouch: weight dropped.
	-- charge: how far along a wind-up is. fly: height of a leap. back: leaning away before a run.
	-- whip: wound round for a blow with the tail. fore: nose down, less than 0 up.
	local rear, draw, roar, crouch, charge, fly, back = 0, 0, 0, 0, 0, 0, 0
	local whip, fore = 0, 0
	local move = beast.move
	if move then
		local since = now - move.at
		local after = since - move.windup
		charge = if after < 0 then since / move.windup else 0
		if after > 1 then
			beast.move = nil
		elseif move.name == "stomp" then
			rear = if after < -0.12 then ease(charge * 1.3) else math.clamp(-after / 0.12, 0, 1)
			roar = rear
		elseif move.name == "breath" then
			draw = ease(charge)
			roar = if after < 0 then 0.25 else 1 - ease((after - 0.6) / 0.3)
			crouch = if after < 0 then 0 else roar * 0.4
		elseif move.name == "rush" then
			back = if after < -0.1 then ease(charge * 1.4) else 0
			crouch = if after < 0.5 then 0.7 else 0
			roar = if after > -0.1 and after < 0.6 then 1 else charge * 0.3
		elseif move.name == "sweep" then
			whip = if after < -0.12
				then -0.75 * ease(charge * 1.3)
				else -0.75 + 1.75 * ease((after + 0.12) / 0.22) - ease((after - 0.35) / 0.5)
			crouch = if after < 0.4 then 0.6 else 0
			roar = if after > -0.2 and after < 0.5 then 1 else 0.2
		elseif move.name == "split" then -- draws itself up, then stamps
			fore = if after < -0.12
				then -0.3 * ease(charge * 1.4)
				else 0.22 * (1 - ease(after / 0.7))
			roar = if after < 0.6 then ease(charge * 2) + (if after > 0 then 1 else 0) else 0
		elseif move.name == "leap" or move.name == "pounce" then
			local share = (since - move.travel.start) / move.travel.seconds
			crouch = if share < 0 then ease(since / move.travel.start) * 1.5 else 0
			fly = if share > 0 and share < 1 then 4 * share * (1 - share) else 0
			fore = if share > 0 and share < 1 then 0.5 * share - 0.2 else 0
			roar = if share > 0 and after < 0.3 then 1 else 0
		elseif move.name == "ripple" then
			rear = if after < 0 then ease(charge) * 0.75 else 0
			roar = if after < 0.5 then ease(charge * 2) else 0
		else -- erupt, spit
			crouch = if after < -0.9 then ease(charge * 2.4) else 0
			roar = if after < 0.2 then ease(charge * 2) else 0
			draw = if after < -0.9 then ease(charge * 2.4) * 0.6 else 0
		end
		if after > 0 and not move.hit then -- the weight comes down
			move.hit = true
			local hard = if move.name == "stomp"
					or move.name == "leap"
					or move.name == "ripple"
					or move.name == "pounce"
					or move.name == "split"
				then 1
				else 0.35
			push(beast, "drop", -26 * hard)
			push(beast, "tall", -8.5 * hard)
			push(beast, "crown", 20 * hard)
			push(beast, "neck", -3 * hard)
		elseif after > -0.9 and not move.shot and (move.name == "erupt" or move.name == "spit") then
			move.shot = true -- the kick of what it throws
			push(beast, "drop", -14)
			push(beast, "tall", 6)
			push(beast, "neck", -4)
		end
	end
	local snap = math.sin(math.clamp(bite * 1.5, 0, 1) * math.pi)
	local shiver = math.sin(now * 55) * charge * 0.12
	if flash > 0.9 then -- a blow rocks it
		push(beast, "roll", (math.random() - 0.5) * 0.35)
		push(beast, "tall", -0.35)
	end

	local nodes = beast.nodes
	local function set(id: string, turn: CFrame)
		local node = nodes[id]
		if node then
			node.turn = turn
		end
	end
	local soft = beast.look.soft
	local squash = Vector3.one
	local pitch, roll, drop = 0, 0, 0
	if soft then -- a sack of jelly: it gathers, throws itself up, and slaps down again
		local AIR, REST = 0.5, 0.2
		if pace > 2 or beast.hop > 0 then
			local was = beast.hop
			beast.hop += dt / (if was < 1 then REST else AIR)
			if was < 1 and beast.hop >= 1 then
				push(beast, "tall", 3.4)
			elseif beast.hop >= 2 then
				beast.hop = 0
				push(beast, "tall", -4.6)
				push(beast, "crown", 11)
				Beasts.onStep(at.Position, 1.2)
			end
		end
		local air = math.max(0, beast.hop - 1)
		local low = if beast.hop > 0 and beast.hop < 1 then 0.14 else 0
		local tall = spring(
			beast,
			"tall",
			1 + breathe * 0.02 + rear * 0.3 - crouch * 0.26 - low + math.min(fly, 0.6) * 0.25,
			13,
			0.16,
			dt
		)
		tall = math.clamp(tall, 0.5, 1.6)
		squash = Vector3.new(1 / math.sqrt(tall), tall, 1 / math.sqrt(tall))
		pitch = spring(beast, "pitch", -pace * 0.008 - snap * 0.2 + draw * 0.2, 9, 0.3, dt)
		roll = spring(beast, "roll", beast.spin * 0.05, 9, 0.25, dt)
		drop = 14 * air * (1 - air) + fly * 24
		set("body", CFrame.new(shiver, drop, 0) * CFrame.Angles(pitch, 0, roll))
		-- those he swallowed drift on after he stops
		local drift = spring(beast, "drift", beast.spin * -0.25, 4, 0.2, dt)
		set("inside", CFrame.Angles(math.sin(now * 0.7) * 0.06 - pitch * 0.5, drift * 0.5, -roll))
		local crown = math.max(0, spring(beast, "crown", 0, 15, 0.22, dt))
		set("crown", CFrame.new(0, crown, 0) * CFrame.Angles(pitch * 0.8, 0, roll * 1.6))
	else
		walk(beast, at, now)
		-- the ground under the feet tilts the body, and a lifted foot lets it sag that way
		local front, hind, left, right = 0, 0, 0, 0
		local two = #beast.feet == 2
		for _, foot in beast.feet do
			local high = foot.at.Y - at.Y
			if foot.held then
				high = 0 -- it hangs from the body, so it cannot carry it
			elseif foot.since then
				high = -0.7
			end
			if two then
				front += high / 2
				hind += high / 2
				high *= 2
			elseif foot.rest.Z * FRONT > 0 then
				front += high / 2
			else
				hind += high / 2
			end
			if foot.rest.X > 0 then
				right += high / 2
			else
				left += high / 2
			end
			foot.held = fly > 0 or (rear > 0.02 and foot.rest.Z * FRONT > 0)
		end
		pitch = spring(
			beast,
			"pitch",
			(front - hind) / 17
				+ rear * 0.42
				+ back * 0.1
				- snap * (if two then 0.2 else 0.09)
				- pace * (if two then 0.007 else 0.003)
				- fore,
			11,
			0.3,
			dt
		)
		roll = spring(beast, "roll", (right - left) / 16 + beast.spin * 0.04, 9, 0.28, dt)
		drop = spring(
			beast,
			"drop",
			(front + hind) / 2
				+ breathe * 0.12
				- (beast.look.stoop or 0)
				- crouch * (if two then 2.6 else 1.7)
				+ rear * 3.4,
			14,
			0.3,
			dt
		)
		drop = math.max(drop, -3.4)
		pitch, roll = math.clamp(pitch, -0.35, 0.6), math.clamp(roll, -0.3, 0.3)
		set("body", CFrame.new(
			shiver - (if two then (right - left) * 0.9 else 0), -- on two legs: over the one that stands
			drop + fly * 11,
			-snap * 1.4 + back * 3.4
		) * CFrame.Angles(0, whip, 0) * CFrame.Angles(pitch, 0, roll))
		-- the rocks over the crater float, and are thrown up by every heavy blow
		local rocks = spring(beast, "crown", breathe * 0.35 + roar * 2.4, 9, 0.3, dt)
		set("rocks", CFrame.new(0, math.max(rocks, -0.8), 0) * CFrame.Angles(0, now * 0.4, 0))
	end

	-- neck and head: held level, looking where it turns, with their own weight
	local neck = spring(beast, "neck", draw * 0.2 - pitch * 0.55 - back * 0.22, 10, 0.3, dt)
	local look =
		spring(beast, "look", math.clamp(beast.spin * 0.22, -0.5, 0.5) - whip * 0.7, 7, 0.45, dt)
	local idle = math.sin(now * 0.9) * 0.07 * (1 - math.min(1, pace / 8))
	if soft then -- a face in the jelly cannot turn away from it
		neck, look, idle = 0, look * 0.12, 0
	end
	local reach = CFrame.new(0, 0, draw * 1.8 - snap * 2.4 - roar * 0.8)
	if nodes.neck2 then -- a neck of two links rises for a roar; the second comes a beat after
		local late = spring(beast, "neck2", neck * 0.5 + roar * 0.24, 8, 0.4, dt)
		set("neck1", reach * CFrame.Angles(neck * 0.6 + roar * 0.2, look * 0.3 + idle, 0))
		set("neck2", CFrame.Angles(late, look * 0.3 + idle, 0))
		set("brows", CFrame.new(0, roar * 0.3 - snap * 0.25, 0))
	else
		set("neck1", reach * CFrame.Angles(neck, look * 0.5 + idle, 0))
	end
	set(
		"head1",
		CFrame.new(0, if soft then -crouch * 0.8 else 0, 0)
			* CFrame.Angles(
				roar * 0.14 - draw * 0.16 - snap * 0.2 + neck * 0.4,
				look * 0.6 + idle,
				-roll * 0.5
			)
	)
	local open = spring(beast, "jaw", math.max(roar, snap), 24, 0.45, dt)
	set(
		"jaw1",
		if soft
			then CFrame.new(0, -open * 0.5, -open * 0.4)
			else CFrame.Angles(-0.05 - math.clamp(open, -0.05, 1.3) * 0.5, 0, 0)
	)
	for index, side in { -1, 1 } do -- fists that swing with the hops and come down one after the other
		local mine = if bite > 0
				and beast.springs.fist
				and beast.springs.fist.x > 0 == (side > 0)
			then snap
			else snap * 0.3
		local step = 0 -- walking, an arm goes forward with the foot of the other side
		local other = if #beast.feet == 2 then beast.feet[3 - index] else nil
		if other then
			local ahead = other.rest.Z - at:PointToObjectSpace(other.at).Z
			step = math.clamp(ahead * 0.14, -0.6, 0.6)
		end
		local swing = spring(
			beast,
			"arm" .. index,
			rear * 1.4 + draw * 0.8 + fly * 1.2 + mine * 1.1 - pitch + step - fore * 2.2,
			11,
			0.25,
			dt
		)
		local wide = if other then math.abs(whip) * 0.9 + 0.1 else 0 -- arms fly out in the great turn
		set(
			"arm" .. index,
			CFrame.Angles(swing, side * (breathe * 0.05 + swing * 0.12), -side * wide)
		)
		-- the forearm comes a beat after
		local lag = spring(beast, "fore" .. index, 0.35 + swing * 0.55 + mine * 0.5, 7, 0.3, dt)
		set("fore" .. index, CFrame.Angles(math.clamp(lag, 0, 1.6), 0, 0))
	end
	if bite > 0.95 then
		beast.springs.fist = { x = if math.random() < 0.5 then 1 else -1, v = 0 }
	end
	local bend, dip = -beast.spin * 0.3 + whip * 0.55, -pitch * 0.6 -- each piece of the tail follows the one before
	for index = 1, 4 do
		if nodes["tail" .. index] then
			bend = spring(
				beast,
				"bend" .. index,
				bend + math.sin(now * 1.6 - index) * 0.06,
				8,
				0.2,
				dt
			)
			dip = spring(beast, "dip" .. index, dip, 9, 0.2, dt)
			set("tail" .. index, CFrame.Angles(dip, bend, 0))
		end
	end

	for _, node in beast.order do
		local rest = node.rest
		if soft then
			rest = rest.Rotation + rest.Position * squash
		end
		local hip = (if node.parent then node.parent.now else at) * rest
		local foot = node.foot
		if foot then
			if foot.held then -- hangs from the raised body, and is planted again when it comes down
				foot.at = hip
					* (foot.reach + Vector3.new(0, 1.2, 1.5) * rear + Vector3.new(0, 2.5, 3) * fly)
				foot.since, foot.hung = nil, true
			elseif foot.at.Y > at.Y + 5 then
				foot.at = Ground.point(foot.at.X, foot.at.Z)
			end
			stretch(node, hip, foot)
		end
		if node.level then
			node.turn = hip.Rotation:Inverse() * at.Rotation
		end
		node.now = hip * node.turn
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
	if mark.across then
		local face = CFrame.lookAlong(at, Vector3.new(mark.dx, 0, mark.dz))
		local rows = math.ceil(mark.r / 5)
		for index = 1, rows do -- arrows that light up along the way it will run
			local far = (index - 0.5) / rows * mark.r
			for side = -1, 1, 2 do
				local spot = face * CFrame.new(side * mark.across * 0.46, 0, -far)
				local ground = Ground.at(spot.X, spot.Z) + 0.4
				local bar = effect(
					"Part",
					Vector3.new(mark.across * 1.05, 0.2, 1.6),
					spot * CFrame.Angles(0, side * -0.45, 0) + Vector3.yAxis * (ground - spot.Y),
					red,
					seconds,
					0.6
				)
				task.delay(index / rows * seconds * 0.85, function()
					bar.Color, bar.Transparency = look.glow, 0.2
				end)
			end
		end
		return
	elseif mark.inner then
		ring(at, mark.r, 0.8, red, seconds)
		ring(at, mark.inner, 0.8, rgb(120, 255, 140), seconds) -- green: safe in here
		for index = 1, 28 do
			local turn = CFrame.Angles(0, index / 28 * math.pi * 2, 0)
			local middle = CFrame.new(at) * turn * CFrame.new(0, 0, -(mark.r + mark.inner) / 2)
			local spoke = effect(
				"Part",
				Vector3.new(2.4, 0.2, 1),
				CFrame.new(at) * turn * CFrame.new(0, 0, -mark.inner),
				red,
				seconds,
				0.45
			)
			tween(spoke, seconds, {
				CFrame = middle,
				Size = Vector3.new(2.4, 0.2, mark.r - mark.inner),
			}, Enum.EasingStyle.Linear)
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

-- A lump thrown out of the beast: up in an arc, turning, with a tail, down onto its mark.
local AIR = 0.9
local function lob(look: Look, from: Vector3, mark: Rules.Mark)
	local to = Ground.point(mark.x, mark.z, 1)
	local wide = mark.r * 0.75
	local glob = look.shot == "glob"
	local body = effect(
		"Part",
		Vector3.one * wide,
		CFrame.new(from),
		if glob then look.glow else rgb(84, 62, 62),
		AIR
	)
	body.Material = if glob then Enum.Material.Glass else Enum.Material.CrackedLava
	body.Shape = Enum.PartType.Ball
	local high = 26 + (to - from).Magnitude * 0.25
	local tumble = Vector3.new(math.random(), math.random(), math.random()).Unit
	local shed = 0
	Vfx.during(AIR, function(share)
		if not body.Parent then
			return
		end
		local spot = from:Lerp(to, share) + Vector3.yAxis * high * 4 * share * (1 - share)
		body.CFrame = CFrame.new(spot) * CFrame.fromAxisAngle(tumble, share * 9)
		if glob then -- jelly wobbles in the air
			local pull = 1 + math.sin(share * 22) * 0.16
			body.Size = Vector3.new(wide / pull, wide * pull, wide / pull)
		end
		if share > shed then -- sparks or drops fall behind
			shed += 0.07
			local bit =
				effect("Part", Vector3.one * wide * 0.4, CFrame.new(spot), look.hot, 0.5, 0.15)
			bit.Shape = Enum.PartType.Ball
			tween(bit, 0.48, { Size = Vector3.one * 0.1, Position = spot - Vector3.yAxis * 4 })
		end
	end)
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
function Beasts.act(beast: Beast, data: any, close: boolean, landed: () -> ())
	local look = beast.look
	beast.move = {
		name = data.move,
		at = os.clock(),
		windup = data.windup,
		travel = data.travel,
	}
	for _, mark in data.marks do
		warn(look, mark, data.windup)
	end
	if close then
		darken(data.windup, look.glow)
	end
	if data.move == "erupt" or data.move == "spit" then
		task.delay(math.max(0, data.windup - AIR), function()
			local from = if look.crater
				then beast.nodes.body.now * look.crater
				else beast.nodes.head1.now * look.mouth
			Vfx.nova(look, from, 9, 16)
			for index, mark in data.marks do
				task.delay(index * 0.02, lob, look, from, mark)
			end
		end)
	end
	task.delay(data.windup, function()
		local mark = data.marks[1]
		if data.move == "breath" then
			breath(look, beast, mark)
		elseif data.move == "rush" then -- it ploughs the ground open as it goes
			for index = 1, 6 do
				task.delay(index / 6 * data.travel.seconds, function()
					local far = (mark.r - 8) * index / 6
					local x, z = mark.x + mark.dx * far, mark.z + mark.dz * far
					burst(look, Ground.point(x, z), 8, 7)
				end)
			end
		elseif data.move == "split" then -- the ground opens along every line, from its foot outward
			for index = 1, 5 do
				task.delay((index - 1) * 0.05, function()
					for _, line in data.marks do
						local far = line.r * index / 5 - 3
						local spot = Ground.point(line.x + line.dx * far, line.z + line.dz * far)
						local low = CFrame.lookAlong(
							spot - Vector3.yAxis * 6,
							Vector3.new(line.dx, 0, line.dz)
						) * CFrame.Angles(0.35, index * 2, 0)
						local spike =
							effect("WedgePart", Vector3.new(4.4, 9, 4.4), low, rgb(74, 66, 70), 1.5)
						spike.Material = Enum.Material.Basalt
						tween(spike, 0.12, { CFrame = low + Vector3.yAxis * 7 })
						task.delay(0.9, tween, spike, 0.5, { CFrame = low })
						Vfx.streaks(look, spot, 5, 3)
					end
				end)
			end
			burst(look, Ground.point(mark.x, mark.z), 10, 12)
		elseif data.move == "ripple" then -- three walls of jelly run outward
			for wave = 0, 2 do
				task.delay(wave * 0.12, function()
					local middle = Ground.point(mark.x, mark.z, 1)
					for _, bar in ring(middle, mark.inner, 3 - wave * 0.7, look.glow, 0.6) do
						local out = (bar.Position - middle) * (mark.r / mark.inner)
						tween(bar, 0.58, {
							CFrame = bar.CFrame.Rotation + middle + out,
							Size = bar.Size * Vector3.new(mark.r / mark.inner, 0.3, 1),
							Transparency = 0.7,
						})
					end
				end)
			end
			burst(look, Ground.point(mark.x, mark.z), mark.inner, 10)
		else
			for _, each in data.marks do
				local rocks = if each.r > 15 then 22 else 7
				burst(look, Ground.point(each.x, each.z), each.r, rocks)
			end
		end
		landed()
	end)
end

return Beasts
