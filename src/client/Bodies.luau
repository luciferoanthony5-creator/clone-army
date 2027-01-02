--!strict
-- The bodies made in Blender (art/models/modern.py): one mesh each on the joints of Roblox's
-- newer avatar, with knees, elbows and fingers. Guards and the special clones wear them.
-- Units says where a body is and what its blow looks like; this turns the joints.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type Joint = { bone: Bone, rest: CFrame, back: CFrame }
export type Body = {
	model: Model,
	mesh: MeshPart,
	joints: { [string]: Joint },
	foot: CFrame, -- from the spot on the ground between the feet to the middle of the mesh
	stance: Stance,
	scale: number,
	leg: { hip: number, thigh: number, shin: number },
	due: number, -- when the joints turn next
	drop: number, -- how far the hips are over their resting height
}
-- Angles in degrees as in Blender: x forward, y to the left, z outward to the right.
type Turns = { [string]: { number } }
type Stance = {
	ready: Turns,
	armed: { [string]: boolean }, -- the hands that hold a weapon while running
	shield: boolean,
	short: boolean, -- short steps: a skirt
	fists: { [string]: boolean },
	run: { number }?, -- shield arm while running: shoulder and elbow
}

local Bodies = {}

local MADE = {
	Golden = "statue",
	Lava = "cracked_rock",
	Galaxy = "starlight",
	Slimy = "mushroom",
	Frozen = "yeti",
}
local CAMP = {
	Troll = { Brawler = "troll", Archer = "troll_archer", Tank = "troll_tank" },
	Golem = { Brawler = "golem", Archer = "golem_archer", Tank = "golem_tank" },
}

local READY: Turns = {
	Torso = { -2, 8, 0 },
	Head = { 0, -8, 0 },
	RArm = { 4, 0, 20 },
	RFore = { 62, 0, 0 },
	LArm = { 2, 0, -12 },
	LFore = { 38, 0, 0 },
	RLeg = { -6, -8, 5 },
	RShin = { -8, 0, 0 },
	RFoot = { 12, 0, 0 },
	LLeg = { 12, 8, -5 },
	LShin = { -14, 0, 0 },
	LFoot = { 2, 0, 0 },
}
local function ready(changes: Turns): Turns
	local all = table.clone(READY)
	for name, turn in changes do
		all[name] = turn
	end
	return all
end
local BOTH, RIGHT = { R = true, L = true }, { R = true }
local STANCES: { [string]: Stance } = {
	Brawler = { ready = READY, armed = RIGHT, shield = false, short = false, fists = RIGHT },
	Archer = {
		ready = ready({
			LArm = { 38, 0, -16 },
			LFore = { 34, 0, 0 },
			RArm = { -4, 0, 12 },
			RFore = { 40, 0, 0 },
		}),
		armed = BOTH,
		shield = false,
		short = false,
		fists = BOTH,
	},
	Tank = {
		ready = ready({
			RArm = { 2, 0, 34 },
			RFore = { 50, 0, 0 },
			LArm = { 14, 0, -24 },
			LFore = { 56, 0, 0 },
		}),
		armed = RIGHT,
		shield = true,
		short = false,
		fists = BOTH,
	},
}

-- Trolls and golems (art/models/brutes.py) hold their weapons in other ways.
local function brute(like: Stance, changes: Turns): Stance
	local own = table.clone(like)
	own.ready = ready(changes)
	if own.shield then
		own.run = { changes.LArm[1], changes.LFore[1] }
	end
	return own
end
local OWN: { [string]: Stance } = {
	troll = brute(STANCES.Brawler, {
		Torso = { -7, 8, 0 },
		RArm = { 8, 0, 16 },
		RFore = { 44, 0, 0 },
		LArm = { -14, 0, -18 },
		LFore = { 42, 0, 0 },
	}),
	troll_archer = brute(STANCES.Archer, {
		Torso = { -3, -8, 0 },
		Head = { 3, 8, 0 },
		LArm = { 30, 0, -16 },
		LFore = { 24, 0, 0 },
		RArm = { -8, 0, 12 },
		RFore = { 40, 0, 0 },
	}),
	troll_tank = brute(STANCES.Tank, {
		Torso = { -6, 0, 0 },
		Head = { 4, 0, 0 },
		RArm = { 4, 0, 20 },
		RFore = { 38, 0, 0 },
		LArm = { -10, 0, -14 },
		LFore = { 22, 0, 0 },
	}),
	golem = brute(STANCES.Brawler, {
		RArm = { 34, 0, 14 },
		RFore = { 8, 0, 0 },
		LArm = { -8, 0, -14 },
		LFore = { 16, 0, 0 },
	}),
	golem_archer = brute(STANCES.Archer, {
		LArm = { 48, 0, -20 },
		LFore = { 4, 0, 0 },
		RArm = { 12, 0, 10 },
		RFore = { 6, 0, 0 },
	}),
	golem_tank = brute(STANCES.Tank, {
		Torso = { -2, 0, 0 },
		Head = { 0, 0, 0 },
		RArm = { 30, 0, 20 },
		RFore = { 8, 0, 0 },
		LArm = { 2, 0, -12 },
		LFore = { 6, 0, 0 },
	}),
}

