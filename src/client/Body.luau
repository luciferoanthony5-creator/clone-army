--!strict
-- How a body moves in an attack: poses by the second, set on the joints on top of the walking
-- animation. The player's own starts with the key press (init), everyone else's with the server's
-- message (Show). The blocky R6 body has fewer joints, so there only the arms move.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Gear = require(ReplicatedStorage.Shared.Gear)

-- right, left: how far that arm is raised (0 hangs, 1.6 straight ahead, 3 straight up).
-- A sword points forward out of a hanging hand, so it stands straight up at 1.6.
-- out: the blade turned to the right, away from the body. lean: forward. drop: studs into the knees. turn: round, like a spinning top.
-- rx, lx: that arm swung to the left. re, le: the elbow bent. twist: the chest to the left.
-- blade: the hand turned down, so that at 1.4 a sword goes on from the arm.
type Pose = {
	at: number,
	right: number?,
	left: number?,
	rx: number?,
	lx: number?,
	re: number?,
	le: number?,
	lean: number?,
	twist: number?,
	drop: number?,
	turn: number?,
	out: number?,
	blade: number?,
	guard: number?, -- the shield turned to the front (0 to 1)
}

local Body = {}

local SPIN = math.pi * 2
local MOVES: { [string]: { Pose } } = {
	DashCut = { -- crouches, then runs low with both arms behind and the blade out at the side
		{ at = 0 },
		{ at = 0.12, right = -0.5, left = -0.3, lean = 0.45, drop = 0.7, out = 0.8 },
		{ at = 0.18, right = -0.7, left = -0.9, lean = 0.85, drop = 0.6, out = 1.35 },
		{ at = 0.96, right = -0.7, left = -0.9, lean = 0.85, drop = 0.6, out = 1.35 },
		{ at = 1.03, right = 0.7, left = -0.6, lean = 0.35, drop = 0.9, out = 1.2 },
		{ at = 1.2, right = 0.6, left = -0.5, lean = 0.3, drop = 0.8, out = 1.2 },
		{ at = 1.4 },
	},
	CutStorm = {
		{ at = 0 },
		{ at = 0.08, right = 1.5, left = 1.3, lean = 0.2, drop = 0.4 },
		{ at = 0.7, right = 1.5, left = 1.3, lean = 0.2, drop = 0.4, turn = SPIN * 2 },
		{ at = 0.9, turn = SPIN * 2 },
	},
	Stomp = {
		{ at = 0 },
		{ at = 0.28, right = 2.7, left = 2.7, lean = -0.3, drop = -0.7 },
		{ at = 0.36, right = 2.8, left = 2.8, lean = -0.3, drop = -0.8 },
		{ at = 0.45, right = 0.7, left = 0.7, lean = 0.75, drop = 1.1 },
		{ at = 0.8, right = 0.6, left = 0.6, lean = 0.7, drop = 1 },
		{ at = 1.2 },
	},
	BigFist = {
		{ at = 0 },
		{ at = 0.35, right = 3, left = 0.6, lean = -0.3, turn = -0.5 },
		{ at = 0.5, right = 3.1, left = 0.6, lean = -0.35, turn = -0.55 },
		{ at = 0.6, right = 0.8, left = -0.5, lean = 0.8, drop = 0.9, turn = 0.4 },
		{ at = 0.95, right = 0.8, left = -0.5, lean = 0.75, drop = 0.9, turn = 0.4 },
		{ at = 1.35 },
	},
	StarDrop = {
		{ at = 0 },
		{ at = 0.25, right = 1.3, left = 1, lean = -0.25 },
		{ at = 0.45, right = 1.4, left = 1, lean = -0.3 },
		{ at = 0.6, right = 0.2, left = -0.3, lean = 0.45, drop = 0.3 },
		{ at = 1 },
	},
	MagicRing = {
		{ at = 0 },
		{ at = 0.3, right = 0.9, left = 2.4, lean = -0.15 },
		{ at = 1.6, right = 1, left = 2.6, lean = -0.2 },
		{ at = 2 },
	},
}

-- The plain hits. A punch is a step into it: the fist is pulled back, then the whole chest turns.
MOVES.PunchRight = {
	{ at = 0 },
	{
		at = 0.11,
		right = -0.5,
		re = 1.9,
		left = 1.1,
		le = 1.2,
		twist = -0.75,
		lean = -0.05,
		drop = 0.35,
	},
	{ at = 0.18, right = 1.6, rx = 0.3, left = 0.3, le = 1.7, twist = 0.7, lean = 0.4, drop = 0.6 },
	{
		at = 0.34,
		right = 1.55,
		rx = 0.3,
		left = 0.3,
		le = 1.7,
		twist = 0.75,
		lean = 0.4,
		drop = 0.6,
	},
	{ at = 0.6 },
}
MOVES.PunchLeft = {
	{ at = 0 },
	{
		at = 0.11,
		left = -0.5,
		le = 1.9,
		right = 1.1,
		re = 1.2,
		twist = 0.75,
		lean = -0.05,
		drop = 0.35,
	},
	{
		at = 0.18,
		left = 1.6,
		lx = -0.3,
		right = 0.3,
		re = 1.7,
		twist = -0.7,
		lean = 0.4,
		drop = 0.6,
	},
	{
		at = 0.34,
		left = 1.55,
		lx = -0.3,
		right = 0.3,
		re = 1.7,
		twist = -0.75,
		lean = 0.4,
		drop = 0.6,
	},
	{ at = 0.6 },
}
MOVES.Hammer = { -- the last of the row: both fists up, then down on the ground
	{ at = 0 },
	{ at = 0.12, right = 2.7, re = 0.6, left = 2.7, le = 0.6, lean = -0.35, drop = 0.1 },
	{ at = 0.18, right = 2.9, re = 0.5, left = 2.9, le = 0.5, lean = -0.4, drop = 0.1 },
	{ at = 0.26, right = 0.9, left = 0.9, lean = 0.85, drop = 1.1 },
	{ at = 0.5, right = 0.85, left = 0.85, lean = 0.8, drop = 1.1 },
	{ at = 0.8 },
}
MOVES.Thrown = { -- hit by the last of the row: bent backwards in the air, then caught on bent knees
	{ at = 0 },
	{ at = 0.07, right = 1.2, rx = -0.4, left = 1.2, lx = 0.4, lean = -0.7 },
	{ at = 0.3, right = 1.5, rx = -0.5, left = 1.5, lx = 0.5, lean = -0.8 },
	{ at = 0.42, right = 0.4, left = 0.5, lean = 0.5, drop = 1.1 },
	{ at = 0.55, right = 0.3, left = 0.4, lean = 0.4, drop = 0.9 },
	{ at = 0.75 },
}
MOVES.Cast = { -- the staff is drawn in, then pushed at the enemy
	{ at = 0 },
	{ at = 0.08, right = 0.5, re = 1.1, left = 0.7, twist = -0.4 },
	{ at = 0.14, right = 1.35, rx = 0.2, left = -0.4, twist = 0.45, lean = 0.2 },
	{ at = 0.28, right = 1.3, rx = 0.2, left = -0.4, twist = 0.45, lean = 0.2 },
	{ at = 0.46 },
}

