--!strict
-- How a body moves in an attack: poses by the second, set on the joints on top of the walking
-- animation. The player's own starts with the key press (init), everyone else's with the server's
-- message (Show). The blocky R6 body has fewer joints, so there only the arms move.
local RunService = game:GetService("RunService")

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

local FIELDS =
	{ "right", "left", "lean", "drop", "turn", "out", "rx", "lx", "re", "le", "twist", "blade" }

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
	local begun, dir = os.clock(), if cut.back then -1 else 1
	-- the leg on the side the cut ends steps forward
	local front, rear = if cut.back then "Right" else "Left", if cut.back then "Left" else "Right"
	local from: { [string]: CFrame }, last: { [string]: CFrame } = {}, {}
	for name, joint in joints do
		from[name] = joint.Transform -- a second cut starts where the first one ended
	end
	local link: RBXScriptConnection
	link = RunService.PreSimulation:Connect(function()
		local now = os.clock() - begun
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

-- A dash: the body lies down into the way it goes, arms and legs trail behind.
local DASH = 0.36
function Body.dash(character: Model, way: Vector3)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or running[character] then
		return
	end
	if swinging[character] then
		swinging[character]:Disconnect()
	end
	local joints = jointsOf(character)
	local begun = os.clock()
	local link: RBXScriptConnection
	link = RunService.PreSimulation:Connect(function()
		local now = os.clock() - begun
		if now >= DASH or not character.Parent or running[character] then
			link:Disconnect()
			if swinging[character] == link then
				swinging[character] = nil
			end
			return
		end
		-- down at once, up again slowly
		local part = math.min(1, now / 0.06) * (1 - math.clamp((now - 0.2) / (DASH - 0.2), 0, 1))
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
		joints.Root.Transform = CFrame.new(0, -0.5 * part * character:GetScale(), 0)
			* CFrame.fromAxisAngle(axis, 0.95 * part)
		set("Waist", CFrame.Angles(-0.15, 0, 0))
		set("Neck", CFrame.Angles(0.6, 0, 0))
		set("RightShoulder", CFrame.Angles(-1.1, 0, 0.35))
		set("LeftShoulder", CFrame.Angles(-1.1, 0, -0.35))
		set("RightHip", CFrame.Angles(0.5, 0, 0))
		set("RightKnee", CFrame.Angles(-1.2, 0, 0))
		set("LeftHip", CFrame.Angles(-0.35, 0, 0))
		set("LeftKnee", CFrame.Angles(-0.25, 0, 0))
	end)
	swinging[character] = link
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
	local begun, length = os.clock(), poses[#poses].at
	local link: RBXScriptConnection
	link = RunService.PreSimulation:Connect(function()
		local now = os.clock() - begun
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
