--!strict
-- Bends the class body that a player wears (server/Dress.luau) the way the unseen avatar under it moves, so
-- every walk, jump, seat, swing and film works for it too. Copies of a player in the films carry the same
-- tag and are moved as well.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Outfit = require(ReplicatedStorage.Shared.Outfit)
local Bodies = require(script.Parent.Bodies)

local Wear = {}

type Worn = {
	mesh: MeshPart,
	character: Model,
	joints: { [string]: Bodies.Joint },
	leg: number, -- its leg in studs at size 1
	due: number,
}
local worn: { [Instance]: Worn } = {}

-- What hangs on what, in the newer avatar and in the blocky one.
local LIMBS: { [string]: { string } } = {
	RightUpperArm = { "RightUpperArm", "UpperTorso", "Right Arm" },
	LeftUpperArm = { "LeftUpperArm", "UpperTorso", "Left Arm" },
	RightLowerArm = { "RightLowerArm", "RightUpperArm" },
	LeftLowerArm = { "LeftLowerArm", "LeftUpperArm" },
	RightHand = { "RightHand", "RightLowerArm" },
	LeftHand = { "LeftHand", "LeftLowerArm" },
	RightUpperLeg = { "RightUpperLeg", "LowerTorso", "Right Leg" },
	LeftUpperLeg = { "LeftUpperLeg", "LowerTorso", "Left Leg" },
	RightLowerLeg = { "RightLowerLeg", "RightUpperLeg" },
	LeftLowerLeg = { "LeftLowerLeg", "LeftUpperLeg" },
	RightFoot = { "RightFoot", "RightLowerLeg" },
	LeftFoot = { "LeftFoot", "LeftLowerLeg" },
	Head = { "Head", "UpperTorso", "Head" },
}

local function put(mesh: Instance)
	local character = mesh.Parent
	if not mesh:IsA("MeshPart") or not character or not character:IsA("Model") then
		return
	end
	local joints = Bodies.rig(mesh, mesh.CFrame)
	if not joints.LowerTorso or not joints.RightHand then -- the joints are still on their way
		task.delay(0.3, function()
			if mesh:IsDescendantOf(workspace) then
				put(mesh)
			end
		end)
		return
	end
	Bodies.fingers(joints, { R = true, L = character:FindFirstChild("Gear") == nil })
	worn[mesh] = {
		mesh = mesh,
		character = character,
		joints = joints,
		leg = Bodies.legOf(joints) / character:GetScale(),
		due = 0,
	}
end

local function bend(each: Worn)
	local character, joints = each.character, each.joints
	local hips = Outfit.hips(character)
	if not hips then
		return
	end
	local blocky = hips.Name == "Torso"
	local function turnOf(name: string): CFrame?
		local limb = LIMBS[name]
		local own = limb[if blocky then 3 else 1]
		local part = own and character:FindFirstChild(own) :: BasePart?
		local on = if blocky then hips else character:FindFirstChild(limb[2]) :: BasePart?
		return if part and on then on.CFrame.Rotation:Inverse() * part.CFrame.Rotation else nil
	end
	local chest = character:FindFirstChild("UpperTorso") :: BasePart?
	if chest then
		local waist = hips.CFrame.Rotation:Inverse() * chest.CFrame.Rotation
		for name, share in Bodies.Torso do
			Bodies.bend(joints, name, CFrame.new():Lerp(waist, share))
		end
	end
	for name in LIMBS do
		local turn = turnOf(name)
		if turn then
			local hang, back = Bodies.hang(name)
			-- the arms of the mesh rest a little out, so below the shoulder that is taken off first
			if string.find(name, "UpperArm") then
				turn = turn * hang
			elseif string.find(name, "Arm") or string.find(name, "Hand") then
				turn = back * turn * hang
			end
			Bodies.bend(joints, name, turn)
		end
	end
	-- its legs can be longer than those of the avatar: where the hips sink or rise, it does so in
	-- the same measure, and the soles stay on the ground
	local offset, root =
		Outfit.offset(character, each.mesh), character:FindFirstChild("HumanoidRootPart")
	local hang = each.mesh:FindFirstChild("Hang") :: Weld?
	if offset and hang and root and root:IsA("BasePart") then
		local rest = Outfit.stand(character) :: number
		local human = character:FindFirstChildOfClass("Humanoid") :: Humanoid
		local ground = if blocky then rest else human.HipHeight + root.Size.Y / 2
		local sunk = root.CFrame:PointToObjectSpace(hips.Position).Y + ground - rest
		local more = each.leg * character:GetScale() / math.max(rest * 0.8, 0.5) - 1
		local to = CFrame.new(0, math.clamp(sunk * more, -2, 2), 0) * offset
		if (to.Position - hang.C0.Position).Magnitude > 0.02 then
			hang.C0 = to
		end
	end
	local gear = character:FindFirstChild("Gear")
	local hand = (
		character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	) :: BasePart?
	if gear and hand then
		local joint = joints.RightHand
		local _, back = Bodies.hang("RightHand")
		local now = joint.bone.TransformedWorldCFrame
		local palm = CFrame.new(now.Position)
			* (each.mesh.CFrame * Outfit.Half:Inverse()).Rotation
			* Bodies.turnOf(each.mesh, joint)
			* back
			* CFrame.new(0, -0.42 * character:GetScale(), 0)
		for _, part in gear:GetChildren() do
			local held = part:FindFirstChild("Hang") :: Weld?
			local grip = part:GetAttribute("Grip") :: CFrame?
			if held and grip then
				local at = CFrame.new(grip.Position * character:GetScale()) * grip.Rotation
				held.C0 = hand.CFrame:ToObjectSpace(palm * at)
			end
		end
	end
end

function Wear.start()
	CollectionService:GetInstanceAddedSignal(Outfit.Tag):Connect(put)
	CollectionService:GetInstanceRemovedSignal(Outfit.Tag):Connect(function(mesh)
		worn[mesh] = nil
	end)
	for _, mesh in CollectionService:GetTagged(Outfit.Tag) do
		put(mesh)
	end
	RunService.PreRender:Connect(function()
		local now, camera = os.clock(), workspace.CurrentCamera.CFrame.Position
		for mesh, each in worn do
			if not mesh:IsDescendantOf(workspace) then
				worn[mesh] = nil
			elseif now >= each.due then
				local far = (each.mesh.Position - camera).Magnitude
				each.due = now + (if far > 150 then 1 / 10 elseif far > 70 then 1 / 30 else 0)
				bend(each)
			end
		end
	end)
end

return Wear
