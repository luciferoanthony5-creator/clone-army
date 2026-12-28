--!strict
-- How a body moves in an attack: poses by the second, set on the joints on top of the walking
-- animation. The player's own starts with the key press (init), everyone else's with the server's
-- message (Show). The blocky R6 body has fewer joints, so there only the arms move.
local RunService = game:GetService("RunService")

-- right, left: how far that arm is raised (0 hangs, 1.6 straight ahead, 3 straight up).
-- A sword points forward out of a hanging hand, so it stands straight up at 1.6.
-- out: the blade turned to the right, away from the body. lean: forward. drop: studs into the knees. turn: round, like a spinning top.
type Pose = {
	at: number,
	right: number?,
	left: number?,
	lean: number?,
	drop: number?,
	turn: number?,
	out: number?,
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

local FIELDS = { "right", "left", "lean", "drop", "turn", "out" }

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

-- A sword cut along the same arc as its slash of light: `roll` tilts the arc, `back` cuts from left
-- to right. The blade crosses the arc between Body.Wind and Body.Wind + Body.Sweep.
Body.Wind, Body.Sweep = 0.05, 0.13
local HOLD, SETTLE = 0.12, 0.16
local REACH = 2.7 -- how far round the arm goes, in radians
function Body.swing(character: Model, roll: number, back: boolean)
	if running[character] then -- a bigger move has the body
		return
	end
	if swinging[character] then
		swinging[character]:Disconnect()
	end
	local joints = jointsOf(character)
	local begun, dir = os.clock(), if back then -1 else 1
	local from: { [string]: CFrame }, last: { [string]: CFrame } = {}, {}
	for name, joint in joints do
		from[name] = joint.Transform -- a second cut starts where the first one ended
	end
	local link: RBXScriptConnection
	link = RunService.PreSimulation:Connect(function()
		local now = os.clock() - begun
		local out = math.clamp((now - Body.Wind - Body.Sweep - HOLD) / SETTLE, 0, 1)
		if out >= 1 or not character.Parent or running[character] then
			link:Disconnect()
			if swinging[character] == link then
				swinging[character] = nil
			end
			return
		end
		local share = math.clamp((now - Body.Wind) / Body.Sweep, 0, 1)
		local round = (share - 0.5) * REACH * dir
		local function set(name: string, to: CFrame)
			local joint = joints[name]
			if not joint then
				return
			end
			if now < Body.Wind then
				to = from[name]:Lerp(to, now / Body.Wind)
			elseif out > 0 then -- back to the walk, or to rest for a joint that no walk moves
				local rest = if joint.Transform == last[name]
					then CFrame.identity
					else joint.Transform
				to = to:Lerp(rest, out)
			end
			joint.Transform = to
			last[name] = joint.Transform
		end
		if not joints.Waist then -- a blocky arm has no wrist, so it hangs lower and the blade cuts flat
			local turned = CFrame.Angles(0, math.pi / 2, 0)
			local arm = CFrame.Angles(0, 0, roll)
				* CFrame.Angles(0, round, 0)
				* CFrame.Angles(0.45, 0, 0)
			set("Right Shoulder", turned:Inverse() * arm * turned)
			return
		end
		local twist = round * 0.35 -- the chest turns with the cut
		set("Waist", CFrame.Angles(-0.12, twist, 0))
		set("Neck", CFrame.Angles(0.08, -twist * 0.8, 0))
		set(
			"RightShoulder",
			CFrame.Angles(0, -twist, 0)
				* CFrame.Angles(0, 0, roll)
				* CFrame.Angles(0, round, 0)
				* CFrame.Angles(math.pi / 2, 0, 0)
		)
		set("RightElbow", CFrame.Angles(0.08, 0, 0))
		set("RightWrist", CFrame.Angles(-1.4, 0, 0)) -- the blade goes on from the arm
		set("LeftShoulder", CFrame.Angles(-0.5, 0, -0.35))
		set("LeftElbow", CFrame.Angles(0.7, 0, 0))
	end)
	swinging[character] = link
end

function Body.move(character: Model, name: string)
	local poses = MOVES[name]
	if not poses then
		return
	end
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
		set("RightShoulder", CFrame.Angles(pose.right, 0, 0.12))
		set("LeftShoulder", CFrame.Angles(pose.left, 0, -0.12))
		set("RightElbow", CFrame.Angles(0.15, 0, 0))
		set("LeftElbow", CFrame.Angles(0.3, 0, 0))
		set("RightWrist", CFrame.Angles(0, -pose.out, 0))
		set("Waist", CFrame.Angles(-pose.lean, 0, 0))
		set("Neck", CFrame.Angles(pose.lean * 0.6, 0, 0)) -- the eyes stay on the enemy
		set("Root", CFrame.new(0, -pose.drop, 0) * CFrame.Angles(0, pose.turn, 0))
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
