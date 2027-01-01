--!strict
-- What each player class carries, and how it lies in the hand (art/models/gear.py draws it). server/Dress
-- welds it to the avatar; client/Guard turns a shield to the front for a block.
local Gear = {}

Gear.Shield = "Shield" -- the name of a shield inside the character's model "Gear"

-- on: the limb. turn: from the limb to the model, whose +Y is up along the weapon. out: studs away from the
-- place of the limb. hidden: only seen in a block.
export type Held = {
	model: string,
	on: string,
	size: number,
	turn: CFrame,
	out: Vector3?,
	shield: boolean?,
	hidden: boolean?,
}

local A = CFrame.Angles
-- From the fist forward, so that it goes on from the arm in a cut (Body.swing bends the wrist).
-- Rolled half over, so the blade is seen wide from above and from the side.
local FORWARD = A(math.rad(-72), 0, 0) * A(0, math.rad(50), 0)
-- The bow lies along the hand and stands upright when the arm is stretched out.
local BOW = CFrame.fromMatrix(Vector3.zero, Vector3.yAxis, -Vector3.zAxis)
-- On the outside of the left forearm.
local STRAPPED = A(0, math.rad(90), 0)
local SIDE = Vector3.new(-0.55, 0, 0)

Gear.Styles = {
	Sword = {
		{ model = "long_sword", on = "RightHand", size = 0.8, turn = FORWARD },
		{
			model = "knight_shield",
			on = "LeftLowerArm",
			size = 1.15,
			turn = STRAPPED,
			out = SIDE,
			shield = true,
			hidden = true,
		},
	},
	Archer = { { model = "long_bow", on = "LeftHand", size = 1, turn = BOW } },
	Giant = {}, -- bare hands: the owner wants no giant fists
	Tank = {
		{ model = "war_hammer", on = "RightHand", size = 0.75, turn = A(math.rad(-65), 0, 0) },
		{
			model = "tower_shield",
			on = "LeftLowerArm",
			size = 1.05,
			turn = STRAPPED,
			out = SIDE,
			shield = true,
		},
	},
	Wizard = {
		{
			model = "staff",
			on = "RightHand",
			size = 0.8,
			turn = A(math.rad(-24), 0, math.rad(-12)),
			out = Vector3.new(0, 0.1, 0),
		},
	},
} :: { [string]: { Held } }

-- The limbs of the blocky avatar, which has no hands of its own.
Gear.Blocky = { RightHand = "Right Arm", LeftHand = "Left Arm", LeftLowerArm = "Left Arm" }

-- Where a weapon is held, from the middle of the limb.
function Gear.grip(on: BasePart, held: Held, scale: number): CFrame
	local hold = on:FindFirstChild(
		if held.on == "RightHand" then "RightGripAttachment" else "LeftGripAttachment"
	)
	local at = if hold and hold:IsA("Attachment") then hold.Position else Vector3.zero
	return CFrame.new(at + (held.out or Vector3.zero) * scale) * held.turn
end

function Gear.of(character: Instance?): Model?
	return if character then character:FindFirstChild("Gear") :: Model? else nil
end

function Gear.shield(character: Instance?): BasePart?
	local gear = Gear.of(character)
	return if gear then gear:FindFirstChild(Gear.Shield) :: BasePart? else nil
end

return Gear
