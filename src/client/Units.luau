--!strict
-- Draws every unit. Clones are real copies of their owner's avatar (body, clothes, hats, face)
-- on a light R6 rig that only exists on this client; the server sends positions, health and
-- attack counts. Legs and arms are swung by code, so a hundred units need no Animators.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Ground = require(ReplicatedStorage.Shared.Ground)
local Powers = require(ReplicatedStorage.Shared.Powers)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Wire = require(ReplicatedStorage.Shared.Wire)
local Bars = require(script.Parent.Bars)
local Beasts = require(script.Parent.Beasts)
local Bodies = require(script.Parent.Bodies)
local Sounds = require(script.Parent.Sounds)
local Vfx = require(script.Parent.Vfx)

type View = {
	info: any,
	model: Model?,
	root: BasePart?,
	joints: { [string]: Motor6D },
	x: number,
	z: number,
	toX: number,
	toZ: number,
	angle: number,
	hp: number,
	hits: number,
	swing: number, -- 1 just struck, falls to 0
	phase: number,
	pace: number,
	bar: Bars.Bar?,
	arc: Rules.Arc?, -- thrown into the air: see Rules.arcHeight
	push: Vector3?, -- the way of the last blow
	pushAt: number?,
	flash: number,
	beast: Beasts.Beast?,
	body: Bodies.Body?, -- a sculpted one; without it the unit is an avatar
	lift: { from: number, till: number, height: number }?, -- floating during a finishing move
	way: { from: number, seconds: number, at: Vector2, to: Vector2 }?, -- a boss under way in a big move
	struck: number, -- when it last struck
	blow: any?, -- how: one of BLOWS
	raised: number?, -- since when it holds its weapon up against a player, before the blow
	aboard: boolean?, -- on the deck of its owner's boat
	height: number?, -- of that spot
	deck: Vector3?, -- where on it, seen from the middle of the deck
	still: number?, -- frozen by a heavy hit until then
	hop: { from: number, height: number }?, -- thrown up a little by something heavy
}

local Units = {}
local views: { [number]: View } = {}
Units.views = views
Units.hideClones = false -- during a film, so they do not stand before the camera

local folder = Instance.new("Folder")
folder.Name = "Units"
folder.Parent = workspace

local GUARD_SKIN = {
	Color3.fromRGB(126, 118, 140),
	Color3.fromRGB(110, 96, 132),
	Color3.fromRGB(96, 74, 122),
	Color3.fromRGB(82, 52, 104),
	Color3.fromRGB(58, 30, 78),
}
local VIEW_DISTANCE = 280

local function bodyPart(model: Model, name: string): BasePart?
	return model:FindFirstChild(name) :: BasePart?
end