-- The Archer: the left arm holds the bow out, the right hand draws to the cheek and lets go.
MOVES.Shoot = {
	{ at = 0 },
	{ at = 0.07, left = 1.55, lx = 0.35, right = 1.5, rx = 0.5, re = 1.5, twist = -0.5 },
	{ at = 0.13, left = 1.55, lx = 0.45, right = 1.45, rx = -0.2, re = 2.1, twist = -0.6 },
	{ at = 0.2, left = 1.55, lx = 0.45, right = 1.3, rx = -0.9, re = 1.2, twist = -0.6 },
	{ at = 0.42 },
}
MOVES.PowerShot = { -- wide legs, a long draw, then the arm flies back
	{ at = 0 },
	{
		at = 0.12,
		left = 1.5,
		lx = 0.35,
		right = 1.5,
		rx = 0.5,
		re = 1.4,
		twist = -0.4,
		lean = 0.15,
		drop = 0.5,
	},
	{
		at = 0.33,
		left = 1.55,
		lx = 0.6,
		right = 1.45,
		rx = -0.4,
		re = 2.2,
		twist = -0.8,
		lean = -0.15,
		drop = 0.8,
	},
	{
		at = 0.42,
		left = 1.6,
		lx = 0.5,
		right = 1,
		rx = -1.5,
		re = 0.4,
		twist = -0.7,
		lean = -0.2,
		drop = 0.7,
	},
	{ at = 0.62, left = 1.5, lx = 0.5, right = 0.9, rx = -1.4, twist = -0.6, drop = 0.5 },
	{ at = 0.9 },
}
MOVES.ArrowRain = { -- shoots straight at the sky, twice
	{ at = 0 },
	{ at = 0.16, left = 2.7, right = 2.4, re = 1.6, lean = -0.35, drop = 0.4 },
	{ at = 0.26, left = 2.8, right = 1.7, rx = -0.7, re = 0.8, lean = -0.4, drop = 0.4 },
	{ at = 0.4, left = 2.7, right = 2.4, re = 1.6, lean = -0.35, drop = 0.4 },
	{ at = 0.5, left = 2.8, right = 1.7, rx = -0.7, re = 0.8, lean = -0.4, drop = 0.4 },
	{ at = 0.8 },
}
-- The Tank: the shield does the talking.
MOVES.ShieldBash = {
	{ at = 0 },
	{
		at = 0.12,
		left = 0.4,
		le = 1.6,
		right = -0.5,
		twist = 0.6,
		lean = 0.3,
		drop = 0.8,
		guard = 1,
	},
	{
		at = 0.22,
		left = 1.5,
		lx = -0.4,
		right = -0.8,
		twist = -0.7,
		lean = 0.6,
		drop = 0.6,
		guard = 1,
	},
	{
		at = 0.42,
		left = 1.5,
		lx = -0.4,
		right = -0.8,
		twist = -0.75,
		lean = 0.55,
		drop = 0.6,
		guard = 1,
	},
	{ at = 0.72 },
}
MOVES.IronWall = { -- the shield up, then planted in the ground, and he stands behind it
	{ at = 0 },
	{ at = 0.25, left = 2.6, le = 0.3, right = 0.6, lean = -0.3, guard = 1 },
	{ at = 0.4, left = 0.9, le = 0.9, lx = -0.5, right = 0.4, lean = 0.5, drop = 1.2, guard = 1 },
	{ at = 0.9, left = 0.9, le = 0.9, lx = -0.5, right = 0.4, lean = 0.4, drop = 1.1, guard = 1 },
	{ at = 1.2 },
}

-- Finishing moves: a performance of the whole body. The hit is at 2.2 seconds (Powers.ultTime), the
-- pose after it is held, and the last moment goes back to standing.
MOVES.SkyCut =
	{ -- the sword waits at the left hip, lower and lower, then one cut from there to the sky
		{ at = 0 },
		{
			at = 0.45,
			right = 0.9,
			rx = 1.2,
			blade = -0.9,
			left = 0.5,
			le = 1.1,
			twist = 0.6,
			lean = 0.3,
			drop = 0.7,
		},
		{
			at = 1.95,
			right = 0.8,
			rx = 1.4,
			blade = -0.9,
			left = 0.5,
			le = 1.1,
			twist = 0.9,
			lean = 0.5,
			drop = 1.2,
		},
		{
			at = 2.06,
			right = 0.8,
			rx = 1.45,
			blade = -0.9,
			left = 0.4,
			le = 1,
			twist = 0.95,
			lean = 0.55,
			drop = 1.3,
		},
		{
			at = 2.2,
			right = 2.5,
			rx = -0.7,
			blade = 1.4,
			left = -0.7,
			twist = -0.8,
			lean = -0.15,
			drop = 0.3,
		},
		{
			at = 2.95,
			right = 2.6,
			rx = -0.8,
			blade = 1.4,
			left = -0.8,
			twist = -0.85,
			lean = -0.2,
			drop = 0.35,
		},
		{ at = 3.25 },
	}
