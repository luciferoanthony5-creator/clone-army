--!strict
-- The body of a player class on a player. The avatar stays and does all the moving, unseen; the class body
-- (art/models/modern.py) hangs on its hips and client/Wear.luau bends its joints the same way.
local Outfit = {}

Outfit.Tag = "Outfit"
Outfit.Bone = "Worn" -- goes before the names of its joints
-- The mesh looks to +Z, characters to -Z.
Outfit.Half = CFrame.Angles(0, math.pi, 0)

function Outfit.hips(character: Instance): BasePart?
	return (character:FindFirstChild("LowerTorso") or character:FindFirstChild("Torso")) :: BasePart?
end

-- How high the middle of the hips is over the soles when the body stands at rest, and how high the joint
-- of the leg is. Avatars differ in both, so it is worked out from the one that is there.
function Outfit.stand(character: Model): number?
	local hips, root = Outfit.hips(character), character:FindFirstChild("HumanoidRootPart")
	local human = character:FindFirstChildOfClass("Humanoid")
	if not hips or not root or not root:IsA("BasePart") or not human then
		return nil
	end
	if hips.Name == "Torso" then
		return 3 * character:GetScale()
	end
	local from, to =
		root:FindFirstChild("RootRigAttachment"), hips:FindFirstChild("RootRigAttachment")
	local up = if from and to
		then (from :: Attachment).Position.Y - (to :: Attachment).Position.Y
		else 0
	return human.HipHeight + root.Size.Y / 2 + up
end

-- From the middle of the hips to the middle of the mesh, with its soles on the ground.
function Outfit.offset(character: Model, mesh: BasePart): CFrame?
	local stand = Outfit.stand(character)
	if not stand then
		return nil
	end
	local size = character:GetScale() * ((mesh:GetAttribute("Scale") :: number?) or 1)
	local middle = mesh:GetAttribute("Middle") :: Vector3
	return CFrame.new(0, -stand, 0) * CFrame.new(middle * size) * Outfit.Half
end

return Outfit