local function weldTo(
	part: BasePart,
	size: Vector3,
	at: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local made = Instance.new("Part")
	made.Size = size
	made.CFrame = part.CFrame * at
	made.Color = color
	made.Material = material or Enum.Material.SmoothPlastic
	made.CanCollide, made.CanQuery, made.CanTouch, made.Massless = false, false, false, true
	made.CastShadow = false
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0 = part, made, at
	weld.Parent = made
	made.Parent = part.Parent
	return made
end

local WOOD = Color3.fromRGB(120, 80, 48)
local STEEL = Color3.fromRGB(215, 222, 232)
local GOLD = Color3.fromRGB(250, 200, 60)

-- A weapon made in Blender (art/models/gear.py), held at its origin.
local function hold(part: BasePart, name: string, at: CFrame, scale: number)
	local all = ReplicatedStorage:FindFirstChild("PeopleModels")
	for _, piece in { name, name .. "_glow" } do
		local source = all and all:FindFirstChild(piece) :: MeshPart?
		if source then
			local made = source:Clone()
			made.Size *= scale
			made.Anchored, made.CastShadow = false, false
			if piece ~= name then
				made.Material = Enum.Material.Neon
			end
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1 = part, made
			weld.C0 = at * CFrame.new(source:GetAttribute("Middle") :: Vector3 * scale)
			weld.Parent = made
			made.Parent = part.Parent
		end
	end
end

local BOWS = { "hunter_bow", "bone_bow" }
local SHIELDS = { "shield_knight", "shield_iron_wood", "shield_moss" }

-- `id` picks one of the designs, so an army is not all alike; three in a row are often one of each kind.
local function arm(model: Model, kind: string, working: boolean, id: number)
	local right, left = bodyPart(model, "Right Arm"), bodyPart(model, "Left Arm")
	if not right or not left then
		return
	end
	local grip = CFrame.new(0, -1.1, 0)
	if working then
		weldTo(right, Vector3.new(0.25, 0.25, 2.6), grip * CFrame.new(0, 0, -0.9), WOOD)
		weldTo(right, Vector3.new(0.7, 1.5, 0.7), grip * CFrame.new(0, 0, -2.1), STEEL)
	elseif kind == "Archer" then
		local ahead = CFrame.new(0, 0, -0.35) * CFrame.Angles(0, -math.pi / 2, 0) -- the string to the archer
		hold(left, BOWS[id // 3 % #BOWS + 1], grip * ahead, 0.68)
	elseif kind == "Tank" then
		local out = CFrame.new(-0.72, -0.4, -0.3) * CFrame.Angles(0, math.pi / 2, 0)
		hold(left, SHIELDS[id // 3 % #SHIELDS + 1], out, 0.95)
		weldTo(right, Vector3.new(0.3, 0.3, 2), grip * CFrame.new(0, 0, -0.8), WOOD)
		weldTo(right, Vector3.new(1, 1, 1), grip * CFrame.new(0, 0, -2), STEEL, Enum.Material.Metal)
	else
		hold(right, "long_sword", grip * CFrame.Angles(math.rad(-75), 0, 0), 0.62)
	end
end

local MATERIAL = {
	Slimy = { Enum.Material.Glass, 0.25 },
	Golden = { Enum.Material.Metal, 0 },
	Frozen = { Enum.Material.Ice, 0.15 },
	Lava = { Enum.Material.CrackedLava, 0 },
	Galaxy = { Enum.Material.Neon, 0 },
}

local function paint(model: Model, color: Color3, material: Enum.Material, see: number)
	for _, each in model:GetDescendants() do
		if
			each:IsA("Clothing")
			or each:IsA("BodyColors")
			or each:IsA("ShirtGraphic")
			or each:IsA("SurfaceAppearance")
			or each:IsA("HumanoidDescription") -- it would put the skin colour back
		then
			each:Destroy()
		elseif each:IsA("BasePart") and each.Name ~= "HumanoidRootPart" then
			each.Color = if each.Name == "Handle" then color:Lerp(Color3.new(), 0.25) else color
			each.Material = material
			each.Transparency = see
			if each:IsA("MeshPart") then
				each.TextureID = ""
			end
		elseif each:IsA("CharacterMesh") then -- classic body packages: keep the shape, drop the picture
			each.BaseTextureId = 0
			each.OverlayTextureId = 0
		elseif each:IsA("SpecialMesh") and each.Parent and each.Parent.Name == "Handle" then
			each.TextureId = ""
			local tint = color:Lerp(Color3.new(), 0.25)
			each.VertexColor = Vector3.new(tint.R, tint.G, tint.B)
		end
	end
end

local templates: { [number]: Model | boolean } = {}

local function finish(model: Model): Model
	for _, each in model:GetDescendants() do
		if each:IsA("BasePart") then
			each.CanCollide, each.CanQuery, each.CanTouch, each.Massless = false, false, false, true
			each.CollisionGroup = "Units" -- the Humanoid turns CanCollide back on; the group still holds
			each.Anchored = each.Name == "HumanoidRootPart"
			each.CastShadow = each.Name == "Torso"
		elseif each:IsA("LuaSourceContainer") or each:IsA("Animator") then
			each:Destroy()
		end
	end
	local human = model:FindFirstChildOfClass("Humanoid")
	if human then
		human.EvaluateStateMachine = false
		human.RequiresNeck = false
		human.BreakJointsOnDeath = false
		human.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		human.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end
	return model
end

-- The avatar copy for one user, made once. 0 is the guards' plain body.
local function template(userId: number): Model?
	local known = templates[userId]
	if known then
		return if typeof(known) == "Instance" then known else nil
	end
	templates[userId] = true
	task.spawn(function()
		local description: HumanoidDescription? = nil
		if userId == 0 then
			description = Instance.new("HumanoidDescription")
		else
			local owner = Players:GetPlayerByUserId(userId)
			local human = owner
				and owner.Character
				and owner.Character:FindFirstChildOfClass("Humanoid")
			local ok, found = pcall(function()
				return Players:GetHumanoidDescriptionFromUserIdAsync(userId)
			end)
			if ok then
				description = found
			elseif human then
				description = human:GetAppliedDescription()
			else
				description = Instance.new("HumanoidDescription")
			end
		end
		local ok, model = pcall(function()
			return Players:CreateHumanoidModelFromDescriptionAsync(
				description :: HumanoidDescription,
				Enum.HumanoidRigType.R6
			)
		end)
		if ok and model then
			templates[userId] = finish(model)
		else
			warn("[Units] no avatar copy for " .. userId .. ": " .. tostring(model))
			task.wait(5)
			templates[userId] = nil :: any
		end
	end)
	return nil
end

local function sparkle(info: any, parent: Instance)
	if info.mut ~= "Galaxy" and info.mut ~= "Lava" and info.mut ~= "Golden" then
		return
	end
	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new((Config.Mutations :: any)[info.mut].color)
	sparks.LightEmission = 0.8
	sparks.Size = NumberSequence.new(0.35, 0)
	sparks.Rate = 7
	sparks.Lifetime = NumberRange.new(0.6, 1.1)
	sparks.Speed = NumberRange.new(1, 2)
	sparks.Parent = parent
end

local function dress(view: View)
	local info = view.info
	if info.beast then
		if not view.beast then
			view.beast = Beasts.build(info.beast)
			view.model = (view.beast :: Beasts.Beast).model
		end
		return
	end
	local sculpted = Bodies.name(info)
	if sculpted then
		if view.model then
			view.model:Destroy()
		end
		local body = Bodies.build(sculpted, info.kind, info.scale)
		view.body, view.model, view.root, view.bar = body, body.model, body.mesh, nil
		sparkle(info, body.joints.Chest.bone)
		return
	end
	view.body = nil
	local from = template(info.owner)
	if view.model then
		view.model:Destroy()
		view.model = nil
		view.root = nil
		view.bar = nil
	end
	if not from then
		return
	end
	local model = from:Clone()
	model.Name = info.kind
	local dressed = info.owner == 0 and Bodies.outfit(model, info.folk, weldTo)
	if info.owner == 0 and not dressed then
		local skin = GUARD_SKIN[info.level] or GUARD_SKIN[1]
		paint(model, skin, Enum.Material.SmoothPlastic, 0)
		local torso, head = bodyPart(model, "Torso"), bodyPart(model, "Head")
		if torso and head then
			local red = Color3.fromRGB(255, 60, 70)
			torso.Color = skin:Lerp(Color3.new(), 0.45)
			local face = head:FindFirstChildOfClass("Decal")
			if face then
				face:Destroy()
			end
			for side = -1, 1, 2 do
				weldTo(
					head,
					Vector3.new(0.28, 0.2, 0.1),
					CFrame.new(side * 0.25, 0.1, -0.6) * CFrame.Angles(0, 0, side * 0.4),
					red,
					Enum.Material.Neon
				)
			end
			if info.boss then
				for spike = 0, 5 do
					weldTo(
						head,
						Vector3.new(0.3, 0.9, 0.3),
						CFrame.Angles(0, spike * math.pi / 3, 0) * CFrame.new(0, 0.85, 0.5),
						GOLD,
						Enum.Material.Metal
					)
				end
			end
		end
	elseif info.owner ~= 0 and info.mut ~= "Normal" then
		local look = (MATERIAL :: any)[info.mut]
		local color = (Config.Mutations :: any)[info.mut].color
		paint(model, color, look[1], look[2])
		task.defer(function() -- the Humanoid can still recolour the limbs once the model is shown
			for _, name in { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" } do
				local limb = bodyPart(model, name)
				if limb then
					limb.Color = color
				end
			end
		end)
	end
	arm(model, info.kind, info.working, info.id)
	local torso = bodyPart(model, "Torso")
	if torso then
		sparkle(info, torso)
	end
	if info.scale ~= 1 then
		model:ScaleTo(info.scale)
	end
	view.joints = {}
	for _, each in model:GetDescendants() do
		if each:IsA("Motor6D") then
			view.joints[each.Name] = each
		end
	end
	view.model = model
	view.root = bodyPart(model, "HumanoidRootPart")
end

local function puff(at: Vector3, color: Color3, count: number, size: number)
	for _ = 1, count do
		local bit = Instance.new("Part")
		bit.Shape = Enum.PartType.Ball
		local wide = size * (0.6 + math.random() * 0.8)
		bit.Size = Vector3.one * wide
		bit.Color = color
		bit.Material = Enum.Material.SmoothPlastic
		bit.Anchored, bit.CanCollide, bit.CanQuery, bit.CanTouch, bit.CastShadow =
			true, false, false, false, false
		bit.Position = at
		bit.Parent = folder
		local out = Vector3.new(math.random() - 0.5, math.random() * 0.7, math.random() - 0.5) * 9
		local tween = TweenService:Create(
			bit,
			TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{
				Position = at + out,
				Size = Vector3.one * 0.05,
				Transparency = 0.5,
			}
		)
		tween.Completed:Once(function()
			bit:Destroy()
		end)
		tween:Play()
	end
end
Units.puff = puff

-- The level is that of the camp, as on its sign.
local NAMES = { Raider = "Raider", Dark = "Dark Knight", Troll = "Troll", Golem = "Lava Golem" }
local function nameOf(info: any): string
	local name = (NAMES :: any)[info.folk] or "Guard"
	if info.kind == "Archer" then
		name = if info.folk == "Dark" then "Dark Archer" else name .. " Archer"
	end
	return `{name}  Lv. {info.level}`
end

local function setBar(view: View)
	local model = view.model
	local body = view.body
	local head = if body then body.mesh else model and bodyPart(model, "Head")
	if not head or view.info.boss then -- a boss has its bar at the top of the screen
		return
	end
	local bar = view.bar
	local foe = view.info.owner == 0
	if not bar then
		if view.hp >= 1 and not foe then -- an enemy has its name over it from the start
			return
		end
		local up = if body then body.mesh.Size.Y / 2 + 0.7 else 1.6 * view.info.scale
		bar = Bars.make(head, up, if foe then nameOf(view.info) else nil)
		view.bar = bar
	end
	Bars.set(bar :: Bars.Bar, math.clamp(view.hp, 0, 1))
end

function Units.heightOf(view: View): number
	return Rules.arcHeight(view.arc, os.clock())
end

-- Guards are thrown into the air, or on from there: see Army.launch.
function Units.arcs(list: { any })
	local now = os.clock()
	for _, each in list do
		local view = views[each.id]
		if view then
			view.arc = { at = now, from = each.from, speed = each.speed, bounce = each.bounce }
			view.hop = nil
			if each.speed < 0 then -- down: the ground answers when it gets there
				local arc = view.arc :: Rules.Arc
				task.delay(Rules.arcTime(arc) - 2 * arc.bounce / Powers.Air.gravity, function()
					Units.onSpiked(Ground.point(view.x, view.z))
				end)
			end
		end
	end
end
Units.onSpiked = function(_at: Vector3) end

-- For a moment the guards near a spot move as if under water.
local slowAt, slowTill, slowReach = Vector3.zero, 0, 0
function Units.slow(at: Vector3, reach: number, seconds: number)
	slowAt, slowReach, slowTill = at, reach, os.clock() + seconds
end

-- A guard raises its weapon against the player: a red glint, so there is time to answer.
function Units.tell(id: number)
	local view = views[id]
	local model = view and view.model
	if not view or not model or not model.Parent then
		return
	end
	local at = Ground.point(view.x, view.z, 5.6 * view.info.scale)
	local red = Color3.fromRGB(255, 60, 60)
	for turn = 0, 1 do
		local ray = Vfx.sliver(
			CFrame.lookAt(at, workspace.CurrentCamera.CFrame.Position)
				* CFrame.Angles(0, 0, turn * math.pi / 2 + 0.3)
				* CFrame.Angles(math.pi / 2, 0, 0),
			Vector3.one * 0.3,
			if turn == 0 then red else Color3.fromRGB(255, 190, 170),
			0.32
		)
		Vfx.tween(ray, 0.1, { Size = Vector3.new(0.35, 0.35, 3.4) * view.info.scale })
		task.delay(0.14, Vfx.tween, ray, 0.17, { Size = Vector3.one * 0.05 })
	end
	if not view.beast then
		view.raised = os.clock()
		Vfx.blink(model, red, 0.3, 0.6) -- mostly the outline: a whole group may do it at once
	end
end

-- The way a blow of the player goes, for how the one who is hit gives way.
function Units.pushed(id: number, way: Vector3)
	local view = views[id]
	if view then
		view.push, view.pushAt = way, os.clock()
	end
end

-- Clones who add a blow of their own jump in.
function Units.leap(ids: { number })
	for index, id in ids do
		local view = views[id]
		if view then
			view.hop = { from = os.clock() + index * 0.04, height = 6 }
		end
	end
end

-- After a victory a player's clones hop for joy, each in its own time.
function Units.cheer(owner: number)
	for id, view in views do
		if view.info.owner == owner and not view.info.working then
			for each = 0, 2 do
				task.delay(0.3 + (id % 7) * 0.06 + each * 0.5, function()
					view.hop = { from = os.clock(), height = 3 }
				end)
			end
		end
	end
end

-- How many guards stand close to a spot.
function Units.crowd(at: Vector3, within: number): number
	local count = 0
	for _, view in views do
		if
			view.info.owner == 0
			and math.abs(view.x - at.X) < within
			and math.abs(view.z - at.Z) < within
		then
			count += 1
		end
	end
	return count
end

-- Guards near a spot float up between two moments (seconds from now), then drop.
function Units.lift(at: Vector3, reach: number, height: number, from: number, till: number)
	local now = os.clock()
	for _, view in views do
		if view.info.owner == 0 and not view.info.boss then
			local far = math.sqrt((view.x - at.X) ^ 2 + (view.z - at.Z) ^ 2)
			if far < reach then
				view.lift = { from = now + from, till = now + till, height = height }
			end
		end
	end
end

-- Something heavy lands: everyone near hops, the closest first and highest. Also the own clones.
local HOP = 0.42
function Units.hop(at: Vector3, reach: number, height: number)
	for _, view in views do
		local far = math.sqrt((view.x - at.X) ^ 2 + (view.z - at.Z) ^ 2)
		if far < reach and not view.info.boss then
			view.hop = {
				from = os.clock() + far / 110,
				height = height * (1 - far / reach),
			}
		end
	end
end

-- Where a unit stands now and how big it is; nil when it is gone.
function Units.find(id: number): (Vector3?, number)
	local view = views[id]
	if not view then
		return nil, 1
	end
	return Vector3.new(view.x, 0, view.z), view.info.scale or 1
end

local function hopped(view: View): number
	local hop = view.hop
	local share = if hop then (os.clock() - hop.from) / HOP else 0
	if not hop or share <= 0 then
		return 0
	elseif share >= 1 then
		view.hop = nil
		return 0
	end
	return hop.height * 4 * share * (1 - share)
end

local function lifted(view: View): number
	local lift = view.lift
	if not lift then
		return 0
	end
	local now = os.clock()
	if now > lift.till + 0.3 then
		view.lift = nil
		return 0
	elseif now > lift.till then
		return lift.height * (1 - ((now - lift.till) / 0.3) ^ 2)
	end
	local share = math.clamp((now - lift.from) / 1.1, 0, 1)
	return lift.height * share * share * (3 - 2 * share)
end

-- The closest unit of the other side, for facing, arrows and the player's aim.
function Units.bossNear(at: Vector3, within: number): boolean
	for _, view in views do
		if view.info.boss and view.info.owner == 0 and view.hp > 0 then
			if (Vector3.new(view.x, at.Y, view.z) - at).Magnitude < within then
				return true
			end
		end
	end
	return false
end

-- rival: a player whose charging clones count as well.
function Units.nearestFoe(
	x: number,
	z: number,
	within: number,
	mine: boolean,
	rival: number?
): View?
	local other = rival and Players:GetPlayerByUserId(rival)
	local theirs = if other and other:GetAttribute("Order") == "charge" then rival else nil
	local best, bestFar = nil, within
	for _, view in views do
		if
			((view.info.owner == 0) == mine or (theirs and view.info.owner == theirs))
			and not view.info.working
		then
			local far = math.sqrt((view.x - x) ^ 2 + (view.z - z) ^ 2)
			if far < bestFar then
				best, bestFar = view, far
			end
		end
	end
	return best
end

local function shoot(view: View, target: View)
	local from = Ground.point(view.x, view.z, 3.6)
	local to = Ground.point(target.x, target.z, 3 * target.info.scale)
	if (to - from).Magnitude < 1 then
		return
	end
	local arrow = Instance.new("Part")
	arrow.Size = Vector3.new(0.18, 0.18, 2.4)
	arrow.Color = if view.info.owner == 0
		then Color3.fromRGB(255, 90, 90)
		else Color3.fromRGB(255, 240, 180)
	arrow.Material = Enum.Material.Neon
	arrow.Anchored, arrow.CanCollide, arrow.CanQuery, arrow.CanTouch = true, false, false, false
	arrow.CFrame = CFrame.lookAt(from, to)
	arrow.Parent = folder
	local tween = TweenService:Create(
		arrow,
		TweenInfo.new((to - from).Magnitude / 110, Enum.EasingStyle.Linear),
		{ CFrame = CFrame.lookAt(from, to) + (to - from) }
	)
	tween.Completed:Once(function()
		arrow:Destroy()
	end)
	tween:Play()
end

-- How they strike. Each blow is a few poses in time (seconds), eased from one to the next:
-- right, left: how far an arm is raised forward. rightOut, leftOut: how far it is swung to the
-- left (less than 0: to the right). twist: the chest to the left. lean: forward. step: studs
-- ahead. up: off the ground. legs: right foot forward, left foot back.
-- cut: when it lands, and the tilt of its light.
type Pose = { [string]: number }
type Blow = { poses: { Pose }, cut: number, tilt: number?, back: boolean?, slam: boolean? }
local BLOWS: { [string]: { Blow } } = {
	Brawler = {
		{ -- down from over the shoulder
			cut = 0.1,
			tilt = 1.25,
			poses = {
				{
					at = 0.09,
					right = 2.9,
					left = 0.9,
					twist = -0.55,
					lean = -0.2,
					step = -0.4,
					legs = -0.3,
				},
				{
					at = 0.19,
					right = 0.35,
					left = -0.9,
					twist = 0.6,
					lean = 0.45,
					step = 1.7,
					legs = 0.9,
				},
				{
					at = 0.3,
					right = 0.1,
					left = -0.7,
					twist = 0.5,
					lean = 0.4,
					step = 1.5,
					legs = 0.8,
				},
				{ at = 0.55 },
			},
		},
		{ -- flat, right to left
			cut = 0.09,
			tilt = 0.12,
			poses = {
				{
					at = 0.08,
					right = 1.5,
					rightOut = -1.4,
					left = 0.8,
					twist = -0.9,
					step = -0.2,
					legs = -0.4,
				},
				{
					at = 0.18,
					right = 1.4,
					rightOut = 1,
					left = -0.8,
					twist = 0.95,
					lean = 0.2,
					step = 1.5,
					legs = 0.8,
				},
				{
					at = 0.3,
					right = 1.2,
					rightOut = 1.2,
					left = -0.8,
					twist = 1,
					lean = 0.2,
					step = 1.4,
					legs = 0.7,
				},
				{ at = 0.55 },
			},
		},
		{ -- flat, back again
			cut = 0.09,
			tilt = -0.25,
			back = true,
			poses = {
				{
					at = 0.08,
					right = 1.4,
					rightOut = 1.2,
					left = -0.4,
					twist = 0.9,
					step = 0.2,
					legs = 0.5,
				},
				{
					at = 0.18,
					right = 1.8,
					rightOut = -1.3,
					left = 1,
					twist = -0.9,
					lean = 0.15,
					step = 1.6,
					legs = -0.8,
				},
				{
					at = 0.3,
					right = 1.7,
					rightOut = -1.5,
					left = 0.9,
					twist = -0.9,
					lean = 0.1,
					step = 1.4,
					legs = -0.7,
				},
				{ at = 0.55 },
			},
		},
		{ -- a leap, with both hands
			cut = 0.2,
			tilt = 1.5,
			slam = true,
			poses = {
				{ at = 0.15, right = 3, left = 2.9, lean = -0.35, step = 0.6, up = 3, legs = 0.9 },
				{ at = 0.25, right = 0.3, left = 0.3, lean = 0.75, step = 2.2, up = 0, legs = 0.6 },
				{ at = 0.38, right = 0.2, left = 0.2, lean = 0.65, step = 2.1, legs = 0.5 },
				{ at = 0.62 },
			},
		},
	},
	Tank = {
		{ -- the shield first, with the whole shoulder behind it
			cut = 0.1,
			poses = {
				{
					at = 0.09,
					left = 0.7,
					leftOut = 0.5,
					right = -0.6,
					twist = 0.7,
					lean = -0.1,
					step = -0.6,
					legs = 0.4,
				},
				{
					at = 0.18,
					left = 1.6,
					right = -0.9,
					twist = -0.7,
					lean = 0.4,
					step = 2.1,
					legs = -0.9,
				},
				{
					at = 0.32,
					left = 1.5,
					right = -0.7,
					twist = -0.6,
					lean = 0.35,
					step = 1.9,
					legs = -0.8,
				},
				{ at = 0.6, left = 0.9 },
			},
		},
		{ -- the hammer, down on the ground
			cut = 0.18,
			tilt = 1.5,
			slam = true,
			poses = {
				{
					at = 0.15,
					right = 3,
					left = 0.9,
					twist = -0.4,
					lean = -0.4,
					step = -0.3,
					legs = -0.5,
				},
				{
					at = 0.24,
					right = 0.4,
					left = 0.6,
					twist = 0.4,
					lean = 0.75,
					step = 1.4,
					legs = 0.9,
				},
				{
					at = 0.4,
					right = 0.3,
					left = 0.6,
					twist = 0.4,
					lean = 0.7,
					step = 1.3,
					legs = 0.8,
				},
				{ at = 0.7, left = 0.9 },
			},
		},
	},
	Archer = {
		{ -- side on, string to the cheek, and the arm flies back
			cut = 0.02,
			poses = {
				{
					at = 0.02,
					left = 1.55,
					leftOut = 0.7,
					right = 1.5,
					rightOut = 0.2,
					twist = -0.8,
					lean = -0.05,
					legs = -0.5,
				},
				{
					at = 0.1,
					left = 1.65,
					leftOut = 0.7,
					right = 1.5,
					rightOut = -1.3,
					twist = -1,
					lean = -0.22,
					step = -0.7,
					legs = -0.6,
				},
				{
					at = 0.3,
					left = 1.4,
					leftOut = 0.6,
					right = 1.1,
					rightOut = -0.9,
					twist = -0.8,
					lean = -0.1,
					step = -0.4,
					legs = -0.5,
				},
				{ at = 0.55 },
			},
		},
	},
} :: any

local STILL: Pose = { at = 0 }
local RAISED = Config.Tell + 0.35 -- the longest it holds the weapon up: the blow comes after Config.Tell and the way here

-- hits: how many blows it has struck, as it crosses the network (modulo 16).
local function nextBlow(view: View, hits: number): Blow
	local list = BLOWS[view.info.kind] or BLOWS.Brawler
	return list[(view.info.id + hits % 16) % #list + 1]
end

local function posed(view: View): Pose?
	local blow = view.blow
	local since = os.clock() - view.struck
	if not blow then
		local raised = os.clock() - (view.raised or -9)
		if raised > RAISED then
			return nil
		end
		-- up in the first part of the time it gives a warning, and down again when nothing comes of it
		local share = math.min(raised / (Config.Tell * 0.6), (RAISED - raised) / 0.15, 1)
		share = share * share * (3 - 2 * share)
		local held: Pose = { on = share }
		for key, value in nextBlow(view, view.hits + 1).poses[1] do
			held[key] = value * share
		end
		return held
	end
	local before = STILL
	for _, pose in blow.poses do
		if since < pose.at then
			local share = (since - before.at) / (pose.at - before.at)
			share = share * share * (3 - 2 * share)
			local mixed: Pose = {}
			for _, key in
				{ "right", "left", "rightOut", "leftOut", "twist", "lean", "step", "up", "legs" }
			do
				local from, to = before[key] or 0, pose[key] or 0
				mixed[key] = from + (to - from) * share
			end
			mixed.on = if before == STILL -- how much of the blow shows
				then share
				elseif pose == blow.poses[#blow.poses] then 1 - share
				else 1
			return mixed
		end
		before = pose
	end
	view.blow = nil
	return nil
end

-- The light of a blow. A big fight has dozens a second, so only so many are drawn, the near ones.
local lights, lit = 0, 0
local function flash(view: View, foe: View, blow: Blow)
	local now = os.clock()
	lights = math.min(12, lights + (now - lit) * 22)
	lit = now
	local at = Ground.point(view.x, view.z, 3 * view.info.scale)
	local eye = workspace.CurrentCamera.CFrame.Position
	if lights < 1 or (eye - at).Magnitude > 110 then
		return
	end
	lights -= 1
	local mut = (Config.Mutations :: any)[view.info.mut]
	local color = if view.info.owner == 0
		then Color3.fromRGB(255, 96, 84)
		elseif view.info.mut == "Normal" or not mut then Color3.fromRGB(170, 222, 255)
		else mut.color
	local face = CFrame.lookAt(at, Vector3.new(foe.x, at.Y, foe.z))
	local size = view.info.scale
	if blow.tilt then
		Vfx.slash(
			face * CFrame.new(0, 0, -1) * CFrame.Angles(0, 0, blow.tilt),
			4.6 * size,
			if blow.back then -2.6 else 2.6,
			1.5 * size,
			color,
			0.24,
			0.07,
			nil,
			8
		)
	end
	-- sparks fly off the one who is hit
	local hit = Ground.point(foe.x, foe.z, 3 * math.min(foe.info.scale, 1.5))
		- face.LookVector * 1.2 * foe.info.scale
	for index = 1, if blow.slam then 7 else 5 do
		local way = (face.LookVector * 0.5 + Vector3.new(
			math.random() - 0.5,
			math.random() * 0.9,
			math.random() - 0.5
		) * 1.6).Unit
		local spark = Vfx.sliver(
			CFrame.lookAlong(hit, way),
			Vector3.new(0.35, 0.35, 0.8),
			if index % 2 == 0 then color else Color3.fromRGB(255, 244, 200),
			0.3
		)
		Vfx.tween(spark, 0.28, {
			CFrame = CFrame.lookAlong(hit + way * (3.5 + math.random() * 3), way),
			Size = Vector3.new(0.05, 0.05, 2.4),
		})
	end
	if blow.slam then
		local foot = Ground.point(foe.x, foe.z, 0.4)
		for _, bar in Vfx.ring(foot, 1.6, 0.7, color, 0.32) do
			Vfx.tween(bar, 0.3, {
				CFrame = bar.CFrame.Rotation + foot + (bar.Position - foot) * 3,
				Size = bar.Size * Vector3.new(3, 0.3, 0.4),
				Transparency = 1,
			})
		end
	end
end

local function strike(view: View, foe: View)
	local blow = nextBlow(view, view.hits)
	-- a weapon that is up already comes straight down
	local up = if view.raised and os.clock() - view.raised < RAISED then blow.poses[1].at else 0
	view.blow, view.struck, view.raised = blow, os.clock() - up, nil
	if view.model and view.model.Parent and not view.beast then
		task.delay(math.max(blow.cut - up, 0), flash, view, foe, blow)
	end
end

-- A beast's big move, as the server sends it. `landed` gets where it hit.
local ROAR = { ["Old Kaboom"] = "Kaboom", ["King Gloop"] = "Gloop", ["Bonejaw"] = "Bonejaw" }
function Units.beastMove(data: any, landed: (Vector3) -> ())
	local view = views[data.id]
	if view and view.beast then
		view.angle = math.atan2(-(data.x - view.x), -(data.z - view.z))
		local at = CFrame.new(Ground.point(view.x, view.z)) * CFrame.Angles(0, view.angle, 0)
		local eye = workspace.CurrentCamera.CFrame.Position
		Sounds.play(ROAR[view.info.beast], at.Position)
		if data.travel then
			local travel = data.travel
			view.way = {
				from = os.clock() + travel.start,
				seconds = travel.seconds,
				at = Vector2.new(travel.fromX, travel.fromZ),
				to = Vector2.new(travel.x, travel.z),
			}
		end
		Beasts.act(view.beast, data, (eye - at.Position).Magnitude < 130, function()
			landed(Ground.point(view.x, view.z))
		end)
	end
end

local function add(list: { any })
	for _, info in list do
		local old = views[info.id]
		if old and old.model then
			old.model:Destroy()
		end
		local view: View = {
			info = info,
			model = nil,
			root = nil,
			joints = {},
			x = info.x,
			z = info.z,
			toX = info.x,
			toZ = info.z,
			angle = if info.owner == 0 then math.pi else 0,
			hp = 1,
			hits = 0,
			swing = 0,
			phase = math.random() * 6,
			pace = 0,
			bar = nil,
			flash = 0,
			beast = nil,
			struck = -9,
		}
		views[info.id] = view -- its body is made when it comes near
	end
end

-- Whom a unit strikes at: for a clone also the player its owner fights with, and their clones.
local function foeOf(view: View): any
	local owner = view.info.owner
	if owner == 0 then
		-- clones and players alike; the server goes by the same distances
		local foe: any = Units.nearestFoe(view.x, view.z, 45, false)
		local best = if foe then math.sqrt((foe.x - view.x) ^ 2 + (foe.z - view.z) ^ 2) else 45
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local human = character and character:FindFirstChildOfClass("Humanoid")
			if root and human and human.Health > 0 then
				local at = root.Position
				local far = math.sqrt((at.X - view.x) ^ 2 + (at.Z - view.z) ^ 2)
					+ (if view.raised then -8 else 4) -- a raised weapon is meant for a player
				if far < best then
					foe, best = { x = at.X, z = at.Z, info = { scale = 1 } }, far
				end
			end
		end
		return foe
	end
	local leader = Players:GetPlayerByUserId(owner)
	local id = leader and leader:GetAttribute("Rival") :: number?
	local foe: any = Units.nearestFoe(view.x, view.z, 45, true, id)
	local rival = id and Players:GetPlayerByUserId(id)
	local root = rival
		and rival.Character
		and rival.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		local function far(x: number, z: number): number
			return math.sqrt((x - view.x) ^ 2 + (z - view.z) ^ 2)
		end
		local at = root.Position
		if far(at.X, at.Z) < math.min(45, if foe then far(foe.x, foe.z) else 45) then
			return { x = at.X, z = at.Z, info = { scale = 1 } }
		end
	end
	return foe
end

local function moved(packed: buffer)
	for _, each in Wire.unpack(packed) do
		local view = views[each.id]
		if view then
			view.toX, view.toZ = each.x, each.z
			view.aboard = each.anim == 2
			if each.hits ~= view.hits % 16 then
				view.hits = each.hits
				view.swing = 1
				local foe = foeOf(view)
				if foe then
					view.angle = math.atan2(-(foe.x - view.x), -(foe.z - view.z))
					strike(view, foe)
					if view.info.kind == "Archer" then
						shoot(view, foe)
						Sounds.play("Arrow", Ground.point(view.x, view.z, 3), 0.12)
					else
						Sounds.play("Hit", Ground.point(view.x, view.z, 3), 0.09)
					end
				end
			end
			if math.abs(each.hp - view.hp) > 0.001 then
				if each.hp < view.hp then
					view.flash = 1
				end
				view.hp = each.hp
				setBar(view)
			end
		end
	end
end

-- Whoever is beaten flies off the way of the last blow and turns into a glowing shape on the way, with
-- strokes of light round it; then only a cloud of sparkles is left.
type Fallen = {
	root: BasePart,
	model: Model,
	from: CFrame,
	way: Vector3,
	axis: Vector3,
	at: number,
	floor: number,
	color: Color3,
	size: number,
	swirled: boolean?,
}
local fallen: { Fallen } = {}
local FALL = 0.6
local function fall(view: View, color: Color3): boolean
	local root, model = view.root, view.model
	if not root or not model or not model.Parent or view.beast or #fallen >= 10 then
		return false
	end
	model.Parent = Vfx.folder -- no longer one of the units: nobody aims at it
	local glow = Instance.new("Highlight")
	glow.FillColor, glow.OutlineColor = color, Color3.new(1, 1, 1)
	glow.FillTransparency, glow.OutlineTransparency = 1, 1
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	glow.Parent = model
	TweenService
		:Create(glow, TweenInfo.new(0.22), { FillTransparency = 0, OutlineTransparency = 0.2 })
		:Play()
	local now = os.clock()
	local way = if view.push and now - (view.pushAt or 0) < 1.2
		then view.push
		else CFrame.Angles(0, view.angle, 0).LookVector * -9
	table.insert(fallen, {
		root = root,
		model = model,
		from = root.CFrame,
		way = way + Vector3.yAxis * 24,
		axis = Vector3.new(0, 1, 0):Cross(way + Vector3.new(0.01, 0, 0)).Unit,
		at = now,
		floor = Ground.at(view.x, view.z) + 1,
		color = color,
		size = view.info.scale,
	})
	return true
end

local function stepFallen()
	local now = os.clock()
	for index = #fallen, 1, -1 do
		local each = fallen[index]
		local t = now - each.at
		if t > FALL or not each.model.Parent then
			table.remove(fallen, index)
			Vfx.sparkles(each.root.Position, each.color, 34, each.size)
			each.model:Destroy()
			continue
		end
		local spot = each.from.Position + each.way * t - Vector3.yAxis * 45 * t * t
		if spot.Y < each.floor then
			spot = Vector3.new(spot.X, each.floor, spot.Z)
		end
		if not each.swirled and t > 0.2 then
			each.swirled = true
			for _ = 1, if #fallen > 3 then 1 else 2 do
				Vfx.swirl(spot, 3.2 * each.size, each.color, 0.4, 7)
			end
		end
		each.root.CFrame = CFrame.new(spot)
			* CFrame.fromAxisAngle(each.axis, math.min(t * 7, 5.2))
			* each.from.Rotation
	end
end

local function gone(id: number, why: string)
	local view = views[id]
	if not view then
		return
	end
	views[id] = nil
	local color = if view.info.owner == 0
		then Color3.fromRGB(96, 255, 236)
		else Color3.fromRGB(190, 214, 255)
	local at = Ground.point(view.x, view.z, 3 + Units.heightOf(view))
	if view.bar then
		if why == "ko" then
			Bars.burst(view.bar, at + Vector3.yAxis * 2)
		end
		view.bar.gui:Destroy()
	end
	if why == "ko" then
		Sounds.play("KnockedOut", at, 0.05)
		if fall(view, color) then
			return
		end
		Vfx.sparkles(at, color, if view.info.boss then 120 else 24, view.info.scale)
	end
	if why ~= "swap" and (why ~= "ko" or view.info.boss) then
		puff(at, color, if view.info.boss then 30 else 7, 1.5 * view.info.scale)
	end
	if view.model then
		view.model:Destroy()
	end
end

-- Clones at sea ride on the boat as this screen sees it, so they never slide on its deck.
local function ride(dt: number)
	local crews: { [number]: { View } } = {}
	for _, view in views do
		if view.aboard then
			local crew = crews[view.info.owner] or {}
			crews[view.info.owner] = crew
			table.insert(crew, view)
		else
			view.deck = nil
		end
	end
	if not next(crews) then
		return
	end
	for _, boat in CollectionService:GetTagged("Boat") do
		local deck = (boat :: Model).PrimaryPart
		local crew = crews[boat:GetAttribute("Owner") :: number]
		if deck and crew then
			table.sort(crew, function(a, b)
				return a.info.id < b.info.id
			end)
			local look = deck.CFrame.LookVector
			for index, view in crew do
				local spot = Rules.deckSpot(index)
				local from = view.deck
				if not from then -- hops aboard from where it stood
					from = deck.CFrame:PointToObjectSpace(Ground.point(view.x, view.z))
					if (from :: Vector3).Magnitude > 60 then
						from = spot
					end
				end
				view.deck = (from :: Vector3):Lerp(spot, math.min(1, dt * 6))
				local at = deck.CFrame * (view.deck :: Vector3)
				view.x, view.z, view.toX, view.toZ = at.X, at.Z, at.X, at.Z
				view.angle = math.atan2(-look.X, -look.Z)
				view.height = at.Y
			end
		end
	end
end

-- The guards at these spots stop for a blink, so a heavy hit feels heavy. Bosses do not.
function Units.freeze(hits: { any })
	local now = os.clock()
	for _, view in views do
		if view.info.owner == 0 and not view.beast and now > (view.still or 0) + 0.25 then
			for _, hit in hits do
				if math.abs(hit.x - view.x) < 5 and math.abs(hit.z - view.z) < 5 then
					view.still, view.flash = now + 0.08, 1
					break
				end
			end
		end
	end
end

-- Those who were hit blink red, a few at a time; `throw`: they stop for a blink and then fly.
local BLINKS = 4
local HIT = Color3.fromRGB(255, 44, 52)
function Units.struck(hits: { any }, throw: boolean)
	local now, blinks = os.clock(), 0
	for _, hit in hits do
		local view = hit.id and views[hit.id]
		if not view then
			continue
		end
		if view.model and view.model.Parent and not view.beast and blinks < BLINKS then
			blinks += 1
			Vfx.blink(view.model, HIT, 0.2)
		end
		if throw and not view.info.boss then
			view.still, view.flash = now + 0.09, 1
			view.hop = { from = now + 0.09, height = 4.5 }
		else -- a plain one: only just long enough to be felt
			view.still, view.flash = math.max(view.still or 0, now + 0.035), 1
		end
	end
end

local function step(dt: number)
	ride(dt)
	stepFallen()
	local parts, frames, made = {}, {}, 0
	local camera = workspace.CurrentCamera
	local eye = camera.CFrame.Position
	for _, view in views do
		local pass = dt
		if view.still and os.clock() < view.still then -- hit hard: stands frozen for a blink
			pass = 0
			view.struck += dt
		elseif
			os.clock() < slowTill
			and view.info.owner == 0
			and math.abs(view.x - slowAt.X) < slowReach
			and math.abs(view.z - slowAt.Z) < slowReach
		then
			pass = dt * 0.2
			view.struck += dt * 0.8
		end
		local dx, dz = view.toX - view.x, view.toZ - view.z
		local far = math.sqrt(dx * dx + dz * dz)
		local blend = if far > 30 then 1 else math.min(1, pass * 11)
		local way = view.way
		if way and os.clock() > way.from then
			local share = math.min(1, (os.clock() - way.from) / way.seconds)
			local spot = way.at:Lerp(way.to, share)
			dx, dz = spot.X - view.x, spot.Y - view.z
			far, blend = math.sqrt(dx * dx + dz * dz), 1
			if os.clock() > way.from + way.seconds + 0.4 then -- the server has caught up by now
				view.way = nil
			end
		end
		view.x += dx * blend
		view.z += dz * blend
		if
			not view.model
			and made < 5 -- a few a frame
			and (Vector3.new(view.x, eye.Y, view.z) - eye).Magnitude < VIEW_DISTANCE
		then
			dress(view)
			setBar(view)
			made += if view.model then 1 else 0
		end
		local root, model = view.root, view.model
		if model and (root or view.beast) then
			local near = (Vector3.new(view.x, eye.Y, view.z) - eye).Magnitude < VIEW_DISTANCE
				and not (Units.hideClones and view.info.owner ~= 0)
			if near ~= (model.Parent == folder) then
				model.Parent = if near then folder else nil
			end
			if near then
				local pace = if pass > 0 then far * blend / pass else 0
				view.pace += (math.min(pace, 40) - view.pace) * math.min(1, pass * 8)
				if view.pace > 2 and view.swing < 0.3 and not view.way then
					local want = math.atan2(-dx, -dz)
					local turn = (want - view.angle + math.pi) % (math.pi * 2) - math.pi
					view.angle += turn * math.min(1, pass * 10)
				elseif view.info.working then
					view.angle = (view.info.turn or 0) - math.pi / 2
				end
				view.phase += pass * math.max(view.pace * 0.62, if view.info.working then 7 else 0)
				view.swing = math.max(0, view.swing - pass * 3.4)
				view.flash = math.max(0, view.flash - pass * 6)
				if
					view.info.boss
					and (Vector3.new(view.x, eye.Y, view.z) - eye).Magnitude < 130
				then
					Bars.boss(view.info.beast or "Boss", view.hp)
				end
				if view.beast then
					Beasts.pose(
						view.beast,
						CFrame.new(Ground.point(view.x, view.z)) * CFrame.Angles(0, view.angle, 0),
						pass,
						view.swing,
						view.flash,
						parts,
						frames
					)
					local hero = Players.LocalPlayer.Character
					local body = hero and hero:FindFirstChild("HumanoidRootPart") :: BasePart?
					Beasts.clear(view.beast, eye, body and body.Position, pass)
					continue
				end
				local scale = view.info.scale
				local stride = math.min(1, view.pace / 14) * 0.85
				local bob = math.abs(math.sin(view.phase)) * 0.25 * stride
				local high = Units.heightOf(view)
				local shove = Vector3.zero -- gives way to the side it is hit from
				local jolt = 0
				if view.push and os.clock() - (view.pushAt or 0) < 0.35 then
					shove = view.push.Unit * view.flash * 0.9
				else
					jolt = view.flash * 0.5 -- thrown back when hit
				end
				-- up there it lies on its back and turns slowly
				local tilt = CFrame.Angles(
					math.min(high / 5, 1) * 1.25,
					math.min(high / 5, 1) * math.sin(view.phase + os.clock() * 2) * 0.5,
					0
				)
				local pose = posed(view) or STILL
				local up, lean = pose.up or 0, pose.lean or 0
				table.insert(parts, root :: BasePart)
				local body = view.body
				if body then
					local floor = if view.deck and view.height
						then view.height
						else Ground.at(view.x, view.z)
					local spot = Vector3.new(
						view.x,
						floor + up * scale + lifted(view) + hopped(view) + high,
						view.z
					) + shove
					table.insert(
						frames,
						Bodies.pose(
							body,
							CFrame.new(spot)
								* CFrame.Angles(0, view.angle, 0)
								* tilt
								* CFrame.new(0, 0, jolt - (pose.step or 0) * scale),
							view.phase,
							view.pace / 14,
							pose,
							view.info.working,
							view.flash
						)
					)
					continue
				end
				table.insert(
					frames,
					CFrame.new(
						view.x,
						(
							if view.deck and view.height
								then view.height
								else Ground.at(view.x, view.z)
						)
							+ (3 + bob + up) * scale
							+ lifted(view)
							+ hopped(view)
							+ high,
						view.z
					)
						* CFrame.Angles(0, view.angle, 0)
						* tilt
						* CFrame.new(0, 0, jolt - (pose.step or 0) * scale)
				)
				local joints = view.joints
				local walking = math.sin(view.phase) * stride
				local breath = math.sin(os.clock() * 2.2 + view.phase) * 0.05
				local right = walking + breath + (pose.right or 0)
				local left = -walking + breath + (pose.left or 0)
				if view.info.working then
					right = 1.3 + math.sin(view.phase) * 0.9
					lean = math.sin(view.phase) * -0.12
				elseif pose == STILL and view.info.kind == "Tank" then
					left = 0.9
				end
				lean += stride * 0.12 - view.flash * 0.45
				local function turn(name: string, to: CFrame)
					local joint = joints[name]
					if joint then
						joint.Transform = to
					end
				end
				-- a joint of this rig turns forward round its own Z, the left ones the other way round
				turn(
					"Right Shoulder",
					CFrame.Angles(0, pose.rightOut or 0, 0) * CFrame.Angles(0, 0, right)
				)
				turn(
					"Left Shoulder",
					CFrame.Angles(0, pose.leftOut or 0, 0) * CFrame.Angles(0, 0, -left)
				)
				local twist = (pose.twist or 0) + walking * 0.12
				turn("RootJoint", CFrame.Angles(lean, 0, 0) * CFrame.Angles(0, 0, twist))
				turn("Neck", CFrame.Angles(-lean * 0.6, 0, -twist * 0.8)) -- eyes on the enemy
				local legs = pose.legs or 0
				turn("Right Hip", CFrame.Angles(0, 0, -walking + legs + lean * 0.8))
				turn("Left Hip", CFrame.Angles(0, 0, -walking + legs - lean * 0.8))
			end
		end
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

function Units.start()
	Wire.get("Units").OnClientEvent:Connect(add)
	Wire.get("Gone").OnClientEvent:Connect(gone)
	Wire.get("Move").OnClientEvent:Connect(moved)
	RunService.PreSimulation:Connect(step)
	Players.PlayerRemoving:Connect(function(player)
		local model = templates[player.UserId]
		if typeof(model) == "Instance" then
			model:Destroy()
		end
		templates[player.UserId] = nil :: any
	end)
end

return Units