MOVES.GiantYou =
	{ -- fists clenched low, a roar with the arms thrown wide, then he slams with his giant
		{ at = 0 },
		{ at = 0.35, right = 0.5, re = 1.6, left = 0.5, le = 1.6, lean = 0.5, drop = 1.1 },
		{ at = 0.75, right = 0.6, rx = -1.2, left = 0.6, lx = 1.2, lean = -0.35, drop = 0.1 },
		{ at = 1.35, right = 0.7, rx = -1.3, left = 0.7, lx = 1.3, lean = -0.4, drop = 0.1 },
		{ at = 2, right = 2.8, left = 2.8, lean = -0.4, drop = 0 },
		{ at = 2.2, right = 0.8, left = 0.8, lean = 0.95, drop = 1.3 },
		{ at = 2.95, right = 0.7, left = 0.7, lean = 0.9, drop = 1.3 },
		{ at = 3.25 },
	}
MOVES.GiantBody = { -- the giant itself: a tucked jump, then both feet and both fists
	{ at = 0 },
	{ at = 0.9, right = 0.6, rx = -1.1, left = 0.6, lx = 1.1, lean = -0.3 },
	{ at = 1.3, right = -0.4, left = -0.4, lean = 0.5, drop = 1 },
	{ at = 1.75, right = 2.8, left = 2.8, lean = -0.35, drop = 0.9 },
	{ at = 2.05, right = 2.9, left = 2.9, lean = -0.3, drop = 0.2 },
	{ at = 2.22, right = 0.8, left = 0.8, lean = 0.9, drop = 1 },
	{ at = 3.6, right = 0.7, left = 0.7, lean = 0.85, drop = 1 },
}
MOVES.ArrowStorm = { -- kneels, draws longer than anyone can, and shoots it all into the sky
	{ at = 0 },
	{ at = 0.4, left = 0.6, right = 0.4, re = 1, lean = 0.6, drop = 1.4 },
	{ at = 0.9, left = 2.2, right = 2, re = 1.2, lean = -0.1, drop = 1.1 },
	{ at = 1.3, left = 2.7, right = 2.1, rx = -0.3, re = 2.1, twist = -0.3, lean = -0.4, drop = 1 },
	{ at = 1.42, left = 2.8, right = 1.4, rx = -1.4, re = 0.3, lean = -0.5, drop = 0.6 },
	{ at = 2.05, left = 2.7, right = 1.2, rx = -1.4, lean = -0.45, drop = 0.4 },
	{ at = 2.2, left = 0.5, right = 0.9, rx = -1.2, twist = -0.3, lean = 0.4, drop = 0.6 },
	{ at = 2.95, left = 0.5, right = 0.9, rx = -1.2, twist = -0.3, lean = 0.35, drop = 0.6 },
	{ at = 3.25 },
}
MOVES.ShieldFall = { -- beats his shield twice, calls it down with both arms, and braces
	{ at = 0 },
	{ at = 0.35, left = 1.3, le = 1.3, right = 0.2, re = 1.2, lean = 0.2, drop = 0.6, guard = 1 },
	{
		at = 0.5,
		left = 1.3,
		le = 1.3,
		right = 1.3,
		rx = 0.8,
		re = 0.8,
		lean = 0.3,
		drop = 0.7,
		guard = 1,
	},
	{ at = 0.75, left = 1.3, le = 1.3, right = 0.2, re = 1.2, lean = 0.2, drop = 0.6, guard = 1 },
	{
		at = 0.9,
		left = 1.3,
		le = 1.3,
		right = 1.3,
		rx = 0.8,
		re = 0.8,
		lean = 0.3,
		drop = 0.7,
		guard = 1,
	},
	{ at = 1.35, left = 2.8, lx = 0.4, right = 2.8, rx = -0.4, lean = -0.45 },
	{ at = 2, left = 2.9, lx = 0.4, right = 2.9, rx = -0.4, lean = -0.5 },
	{ at = 2.2, left = 1.2, le = 0.8, right = 0.4, lean = 0.8, drop = 1.4, guard = 1 },
	{ at = 2.95, left = 1.2, le = 0.8, right = 0.4, lean = 0.75, drop = 1.4, guard = 1 },
	{ at = 3.25 },
}
MOVES.StarFall = { -- draws a slow circle at the sky with the staff, then pulls the stars down
	{ at = 0 },
	{ at = 0.5, right = 1.2, rx = 0.8, left = 0.3, twist = 0.4, drop = 0.5 },
	{ at = 1.1, right = 2.9, rx = -0.2, left = 1, lx = 0.6, lean = -0.35 },
	{ at = 1.95, right = 3, rx = 0.1, left = 1.4, lx = 0.8, lean = -0.45 },
	{ at = 2.2, right = 0.9, left = -0.6, twist = 0.4, lean = 0.65, drop = 0.9 },
	{ at = 2.95, right = 0.8, left = -0.6, twist = 0.4, lean = 0.6, drop = 0.9 },
	{ at = 3.25 },
}
MOVES.BlackSun = { -- kneels in the dark, raises it with one hand, and crushes it in his fist
	{ at = 0 },
	{ at = 0.6, right = 0.4, left = 0.8, le = 1.2, lean = 0.6, drop = 1.5 },
	{ at = 1.1, right = 1, left = 0.6, le = 1, lean = 0.4, drop = 1.3 },
	{ at = 3.2, right = 2.7, rx = 0.1, left = -0.5, lean = -0.35, drop = 0.2 },
	{ at = 4.5, right = 2.95, rx = 0.1, left = -0.8, twist = -0.3, lean = -0.5, drop = 0.4 },
	{ at = 4.8, right = 0.9, rx = 0.2, re = 0.9, left = -0.7, twist = 0.5, lean = 0.7, drop = 1.2 },
	{ at = 6, right = 0.8, rx = 0.2, re = 0.9, left = -0.6, twist = 0.5, lean = 0.6, drop = 1.2 },
	{ at = 6.35 },
}

local FIELDS = {
	"right",
	"left",
	"lean",
	"drop",
	"turn",
	"out",
	"rx",
	"lx",
	"re",
	"le",
	"twist",
	"blade",
	"guard",
}