-- Raiders and Dark Knights are the ordinary Roblox body, as the players are (owner, 2027-01-01), in
-- clothes made of parts: trolls and golems stay monsters.
local SKIN = Color3.fromRGB(232, 180, 138)
local CLOTH = Color3.fromRGB(242, 236, 222)
local RED = Color3.fromRGB(210, 42, 48)
local LEATHER = Color3.fromRGB(88, 56, 36)
local BLACK = Color3.fromRGB(24, 22, 28)
local ARMOUR = Color3.fromRGB(52, 50, 66)
local PLATE = Color3.fromRGB(92, 90, 112)
local GLOW = Color3.fromRGB(255, 45, 55)
local FLAT, METAL, NEON = Enum.Material.SmoothPlastic, Enum.Material.Metal, Enum.Material.Neon

type Weld = (BasePart, Vector3, CFrame, Color3, Enum.Material?) -> Part
local LIMBS = { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder lies along X

-- Dresses an R6 body as one of the camp's people. False for people that have no outfit.
function Bodies.outfit(model: Model, folk: string, weld: Weld): boolean
	if folk ~= "Raider" and folk ~= "Dark" then
		return false
	end
	local parts: { [string]: BasePart } = {}
	for _, name in LIMBS do
		local limb = model:FindFirstChild(name) :: BasePart?
		if not limb then
			return false
		end
		parts[name] = limb
	end
	-- these would put the plain body's own colours back
	for _, each in model:GetDescendants() do
		if each:IsA("BodyColors") or each:IsA("HumanoidDescription") or each:IsA("Clothing") then
			each:Destroy()
		end
	end
	local head, torso = parts.Head, parts.Torso
	local function box(
		on: BasePart,
		size: Vector3,
		at: CFrame,
		color: Color3,
		material: Enum.Material?
	)
		return weld(on, size, at, color, material or FLAT)
	end
	local function round(
		on: BasePart,
		height: number,
		across: number,
		y: number,
		color: Color3,
		material: Enum.Material?
	)
		local made = box(
			on,
			Vector3.new(height, across, across),
			CFrame.new(0, y, 0) * UPRIGHT,
			color,
			material
		)
		made.Shape = Enum.PartType.Cylinder
		return made
	end
	local colors: { [string]: Color3 }
	if folk == "Raider" then
		colors = {
			Head = SKIN,
			Torso = CLOTH,
			["Left Arm"] = SKIN,
			["Right Arm"] = SKIN,
			["Left Leg"] = LEATHER,
			["Right Leg"] = LEATHER,
		}
		for stripe = 0, 2 do
			box(torso, Vector3.new(2.06, 0.3, 1.06), CFrame.new(0, 0.6 - stripe * 0.56, 0), RED)
		end
		box(torso, Vector3.new(2.1, 0.28, 1.1), CFrame.new(0, -0.9, 0), BLACK)
		box(
			torso,
			Vector3.new(0.4, 0.34, 0.1),
			CFrame.new(0, -0.9, -0.56),
			Color3.fromRGB(250, 200, 60),
			METAL
		)
		for _, name in { "Left Arm", "Right Arm" } do -- striped sleeves to the elbow
			local limb = parts[name]
			box(limb, Vector3.new(1.06, 0.9, 1.06), CFrame.new(0, 0.56, 0), CLOTH)
			box(limb, Vector3.new(1.1, 0.24, 1.1), CFrame.new(0, 0.72, 0), RED)
			box(limb, Vector3.new(1.1, 0.24, 1.1), CFrame.new(0, 0.3, 0), RED)
		end
		for _, name in { "Left Leg", "Right Leg" } do
			box(parts[name], Vector3.new(1.08, 0.7, 1.08), CFrame.new(0, -0.66, 0), BLACK)
		end
		-- the bandana, with its knot at the back, and the patch over one eye
		round(head, 0.42, 1.34, 0.46, RED)
		for side = -1, 1, 2 do
			box(
				head,
				Vector3.new(0.22, 0.6, 0.12),
				CFrame.new(side * 0.18, 0.1, 0.72) * CFrame.Angles(-0.5, 0, side * 0.35),
				RED
			)
		end
		box(head, Vector3.new(0.36, 0.3, 0.12), CFrame.new(0.22, 0.1, -0.61), BLACK)
		box(
			head,
			Vector3.new(1.05, 0.08, 0.08),
			CFrame.new(0, 0.2, -0.6) * CFrame.Angles(0, 0, 0.16),
			BLACK
		)
	else
		colors = {
			Head = BLACK,
			Torso = ARMOUR,
			["Left Arm"] = ARMOUR,
			["Right Arm"] = ARMOUR,
			["Left Leg"] = BLACK,
			["Right Leg"] = BLACK,
		}
		local face = head:FindFirstChildOfClass("Decal")
		if face then
			face:Destroy()
		end
		-- a closed helmet with a glowing slit, a crest
		round(head, 1.34, 1.42, 0.08, PLATE, METAL)
		box(head, Vector3.new(0.86, 0.17, 0.2), CFrame.new(0, 0.1, -0.66), GLOW, NEON)
		box(head, Vector3.new(0.16, 0.45, 1), CFrame.new(0, 0.9, 0.05), RED)
		-- breastplate with a red heart, belt, shoulders, gloves and greaves
		box(torso, Vector3.new(1.7, 1.25, 0.2), CFrame.new(0, 0.28, -0.55), PLATE, METAL)
		box(
			torso,
			Vector3.new(0.4, 0.4, 0.14),
			CFrame.new(0, 0.35, -0.66) * CFrame.Angles(0, 0, math.pi / 4),
			GLOW,
			NEON
		)
		box(torso, Vector3.new(2.1, 0.28, 1.1), CFrame.new(0, -0.85, 0), RED)
		for _, name in { "Left Arm", "Right Arm" } do
			local limb = parts[name]
			local out = if name == "Left Arm" then -1 else 1
			box(limb, Vector3.new(1.3, 0.55, 1.3), CFrame.new(out * 0.1, 0.8, 0), PLATE, METAL)
			box(limb, Vector3.new(0.3, 0.45, 0.3), CFrame.new(out * 0.35, 1.25, 0), BLACK, METAL)
			box(limb, Vector3.new(1.1, 0.7, 1.1), CFrame.new(0, -0.62, 0), PLATE, METAL)
		end
		for _, name in { "Left Leg", "Right Leg" } do
			box(parts[name], Vector3.new(1.1, 0.9, 1.1), CFrame.new(0, -0.55, 0), PLATE, METAL)
		end
	end
	local function colour()
		for name, color in colors do
			local limb = parts[name]
			limb.Color, limb.Material, limb.Transparency = color, FLAT, 0
		end
	end
	colour()
	task.defer(colour) -- the Humanoid can still recolour the limbs once the model is shown
	model:SetAttribute("Folk", folk)
	return true
end

local function models(): Instance?
	return ReplicatedStorage:FindFirstChild("PeopleModels")
end

-- The name of the body for a unit, or nil when it wears an avatar.
function Bodies.name(info: any): string?
	local name: string?
	if info.owner == 0 then
		local group = (CAMP :: any)[info.folk]
		name = group and group[info.kind]
	else
		local own = (MADE :: any)[info.mut]
		-- a plain clone is a copy of its owner
		name = own and own .. "_" .. (if info.working then "Worker" else info.kind)
	end
	local all = models()
	return if name and all and all:FindFirstChild(name) then name else nil
end

-- The mesh looks to +Z, the game's characters to -Z.
local HALF = CFrame.Angles(0, math.pi, 0)
local TORSO = { UpperTorso = 0.4, Spine = 0.35, Chest = 0.25 }
local SIDES = { { "R", "Right", 1 }, { "L", "Left", -1 } }

local function turned(x: number, y: number, z: number): CFrame
	return CFrame.fromEulerAnglesXYZ(math.rad(x), math.rad(y), math.rad(z))
end

function Bodies.bend(joints: { [string]: Joint }, name: string, to: CFrame)
	local joint = joints[name]
	if joint then
		joint.bone.Transform = joint.back * to * joint.rest
	end
end
local function bend(body: Body, name: string, to: CFrame)
	Bodies.bend(body.joints, name, to)
end

-- Fingers keep one shape, so they are set once: closed round a weapon, or loose.
function Bodies.fingers(joints: { [string]: Joint }, fists: { [string]: boolean })
	for _, side in SIDES do
		local fist, s = fists[side[1] :: string], side[3] :: number
		local hand = (side[2] :: string) .. "Hand"
		for index, finger in { "Index", "Middle", "Ring", "Pinky" } do
			local w = index - 1
			local curl = if fist then { 78, 84, 58 } else { 10 + 5 * w, 16 + 4 * w, 12 }
			for joint, angle in curl do
				Bodies.bend(joints, hand .. finger .. joint, turned(0, 0, -s * angle))
			end
		end
		local thumb = if fist
			then { { 0, 28, -34 }, { 0, 10, -38 }, { 0, 0, -34 } }
			else { { 0, 0, -4 }, { 0, 0, -8 }, { 0, 0, -8 } }
		for joint, a in thumb do
			Bodies.bend(joints, hand .. "Thumb" .. joint, turned(a[1], -s * a[2], s * a[3]))
		end
	end
end

-- The joints of a mesh. How each rests is worked out from the joints over it, not from where it is in the
-- world: a body that was just put on a player is still on its way there.
function Bodies.rig(mesh: MeshPart): { [string]: Joint }
	local joints: { [string]: Joint } = {}
	for _, each in mesh:GetDescendants() do
		if each:IsA("Bone") then
			-- how the resting joint lies, seen by a character that looks to -Z
			local within, over = each.CFrame, each.Parent
			while over and over:IsA("Bone") do
				within, over = over.CFrame * within, over.Parent
			end
			local rest = (HALF * within).Rotation
			joints[each.Name] = { bone = each, rest = rest, back = rest:Inverse() }
		end
	end
	return joints
end

function Bodies.build(name: string, kind: string, scale: number): Body
	local mesh = ((models() :: Instance):FindFirstChild(name) :: MeshPart):Clone()
	local model = Instance.new("Model")
	model.Name = kind
	mesh.CFrame = CFrame.identity
	mesh.Parent = model
	model.PrimaryPart = mesh
	local own = (mesh:GetAttribute("Scale") :: number?) or 1
	local joints = Bodies.rig(mesh)
	local function at(joint: string): Vector3
		return joints[joint].bone.WorldPosition
	end
	local middle = mesh:GetAttribute("Middle") :: Vector3
	local hip, knee, ankle = at("RightUpperLeg").Y, at("RightLowerLeg").Y, at("RightFoot").Y
	local body: Body = {
		model = model,
		mesh = mesh,
		joints = joints,
		foot = CFrame.new(middle * scale * own) * HALF,
		stance = OWN[name] or STANCES[kind] or STANCES.Brawler,
		scale = scale * own,
		leg = { hip = hip - ankle, thigh = hip - knee, shin = knee - ankle },
		due = 0,
		drop = 0,
	}
	if string.sub(name, 1, 6) == "statue" then
		body.stance = table.clone(body.stance)
		body.stance.short = true
	end
	Bodies.fingers(joints, body.stance.fists)
	if body.scale ~= 1 then
		model:ScaleTo(body.scale)
	end
	return body
end

local TILT = 33 -- the arms of the resting body point outward; this lets them hang
local HANG = { R = turned(0, 0, -TILT), L = turned(0, 0, TILT) }
local HANG_BACK = { R = HANG.L, L = HANG.R }
-- That turn for the arm a joint belongs to, and the one back.
function Bodies.hang(name: string): (CFrame, CFrame)
	local key = string.sub(name, 1, 1)
	return HANG[key] or CFrame.identity, HANG_BACK[key] or CFrame.identity
end

-- One frame. at: the spot on the ground and where it looks. phase and stride: the run.
-- pose: the blow, in the terms of Units (radians), and `on`, how much of it shows.
function Bodies.pose(
	body: Body,
	at: CFrame,
	phase: number,
	stride: number,
	pose: { [string]: number },
	working: boolean,
	flash: number
): CFrame
	-- far away or behind the camera nobody sees each step, so the joints turn less often there
	local now, camera = os.clock(), workspace.CurrentCamera.CFrame
	local off = at.Position - camera.Position
	local far = off.Magnitude
	if now < body.due then
		return at * CFrame.new(0, body.drop, 0) * body.foot
	end
	body.due = now
		+ (
			if far > 25 and off:Dot(camera.LookVector) < far * 0.3
				then 0.25
				elseif far > 110 then 1 / 16
				elseif far > 50 then 1 / 32
				else 0
		)
	local stance = body.stance
	local p, run = phase, math.min(1, stride)
	local on = pose.on or 0
	local breath = math.sin(now * 2.2 + p * 0.1) * 1.6
	local function mix(name: string, x: number, y: number, z: number): (number, number, number)
		local a = stance.ready[name]
		return a[1] + (x - a[1]) * run, a[2] + (y - a[2]) * run, a[3] + (z - a[3]) * run
	end

	-- chest and head
	local tx, ty, tz = mix("Torso", -15 - 2 * math.cos(2 * p), 13 * math.sin(p), 3 * math.cos(p))
	local lean, twist = math.deg(pose.lean or 0), math.deg(pose.twist or 0)
	tx += breath * 0.5 - lean + flash * 26
	ty = ty * (1 - on) + twist
	for part, share in TORSO do
		bend(body, part, turned(tx * share, ty * share, tz * share))
	end
	local hx, hy = mix("Head", 12 + 2 * math.cos(2 * p + 0.5), -11 * math.sin(p), 0)
	bend(body, "Head", turned(hx + lean * 0.6, hy * (1 - on) - twist * 0.8, 0))
	bend(body, "LowerTorso", turned(-3 * run, -8 * math.sin(p) * run, 0))

	local low = 0
	for _, side in SIDES do
		local key, name, s = side[1] :: string, side[2] :: string, side[3] :: number
		local q = if s > 0 then p else p + math.pi

		-- legs: heel folding up behind, toes pushing off
		local step = if stance.short then 0.42 else 1
		local hip = 14 + 46 * math.sin(q)
		local fold = math.max(0, math.cos(q + 0.35))
		local knee = -(16 + 88 * fold ^ 1.25)
		local push = math.max(0, -math.sin(q)) * math.max(0, math.sin(q + 2.2) + 0.6)
		local foot = -(hip + knee) * (if fold > 0 then 0.55 else 0.8) - 22 * math.min(1, push)
		local lx, ly, lz = mix(key .. "Leg", hip * step, 0, 2 * s)
		local kx = mix(key .. "Shin", knee * step, 0, 0)
		local fx = mix(key .. "Foot", foot * step, 0, 0)
		local legs = math.deg(pose.legs or 0) * s * (if stance.short then 0.5 else 1)
		if legs ~= 0 then
			local bent = math.abs(legs) * 0.45
			lx += legs + bent * 0.4
			kx -= bent
			fx += bent * 0.6 - legs * 0.5
		end
		bend(body, name .. "UpperLeg", turned(lx, ly, lz))
		bend(body, name .. "LowerLeg", turned(kx, 0, 0))
		bend(body, name .. "Foot", turned(fx, 0, 0))
		local toe = 38 * math.max(0, -math.sin(q + 0.5)) ^ 1.5 * run
		bend(body, name .. "ToeBase", turned(toe, 0, 0))
		local a, b = math.rad(lx), math.rad(lx + kx)
		low = math.max(low, body.leg.thigh * math.cos(a) + body.leg.shin * math.cos(b))

		-- arms
		local armed = stance.armed[key] == true
		local swing = -math.sin(q) * (if armed then 0.62 else 1)
		local ax, ay, az, ex
		if stance.shield and s < 0 then
			local held = stance.run or { 14, 46 }
			ax, ay, az = mix("LArm", held[1] + 12 * swing, 0, -10)
			ex = mix("LFore", held[2], 0, 0)
		else
			ax, ay, az = mix(
				key .. "Arm",
				(if armed then -6 else 4) + 50 * swing,
				0,
				(if armed then 17 else 9) * s
			)
			ex = mix(key .. "Fore", (if armed then 46 else 74) + 22 * swing, 0, 0)
		end
		ax += breath
		if working and s > 0 then
			ax, az, ex = 70 + math.sin(p) * 46, 8, 34 - math.sin(p) * 22
		end
		local hang, back = HANG[key], HANG_BACK[key]
		local arm = turned(ax, ay, az)
		if on > 0 then
			local up = pose[if s > 0 then "right" else "left"] or 0
			local out = pose[if s > 0 then "rightOut" else "leftOut"] or 0
			local blow = CFrame.Angles(0, out, 0) * CFrame.Angles(up, 0, 0)
			arm = arm:Lerp(blow, on)
			-- an arm behind the head is bent, one that strikes is nearly straight
			local bent = 14 + 50 * math.clamp((up - 1.8) / 1.1, 0, 1)
			ex += (bent - ex) * on
		end
		bend(body, name .. "UpperArm", arm * hang)
		bend(body, name .. "LowerArm", back * turned(ex, 0, 0) * hang)
	end

	-- the lower foot stays on the ground, with a moment in the air at every step
	local hop = 0.3
		* math.max(0, math.cos(2 * p + 0.5)) ^ 1.5
		* run
		* (if stance.short then 0.5 else 1)
	body.drop = (low - body.leg.hip + hop) * body.scale
	return at * CFrame.new(0, body.drop, 0) * body.foot
end

return Bodies
