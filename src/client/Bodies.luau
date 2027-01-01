--!strict
-- The bodies made in Blender (art/models/modern.py): one mesh each on the joints of Roblox's
-- newer avatar, with knees, elbows and fingers. Guards and the special clones wear them.
-- Units says where a body is and what its blow looks like; this turns the joints.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Outfit = require(ReplicatedStorage.Shared.Outfit)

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
	Raider = { Brawler = "raider", Archer = "raider_archer", Tank = "raider_tank" },
	Dark = { Brawler = "dark_knight", Archer = "dark_archer", Tank = "dark_tank" },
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

-- Plain clones look like the player class that fights the way they do.
local PLAIN = { Brawler = "knight", Archer = "forest_hood", Tank = "steel_guard" }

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
	knight = brute(STANCES.Tank, {
		RArm = { 4, 0, 20 },
		RFore = { 62, 0, 0 },
		LArm = { 14, 0, -24 },
		LFore = { 56, 0, 0 },
	}),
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
		if own then
			name = own .. "_" .. (if info.working then "Worker" else info.kind)
		else
			name = if info.working then "knight_Worker" else (PLAIN :: any)[info.kind]
		end
	end
	local all = models()
	return if name and all and all:FindFirstChild(name) then name else nil
end

-- The mesh looks to +Z, the game's characters to -Z.
local HALF = CFrame.Angles(0, math.pi, 0)
local TORSO = { UpperTorso = 0.4, Spine = 0.35, Chest = 0.25 }
Bodies.Torso = TORSO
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

-- The joints of a mesh that lies at `at`.
function Bodies.rig(mesh: MeshPart, at: CFrame): { [string]: Joint }
	local joints: { [string]: Joint } = {}
	for _, each in mesh:GetDescendants() do
		if each:IsA("Bone") then
			-- how the resting joint lies, seen by a character that looks to -Z
			local rest = (HALF * at:ToObjectSpace(each.WorldCFrame)).Rotation
			joints[(string.gsub(each.Name, "^" .. Outfit.Bone, ""))] =
				{ bone = each, rest = rest, back = rest:Inverse() }
		end
	end
	return joints
end

-- How far it is from the hip to the ankle.
function Bodies.legOf(joints: { [string]: Joint }): number
	return (joints.RightUpperLeg.bone.WorldPosition - joints.RightFoot.bone.WorldPosition).Magnitude
end

-- How a joint is turned now, seen by the character.
function Bodies.turnOf(mesh: MeshPart, joint: Joint): CFrame
	local now = mesh.CFrame:ToObjectSpace(joint.bone.TransformedWorldCFrame).Rotation
	return HALF * now * joint.back
end

function Bodies.build(name: string, kind: string, scale: number): Body
	local mesh = ((models() :: Instance):FindFirstChild(name) :: MeshPart):Clone()
	local model = Instance.new("Model")
	model.Name = kind
	mesh.CFrame = CFrame.identity
	mesh.Parent = model
	model.PrimaryPart = mesh
	local own = (mesh:GetAttribute("Scale") :: number?) or 1
	local joints = Bodies.rig(mesh, CFrame.identity)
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