local function poseAt(poses: { Pose }, now: number): { [string]: number }
	local from, to = poses[1], poses[#poses]
	for index = 2, #poses do
		if now < poses[index].at then
			from, to = poses[index - 1], poses[index]
			break
		end
	end
	local share = math.clamp((now - from.at) / math.max(to.at - from.at, 0.01), 0, 1)
	share = share * share * (3 - 2 * share)
	local pose = {}
	for _, field in FIELDS do
		local a, b = (from :: any)[field] or 0, (to :: any)[field] or 0
		pose[field] = a + (b - a) * share
	end
	return pose
end

-- How far a body holds its shield before it: 1 in a block. It sinks again when nothing holds it up.
local guards: { [Model]: { up: number, at: number } } = setmetatable({}, { __mode = "k" }) :: any
local function shield(character: Model, up: number)
	guards[character] = { up = up, at = os.clock() }
end
function Body.guard(character: Model): number
	local now = guards[character]
	return if now then now.up * math.clamp(1.4 - (os.clock() - now.at) / 0.12, 0, 1) else 0
end

-- A body's own clock: it stands still for a blink when a blow lands, so the hit is felt in the arms.
type Stop = { total: number, from: number, till: number }
local stops: { [Model]: Stop } = setmetatable({}, { __mode = "k" }) :: any
function Body.stop(character: Model, seconds: number)
	local now, old = os.clock(), stops[character]
	if not old or now > old.till then
		stops[character] =
			{ total = (if old then old.total else 0) + seconds, from = now, till = now + seconds }
	end
end

local function clock(character: Model): number
	local now, stop = os.clock(), stops[character]
	if not stop then
		return now
	elseif now < stop.till then
		return stop.from - stop.total + (stop.till - stop.from)
	end
	return now - stop.total
end

local running: { [Model]: RBXScriptConnection } = {}

local swinging: { [Model]: RBXScriptConnection } = {}

local function jointsOf(character: Model): { [string]: any }
	local joints: { [string]: any } = {}
	for _, each in character:GetDescendants() do
		if each:IsA("Motor6D") or each:IsA("AnimationConstraint") then
			joints[each.Name] = each
		end
	end
	return joints
end

-- The four linked sword cuts. `roll` tilts the arc (more than zero: the right end is up), `back` cuts
-- from left to right, `low` is how deep the lunge goes, `spin` turns the whole body once round on the
-- way. The blade crosses the arc between `wind` and `wind + sweep`. Each starts where the last ended.
export type Cut = {
	roll: number,
	back: boolean,
	low: number,
	wind: number,
	sweep: number,
	hold: number,
	spin: boolean?,
}
Body.Cuts = {
	{ roll = 0.25, back = false, low = 0.7, wind = 0.06, sweep = 0.12, hold = 0.12 },
	{ roll = 0.4, back = true, low = 0.6, wind = 0.06, sweep = 0.12, hold = 0.12 },
	{ roll = 1.1, back = false, low = 1, wind = 0.08, sweep = 0.11, hold = 0.12 },
	{ roll = 0, back = true, low = 1, wind = 0.12, sweep = 0.22, hold = 0.2, spin = true },
} :: { Cut }
Body.Reach = 2.7 -- how far round the arm goes, in radians
local SETTLE = 0.16

function Body.swing(character: Model, step: number)
	if running[character] then -- a bigger move has the body
		return
	end
	if swinging[character] then
		swinging[character]:Disconnect()
	end
	local cut = Body.Cuts[step] or Body.Cuts[1]
	local joints = jointsOf(character)
	local human = character:FindFirstChildOfClass("Humanoid")
	local begun, dir = clock(character), if cut.back then -1 else 1
	-- the leg on the side the cut ends steps forward
	local front, rear = if cut.back then "Right" else "Left", if cut.back then "Left" else "Right"
	local from: { [string]: CFrame }, last: { [string]: CFrame } = {}, {}
	for name, joint in joints do
		from[name] = joint.Transform -- a second cut starts where the first one ended
	end
	local link: RBXScriptConnection
	link = RunService.PreSimulation:Connect(function()
		local now = clock(character) - begun
		local out = math.clamp((now - cut.wind - cut.sweep - cut.hold) / SETTLE, 0, 1)
		if out >= 1 or not character.Parent or running[character] then
			link:Disconnect()
			if swinging[character] == link then
				swinging[character] = nil
			end
			return
		end
		local share = math.clamp((now - cut.wind) / cut.sweep, 0, 1)
		local round = (share - 0.5) * Body.Reach * dir
		-- `part`: how much of it shows over the walk
		local function set(name: string, to: CFrame, part: number?)
			local joint = joints[name]
			if not joint then
				return
			end
			local rest = if joint.Transform == last[name] then CFrame.identity else joint.Transform
			if part then
				to = rest:Lerp(to, part)
			end
			if now < cut.wind then
				to = from[name]:Lerp(to, now / cut.wind)
			elseif out > 0 then -- back to the walk, or to rest for a joint that no walk moves
				to = to:Lerp(rest, out)
			end
			joint.Transform = to
			last[name] = joint.Transform
		end
		if not joints.Waist then -- a blocky arm has no wrist, so it hangs lower and the blade cuts flat
			local turned = CFrame.Angles(0, math.pi / 2, 0)
			local arm = CFrame.Angles(0, 0, cut.roll)
				* CFrame.Angles(0, round, 0)
				* CFrame.Angles(0.45, 0, 0)
			set("Right Shoulder", turned:Inverse() * arm * turned)
			return
		end
		local hips, twist = round * 0.22, round * 0.35 -- hips first, then the chest
		local turn = if cut.spin then dir * share * SPIN else 0
		-- someone who runs keeps running with the legs; who stands steps into it
		local step_ = if human and human.MoveDirection.Magnitude > 0.1 then 0.25 else 1
		local lunge = cut.low * (0.4 + 0.6 * share)
		local size = character:GetScale()
		set(
			"Root",
			CFrame.new(0, -0.5 * lunge * step_ * size, 0) * CFrame.Angles(0, hips + turn, 0)
		)
		set("Waist", CFrame.Angles(-0.12 - 0.2 * cut.low * share, twist, 0))
		set("Neck", CFrame.Angles(0.08 + 0.12 * cut.low * share, -(twist + hips) * 0.8, 0))
		set(
			"RightShoulder",
			CFrame.Angles(0, -twist - hips, 0)
				* CFrame.Angles(0, 0, cut.roll)
				* CFrame.Angles(0, round, 0)
				* CFrame.Angles(math.pi / 2, 0, 0)
		)
		set("RightElbow", CFrame.Angles(0.08, 0, 0))
		set("RightWrist", CFrame.Angles(-1.4, 0, 0)) -- the blade goes on from the arm
		set("LeftShoulder", CFrame.Angles(-0.7, 0, -0.45))
		set("LeftElbow", CFrame.Angles(0.8, 0, 0))
		set(front .. "Hip", CFrame.Angles(lunge, 0, 0), step_)
		set(front .. "Knee", CFrame.Angles(-lunge, 0, 0), step_)
		set(front .. "Ankle", CFrame.identity, step_)
		set(rear .. "Hip", CFrame.Angles(-0.7 * lunge, 0, 0), step_)
		set(rear .. "Knee", CFrame.Angles(-0.12, 0, 0), step_)
		set(rear .. "Ankle", CFrame.Angles(0.6 * lunge, 0, 0), step_)
	end)
	swinging[character] = link
end

-- A dash. On the ground one long stride, leaning into it with the arms behind; in the air the body lies down
-- into the way it goes and glides.
function Body.dash(character: Model, way: Vector3, air: boolean?)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or running[character] then
		return
	end
	if swinging[character] then
		swinging[character]:Disconnect()
	end
	local long, up = if air then 0.52 else 0.36, if air then 0.36 else 0.22 -- when it is over, when it starts to rise
	local joints = jointsOf(character)
	local begun = clock(character)
	local link: RBXScriptConnection
	link = RunService.PreSimulation:Connect(function()
		local now = clock(character) - begun
		if now >= long or not character.Parent or running[character] then
			link:Disconnect()
			if swinging[character] == link then
				swinging[character] = nil
			end
			return
		end
		-- down at once, up again slowly
		local part = math.min(1, now / 0.06) * (1 - math.clamp((now - up) / (long - up), 0, 1))
		local own = root.CFrame:VectorToObjectSpace(way)
		local axis = Vector3.new(own.Z, 0, -own.X) -- across the way, so the head goes first
		local function set(name: string, to: CFrame)
			local joint = joints[name]
			if joint then
				joint.Transform = joint.Transform:Lerp(to, part)
			end
		end
		if not joints.Waist then
			set("Right Shoulder", CFrame.Angles(0, 0, -0.9))
			set("Left Shoulder", CFrame.Angles(0, 0, 0.9))
			return
		end
		-- all the way, not blended: a joint that no walk moves would keep what it was given
		joints.Root.Transform = CFrame.new(
			0,
			-(if air then 0.5 else 0.75) * part * character:GetScale(),
			0
		) * CFrame.fromAxisAngle(axis, (if air then 0.95 else 0.42) * part)
		set("Waist", CFrame.Angles(-0.15, 0, 0))
		set("Neck", CFrame.Angles(0.6, 0, 0))
		set("RightShoulder", CFrame.Angles(-1.1, 0, 0.35))
		set("LeftShoulder", CFrame.Angles(-1.1, 0, -0.35))
		if not air then -- the front knee high, the other leg stretched out behind
			set("RightHip", CFrame.Angles(1.5, 0, 0))
			set("RightKnee", CFrame.Angles(-1.1, 0, 0))
			set("LeftHip", CFrame.Angles(-0.75, 0, 0))
			set("LeftKnee", CFrame.Angles(-0.3, 0, 0))
			set("LeftAnkle", CFrame.Angles(-0.5, 0, 0))
			return
		end
		set("RightHip", CFrame.Angles(0.5, 0, 0))
		set("RightKnee", CFrame.Angles(-1.2, 0, 0))
		set("LeftHip", CFrame.Angles(-0.35, 0, 0))
		set("LeftKnee", CFrame.Angles(-0.25, 0, 0))
	end)
	swinging[character] = link
end

-- Acrobatics and special hits --------------------------------------------------------------------
-- Each gives the turns of the joints for how far along it is (0 to 1). They lie over the walk by
-- `part`; `Root` moves the whole body. `axis` lies across the way it goes, so more than zero is
-- always head first. A held one stays until Body.release.
type Turns = { [string]: CFrame }
type Act = {
	seconds: number,
	held: boolean?,
	ease: number?, -- the share of it that goes in, and out again
	pose: (share: number, axis: Vector3) -> Turns,
}

local A = CFrame.Angles
local function bell(share: number): number
	return math.sin(math.clamp(share, 0, 1) * math.pi)
end
local function ease(share: number): number
	share = math.clamp(share, 0, 1)
	return share * share * (3 - 2 * share)
end
local function legs(drop: number): Turns -- knees bent, feet down
	local bend = math.acos(math.clamp(1 - drop / 2.2, 0, 1))
	return {
		RightHip = A(bend, 0, 0),
		LeftHip = A(bend, 0, 0),
		RightKnee = A(-bend * 2, 0, 0),
		LeftKnee = A(-bend * 2, 0, 0),
		RightAnkle = A(bend, 0, 0),
		LeftAnkle = A(bend, 0, 0),
	}
end
local function with(base: Turns, more: Turns): Turns
	for name, turn in more do
		base[name] = turn
	end
	return base
end
local function tuck(part: number): Turns
	return {
		RightHip = A(1.9 * part, 0, 0),
		LeftHip = A(1.7 * part, 0, 0),
		RightKnee = A(-2.1 * part, 0, 0),
		LeftKnee = A(-1.9 * part, 0, 0),
		RightShoulder = A(1 * part, 0, 0.1),
		LeftShoulder = A(1 * part, 0, -0.1),
		RightElbow = A(1 * part, 0, 0),
		LeftElbow = A(1 * part, 0, 0),
		Waist = A(-0.5 * part, 0, 0),
	}
end

local ACTS: { [string]: Act } = {
	Flip = { -- the second jump
		seconds = 0.5,
		ease = 0.1,
		pose = function(share, axis)
			return with(
				tuck(bell(share)),
				{ Root = CFrame.fromAxisAngle(axis, ease(share) * SPIN) }
			)
		end,
	},
	Kick = { -- off a wall: a backflip with a half twist
		seconds = 0.55,
		ease = 0.1,
		pose = function(share, axis)
			return with(tuck(bell(share) * 0.7), {
				Root = CFrame.fromAxisAngle(axis, ease(share) * SPIN) * A(0, bell(share) * 1.2, 0),
			})
		end,
	},
	Roll = { -- out of a long fall
		seconds = 0.5,
		ease = 0.1,
		pose = function(share, axis)
			return with(tuck(math.min(1, bell(share) * 1.6)), {
				Root = CFrame.new(0, -1.5 * math.min(1, bell(share) * 1.5), 0)
					* CFrame.fromAxisAngle(axis, ease(share) * SPIN),
			})
		end,
	},
	Land = {
		seconds = 0.3,
		ease = 0.25,
		pose = function(share)
			local drop = 1.1 * bell(0.25 + share * 0.75)
			return with(legs(drop), {
				Root = CFrame.new(0, -drop, 0),
				Waist = A(-0.35, 0, 0),
				RightShoulder = A(-0.4, 0, 0.6),
				LeftShoulder = A(-0.4, 0, -0.6),
			})
		end,
	},
	Skid = { -- a sharp stop: leans back on the heels
		seconds = 0.28,
		ease = 0.3,
		pose = function(_, axis)
			return with(legs(0.4), {
				Root = CFrame.new(0, -0.35, 0) * CFrame.fromAxisAngle(axis, -0.4),
				LeftHip = A(0.8, 0, 0),
				LeftKnee = A(-0.2, 0, 0),
				LeftShoulder = A(0.7, 0, -0.5),
				RightShoulder = A(-0.6, 0, 0.5),
			})
		end,
	},
	Slide = { -- feet first, under every blade
		seconds = 0.45,
		ease = 0.18,
		pose = function(_, axis)
			return {
				Root = CFrame.new(0, -1.9, 0) * CFrame.fromAxisAngle(axis, -1.05),
				Waist = A(-0.5, 0, 0),
				Neck = A(-0.3, 0, 0),
				RightHip = A(0.35, 0, 0),
				RightKnee = A(-0.1, 0, 0),
				LeftHip = A(1.2, 0, 0),
				LeftKnee = A(-1.7, 0, 0),
				LeftShoulder = A(-1.2, 0, -0.5),
				RightShoulder = A(0.4, 0, 0.7),
			}
		end,
	},
	Up = { -- from low at the hip to straight up, and the whole body with it
		seconds = 0.52,
		ease = 0.14,
		pose = function(share)
			local cut = ease((share - 0.16) / 0.22)
			local low = 1 - cut
			return with(legs(1.1 * low), {
				Root = CFrame.new(0, -1.1 * low + 0.35 * cut, 0) * A(0, 0.7 * low - 0.5 * cut, 0),
				Waist = A(-0.5 * low + 0.35 * cut, 0.3 * low, 0),
				RightShoulder = A(-0.6 + 3.7 * cut, 0, 0.1),
				RightElbow = A(0.1, 0, 0),
				RightWrist = A(-1.3, 0, 0),
				LeftShoulder = A(0.5 - 1.3 * cut, 0, -0.4),
			})
		end,
	},
	Stab = {
		seconds = 0.5,
		ease = 0.14,
		pose = function(share)
			local cut = ease((share - 0.18) / 0.14)
			return with(legs(0.5 + 0.4 * cut), {
				Root = CFrame.new(0, -0.5 - 0.35 * cut, 0) * A(0, -0.9 + 1.4 * cut, 0),
				Waist = A(-0.15 - 0.35 * cut, 0, 0),
				Neck = A(0.2, 0.6 - 0.9 * cut, 0),
				RightShoulder = A(0.6 + 1 * cut, 0, 0.1),
				RightElbow = A(1.7 * (1 - cut), 0, 0),
				RightWrist = A(-1.5, 0, 0),
				LeftShoulder = A(1.2 - 2 * cut, 0, -0.3),
				RightHip = A(-0.7 * cut, 0, 0),
				RightKnee = A(-0.15, 0, 0),
			})
		end,
	},
	Gather = { -- the button is held: the blade goes back, the knees bend
		seconds = 0.4,
		held = true,
		pose = function(share)
			local part = ease(share)
			return with(legs(0.8 * part), {
				Root = CFrame.new(0, -0.8 * part, 0) * A(0, -0.75 * part, 0),
				Waist = A(-0.35 * part, -0.35 * part, 0),
				Neck = A(0.2 * part, 0.95 * part, 0),
				RightShoulder = A(-0.9 * part, 0, 0.35),
				RightElbow = A(0.4, 0, 0),
				LeftShoulder = A(1.1 * part, 0.4, 0),
				LeftElbow = A(0.9 * part, 0, 0),
			})
		end,
	},
	Block = {
		seconds = 0.09,
		held = true,
		pose = function()
			return with(legs(0.55), {
				Root = CFrame.new(0, -0.55, 0) * A(0, 0.35, 0),
				Waist = A(-0.2, 0.2, 0),
				Neck = A(0.1, -0.5, 0),
				RightShoulder = A(0, 0.75, 0) * A(1.35, 0, 0),
				RightElbow = A(0.9, 0, 0),
				RightWrist = A(0, 0.9, 0),
				LeftShoulder = A(0, -0.5, 0) * A(1.4, 0, 0),
				LeftElbow = A(1.3, 0, 0),
			})
		end,
	},
	ShieldBlock = { -- the left side first, the forearm across the chest, the blade waits behind
		seconds = 0.09,
		held = true,
		pose = function()
			return with(legs(0.5), {
				Root = CFrame.new(0, -0.5, 0) * A(0, -0.35, 0),
				Waist = A(-0.2, -0.15, 0),
				Neck = A(0.1, 0.45, 0),
				LeftShoulder = A(0.75, 0, 0) * A(0, -1.1, 0),
				LeftElbow = A(1.45, 0, 0),
				RightShoulder = A(-0.55, 0, 0.4),
				RightElbow = A(1.1, 0, 0),
			})
		end,
	},
	Fall = { -- down with the blade first
		seconds = 0.12,
		held = true,
		pose = function()
			return {
				Root = A(-0.35, 0, 0),
				Waist = A(-0.35, 0, 0),
				Neck = A(0.5, 0, 0),
				RightShoulder = A(2.6, 0, 0.1),
				LeftShoulder = A(2.5, 0, -0.1),
				RightHip = A(1.2, 0, 0),
				RightKnee = A(-1.9, 0, 0),
				LeftHip = A(-0.4, 0, 0),
				LeftKnee = A(-0.9, 0, 0),
			}
		end,
	},
	Dive = { -- the same from high up, turning all the way
		seconds = 0.34,
		held = true,
		pose = function(share, axis)
			return with(tuck(0.8), {
				Root = CFrame.fromAxisAngle(axis, share * SPIN),
				RightShoulder = A(2.2, 0, 0.1),
				RightWrist = A(-1.3, 0, 0),
			})
		end,
	},
	Slam = {
		seconds = 0.6,
		ease = 0.2,
		pose = function(share)
			local drop = 1.5 * (1 - ease((share - 0.45) / 0.55))
			return with(legs(drop), {
				Root = CFrame.new(0, -drop, 0),
				Waist = A(-0.95, 0, 0),
				Neck = A(0.5, 0, 0),
				RightShoulder = A(1.1, 0, 0.1),
				LeftShoulder = A(-0.8, 0, -0.7),
				RightWrist = A(-0.6, 0, 0),
			})
		end,
	},
	Spike = { -- in the air: from over the head straight down
		seconds = 0.5,
		ease = 0.12,
		pose = function(share)
			local cut = ease((share - 0.2) / 0.16)
			return {
				Root = A(0.4 - 1.1 * cut, 0, 0),
				Waist = A(0.4 - 1.1 * cut, 0, 0),
				RightShoulder = A(3 - 2.3 * cut, 0, 0.1),
				LeftShoulder = A(3 - 2.3 * cut, 0, -0.1),
				RightWrist = A(-1.2, 0, 0),
				RightHip = A(-0.6 + 1.7 * cut, 0, 0),
				RightKnee = A(-1.4 + 0.6 * cut, 0, 0),
				LeftHip = A(-0.5 + 1.2 * cut, 0, 0),
				LeftKnee = A(-1.5 + 0.7 * cut, 0, 0),
			}
		end,
	},
	Leap = { -- out of a run: up on one leg, the blade comes over the shoulder
		seconds = 0.55,
		ease = 0.12,
		pose = function(share)
			local cut = ease((share - 0.38) / 0.2)
			local high = bell(share / 0.75)
			return {
				Root = CFrame.new(0, 1.4 * high, 0) * A(0.25 - 0.75 * cut, 0, 0),
				Waist = A(0.3 - 0.8 * cut, 0.4 - 0.7 * cut, 0),
				RightShoulder = A(2.9 - 2 * cut, 0, 0.1),
				RightWrist = A(-1.2, 0, 0),
				LeftShoulder = A(1.4 - 2 * cut, 0, -0.4),
				RightHip = A(-0.7 + 0.5 * cut, 0, 0),
				RightKnee = A(-1.3 + 0.9 * cut, 0, 0),
				LeftHip = A(1.3 - 0.5 * cut, 0, 0),
				LeftKnee = A(-1.4 + 0.7 * cut, 0, 0),
			}
		end,
	},
	Flinch = {
		seconds = 0.22,
		ease = 0.3,
		pose = function(_, axis)
			return {
				Waist = CFrame.fromAxisAngle(axis, 0.45),
				Neck = CFrame.fromAxisAngle(axis, -0.4),
				RightShoulder = A(0.4, 0, 0.5),
				LeftShoulder = A(0.4, 0, -0.5),
			}
		end,
	},
	Reel = { -- the guard is broken, or a blow was turned away
		seconds = 1.2,
		ease = 0.12,
		pose = function(share)
			local sway = math.sin(share * 16) * 0.18 * (1 - share)
			return with(legs(0.5), {
				Root = CFrame.new(0, -0.5, 0) * A(0.25, 0, sway),
				Waist = A(0.3 - 0.5 * share, 0, sway),
				Neck = A(0.4 - 0.9 * share, 0, -sway),
				RightShoulder = A(0.2, 0, 1.1 * (1 - share)),
				LeftShoulder = A(0.2, 0, -1.1 * (1 - share)),
			})
		end,
	},
}
Body.Acts = ACTS

local acting: { [Model]: string } = setmetatable({}, { __mode = "k" }) :: any
-- `way`: where it goes, in the world. One body does one thing: a swing or a dash ends it.
function Body.act(character: Model, name: string, way: Vector3?)
	local shielded = name == "Block" and Gear.shield(character) ~= nil
	local act = if shielded then ACTS.ShieldBlock else ACTS[name]
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not act or not root or (running[character] and running[character].Connected) then
		return
	end
	if swinging[character] then
		swinging[character]:Disconnect()
	end
	local joints = jointsOf(character)
	local begun = clock(character)
	local own = root.CFrame:VectorToObjectSpace(way or root.CFrame.LookVector)
	local axis = Vector3.new(own.Z, 0, -own.X)
	axis = if axis.Magnitude > 0.1 then axis.Unit else -Vector3.xAxis
	acting[character] = name
	local last: { [string]: CFrame } = {}
	local link: RBXScriptConnection
	link = RunService.PreSimulation:Connect(function()
		local now = clock(character) - begun
		local gone = not character.Parent or running[character] ~= nil
		if gone or (not act.held and now >= act.seconds) then
			link:Disconnect()
			if swinging[character] == link then
				swinging[character] = nil
				acting[character] = nil
			end
			for joint, to in last do -- a joint that no walk moves would keep what it was given
				if not gone and joints[joint].Transform == to then
					joints[joint].Transform = CFrame.identity
				end
			end
			return
		end
		local share = if act.held and name ~= "Dive"
			then math.min(1, now / act.seconds)
			else now / act.seconds
		local slope = act.ease or 0.2
		local part = if act.held
			then math.min(1, now / 0.08)
			else math.clamp(math.min(share / slope, (1 - share) / slope), 0, 1)
		local size = character:GetScale()
		if shielded then
			shield(character, part)
		end
		for joint, to in act.pose(share, axis) do
			if joint == "Root" and not joints.Root then
				-- the blocky body: its root joint is turned, so the turn is brought into its frame
				local frame = A(-math.pi / 2, 0, math.pi)
				local old = joints.RootJoint
				if old then
					last.RootJoint = frame:Inverse() * CFrame.new():Lerp(to, part) * frame
					old.Transform = last.RootJoint
				end
				continue
			elseif joint == "RightShoulder" and joints["Right Shoulder"] then
				joints["Right Shoulder"].Transform = A(0, 0, (to:ToEulerAnglesXYZ()))
				continue
			end
			local on = joints[joint]
			if not on then
				continue
			end
			local rest = if on.Transform == last[joint] then CFrame.identity else on.Transform
			if joint == "Root" then
				to = CFrame.new(to.Position * size) * to.Rotation
				-- turning round and round must not be blended the short way
				on.Transform = if act.held or part >= 1
					then to
					else CFrame.new(to.Position * part) * to.Rotation
			else
				on.Transform = rest:Lerp(to, part)
			end
			last[joint] = on.Transform
		end
	end)
	swinging[character] = link
end

-- Ends a held one.
function Body.release(character: Model, name: string)
	if acting[character] == name and swinging[character] then
		swinging[character]:Disconnect()
		swinging[character] = nil
		acting[character] = nil
		for _, joint in jointsOf(character) do
			joint.Transform = CFrame.identity
		end
	end
end

function Body.doing(character: Model): string?
	return if swinging[character] and swinging[character].Connected then acting[character] else nil
end

-- How a body runs: it leans into turns and into its speed, and a fast one trails its arms. Every
-- frame, over the walk, for the players near the camera.
type Flow = {
	lean: number,
	side: number,
	fists: number, -- how far the guard is up, 0 to 1
	look: Vector3,
	last: { [string]: CFrame },
	joints: any,
	rig: any,
}
local GUARD = { -- both fists up, the left one ahead
	LeftShoulder = A(1.05, 0, 0) * A(0, -0.35, 0),
	LeftElbow = A(1.5, 0, 0),
	RightShoulder = A(0.75, 0, 0) * A(0, 0.4, 0),
	RightElbow = A(1.9, 0, 0),
}
local flows: { [Model]: Flow } = setmetatable({}, { __mode = "k" }) :: any
-- fists: bare hands, which are held up before the chin; the walk still shows in them a little.
function Body.flow(character: Model, root: BasePart, dt: number, fists: boolean)
	local flow = flows[character]
	local rig = character:FindFirstChild("UpperTorso")
	if not flow or flow.rig ~= rig then
		flow = {
			lean = 0,
			side = 0,
			fists = 0,
			look = root.CFrame.LookVector,
			last = {},
			joints = jointsOf(character),
			rig = rig,
		}
		flows[character] = flow
	end
	local pull = math.min(1, dt * 8)
	local own = root.CFrame:VectorToObjectSpace(root.AssemblyLinearVelocity)
	local turned = root.CFrame.LookVector:Cross(flow.look).Y / math.max(dt, 0.004)
	flow.look = root.CFrame.LookVector
	local speed = math.clamp(-own.Z / 34, 0, 1)
	flow.lean += (speed ^ 2 * 0.3 - flow.lean) * pull
	flow.side += (math.clamp(turned * 0.07, -0.35, 0.35) * speed - flow.side) * pull
	if swinging[character] or running[character] then
		flow.fists = 0 -- and up again afterwards
		return
	end
	flow.fists += ((if fists then 1 else 0) - flow.fists) * pull
	if flow.fists > 0.02 and flow.joints.Waist then
		local part = flow.fists * 0.85
		for name, to in GUARD do
			local joint = flow.joints[name]
			if joint then
				joint.Transform = joint.Transform:Lerp(to, part)
			end
		end
	end
	if flow.lean < 0.01 and math.abs(flow.side) < 0.01 then
		return
	end
	local function add(name: string, turn: CFrame)
		local joint = flow.joints[name]
		if joint and joint.Transform ~= flow.last[name] then -- else no walk moves it: leave it be
			joint.Transform *= turn
			flow.last[name] = joint.Transform
		end
	end
	add("Waist", A(-flow.lean, 0, -flow.side))
	add("Neck", A(flow.lean * 0.8, 0, flow.side * 0.6))
	local fast = math.clamp((speed - 0.75) * 4, 0, 1) -- the run on the open road
	if fast > 0 and not fists then
		add("RightShoulder", A(-0.7 * fast, 0, 0.35 * fast))
	end
end

local light: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
-- `plain`: a plain hit, which never breaks off a bigger move.
function Body.move(character: Model, name: string, plain: boolean?)
	local poses = MOVES[name]
	if not poses or (plain and running[character] and not light[character]) then
		return
	end
	light[character] = plain == true
	if running[character] then
		running[character]:Disconnect()
	end
	local joints = jointsOf(character)
	local function set(joint: string, to: CFrame)
		if joints[joint] then
			joints[joint].Transform = to
		end
	end
	local begun, length = clock(character), poses[#poses].at
	local link: RBXScriptConnection
	link = RunService.PreSimulation:Connect(function()
		local now = clock(character) - begun
		if now >= length or not character.Parent then
			link:Disconnect()
			if running[character] == link then
				running[character] = nil
			end
			return
		end
		local pose = poseAt(poses, now)
		if not joints.Waist then
			set("Right Shoulder", CFrame.Angles(0, 0, pose.right))
			set("Left Shoulder", CFrame.Angles(0, 0, -pose.left))
			return
		end
		local size = character:GetScale()
		if pose.guard > 0 then
			shield(character, pose.guard)
		end
		set("RightShoulder", CFrame.Angles(0, pose.rx, 0) * CFrame.Angles(pose.right, 0, 0.12))
		set("LeftShoulder", CFrame.Angles(0, pose.lx, 0) * CFrame.Angles(pose.left, 0, -0.12))
		set("RightElbow", CFrame.Angles(0.15 + pose.re, 0, 0))
		set("LeftElbow", CFrame.Angles(0.3 + pose.le, 0, 0))
		set("RightWrist", CFrame.Angles(-pose.blade, -pose.out, 0))
		set("Waist", CFrame.Angles(-pose.lean, pose.twist, 0))
		-- the eyes stay on the enemy
		set("Neck", CFrame.Angles(pose.lean * 0.6, -pose.twist * 0.8, 0))
		set("Root", CFrame.new(0, -pose.drop * size, 0) * CFrame.Angles(0, pose.turn, 0))
		if pose.drop > 0 then -- the knees bend, the feet stay down
			local bend = math.acos(math.clamp(1 - pose.drop / 2.2, 0, 1))
			for _, side in { "Right", "Left" } do
				set(side .. "Hip", CFrame.Angles(bend, 0, 0))
				set(side .. "Knee", CFrame.Angles(-bend * 2, 0, 0))
				set(side .. "Ankle", CFrame.Angles(bend, 0, 0))
			end
		end
	end)
	running[character] = link
end

return Body
