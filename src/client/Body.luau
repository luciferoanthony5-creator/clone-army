--!strict
-- How a body moves in an attack: poses by the second, set on the joints on top of the walking
-- animation. The player's own starts with the key press (init), everyone else's with the server's
-- message (Show). The blocky R6 body has fewer joints, so there only the arms move.
local RunService = game:GetService("RunService")

-- right, left: how far that arm is raised (0 hangs, 1.6 straight ahead, 3 straight up).
-- A sword points forward out of a hanging hand, so it stands straight up at 1.6.
-- lean: forward. drop: studs into the knees. turn: round, like a spinning top.
type Pose =
	{ at: number, right: number?, left: number?, lean: number?, drop: number?, turn: number? }

local Body = {}

local SPIN = math.pi * 2
local MOVES: { [string]: { Pose } } = {
	DashCut = { -- the sword is held high, then he is gone; he stands low until the cuts are done
		{ at = 0 },
		{ at = 0.12, right = 1.8, left = 1.9, lean = -0.15, drop = 0.3 },
		{ at = 0.34, right = 2, left = 2.1, lean = -0.25, drop = 0.5 },
		{ at = 0.42, right = 0.5, left = -0.7, lean = 0.7, drop = 0.7 },
		{ at = 1.05, right = 0.4, left = -0.6, lean = 0.5, drop = 0.8 },
		{ at = 1.3 },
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

local FIELDS = { "right", "left", "lean", "drop", "turn" }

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

function Body.move(character: Model, name: string)
	local poses = MOVES[name]
	if not poses then
		return
	end
	if running[character] then
		running[character]:Disconnect()
	end
	local joints: { [string]: any } = {}
	for _, each in character:GetDescendants() do
		if each:IsA("Motor6D") or each:IsA("AnimationConstraint") then
			joints[each.Name] = each
		end
	end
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
