--!strict
-- Draws every unit. Clones are real copies of their owner's avatar (body, clothes, hats, face)
-- on a light R6 rig that only exists on this client; the server sends positions, health and
-- attack counts. Legs and arms are swung by code, so a hundred units need no Animators.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Ground = require(ReplicatedStorage.Shared.Ground)
local Wire = require(ReplicatedStorage.Shared.Wire)
local Beasts = require(script.Parent.Beasts)
local Sounds = require(script.Parent.Sounds)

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
	bar: Frame?,
	flash: number,
	beast: Beasts.Beast?,
	lift: { from: number, till: number, height: number }?, -- floating during a finishing move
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

local function arm(model: Model, kind: string, working: boolean)
	local right, left = bodyPart(model, "Right Arm"), bodyPart(model, "Left Arm")
	if not right or not left then
		return
	end
	local grip = CFrame.new(0, -1.1, 0)
	if working then
		weldTo(right, Vector3.new(0.25, 0.25, 2.6), grip * CFrame.new(0, 0, -0.9), WOOD)
		weldTo(right, Vector3.new(0.7, 1.5, 0.7), grip * CFrame.new(0, 0, -2.1), STEEL)
	elseif kind == "Archer" then
		for side = -1, 1, 2 do
			weldTo(
				left,
				Vector3.new(0.25, 1.9, 0.3),
				grip * CFrame.new(0, side * 0.85, -0.55) * CFrame.Angles(math.rad(side * 24), 0, 0),
				WOOD
			)
		end
		weldTo(
			left,
			Vector3.new(0.06, 3.3, 0.06),
			grip * CFrame.new(0, 0, -0.05),
			Color3.new(1, 1, 1)
		)
	elseif kind == "Tank" then
		weldTo(
			left,
			Vector3.new(0.4, 3.6, 2.8),
			CFrame.new(-0.7, -0.4, -0.3),
			STEEL,
			Enum.Material.Metal
		)
		weldTo(
			left,
			Vector3.new(0.5, 1.2, 1.2),
			CFrame.new(-0.75, -0.4, -0.3) * CFrame.Angles(math.rad(45), 0, 0),
			GOLD
		)
		weldTo(right, Vector3.new(0.3, 0.3, 2), grip * CFrame.new(0, 0, -0.8), WOOD)
		weldTo(right, Vector3.new(1, 1, 1), grip * CFrame.new(0, 0, -2), STEEL, Enum.Material.Metal)
	else
		weldTo(right, Vector3.new(0.9, 0.25, 0.25), grip * CFrame.new(0, 0, -0.4), GOLD)
		weldTo(
			right,
			Vector3.new(0.4, 0.14, 2.7),
			grip * CFrame.new(0, 0, -1.8),
			STEEL,
			Enum.Material.Metal
		)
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

local function dress(view: View)
	local info = view.info
	if info.beast then
		if not view.beast then
			view.beast = Beasts.build(info.beast)
			view.model = (view.beast :: Beasts.Beast).model
		end
		return
	end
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
	if info.owner == 0 then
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
	elseif info.mut ~= "Normal" then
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
	arm(model, info.kind, info.working)
	local torso = bodyPart(model, "Torso")
	if torso and (info.mut == "Galaxy" or info.mut == "Lava" or info.mut == "Golden") then
		local sparks = Instance.new("ParticleEmitter")
		sparks.Color = ColorSequence.new((Config.Mutations :: any)[info.mut].color)
		sparks.LightEmission = 0.8
		sparks.Size = NumberSequence.new(0.35, 0)
		sparks.Rate = 7
		sparks.Lifetime = NumberRange.new(0.6, 1.1)
		sparks.Speed = NumberRange.new(1, 2)
		sparks.Parent = torso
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

local function setBar(view: View)
	local model = view.model
	local head = model and bodyPart(model, "Head")
	if not head then
		return
	end
	if not view.bar then
		if view.hp >= 1 then
			return
		end
		local gui = Instance.new("BillboardGui")
		gui.Size = if view.info.boss then UDim2.fromOffset(240, 16) else UDim2.fromOffset(46, 7)
		gui.StudsOffsetWorldSpace = Vector3.new(0, 1.6 * view.info.scale, 0)
		gui.MaxDistance = 120
		gui.AlwaysOnTop = view.info.boss
		local back = Instance.new("Frame")
		back.Size = UDim2.fromScale(1, 1)
		back.BackgroundColor3 = Color3.fromRGB(24, 24, 32)
		back.BorderSizePixel = 0
		back.Parent = gui
		local fill = Instance.new("Frame")
		fill.BorderSizePixel = 0
		fill.BackgroundColor3 = if view.info.owner == 0
			then Color3.fromRGB(240, 70, 70)
			else Color3.fromRGB(80, 220, 100)
		fill.Parent = back
		gui.Parent = head
		view.bar = fill
	end
	(view.bar :: Frame).Size = UDim2.fromScale(math.clamp(view.hp, 0, 1), 1)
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

-- The guards along a line, for effects on them.
function Units.along(from: Vector3, way: Vector3, long: number, radius: number): { View }
	local found = {}
	for _, view in views do
		if view.info.owner == 0 and view.hp > 0 then
			local ox, oz = view.x - from.X, view.z - from.Z
			local along = math.clamp(ox * way.X + oz * way.Z, 0, long)
			if math.sqrt((ox - way.X * along) ^ 2 + (oz - way.Z * along) ^ 2) < radius then
				table.insert(found, view)
			end
		end
	end
	return found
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

function Units.nearestFoe(x: number, z: number, within: number, mine: boolean): View?
	local best, bestFar = nil, within
	for _, view in views do
		if (view.info.owner == 0) == mine and not view.info.working then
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

-- A beast's big move, as the server sends it. `landed` gets where it hit.
local ROAR = { ["Old Kaboom"] = "Kaboom", ["King Gloop"] = "Gloop", ["Wind-Up Rex"] = "Rex" }
function Units.beastMove(data: any, landed: (Vector3) -> ())
	local view = views[data.id]
	if view and view.beast then
		view.angle = math.atan2(-(data.x - view.x), -(data.z - view.z))
		local at = CFrame.new(Ground.point(view.x, view.z)) * CFrame.Angles(0, view.angle, 0)
		local eye = workspace.CurrentCamera.CFrame.Position
		Sounds.play(ROAR[view.info.beast], at.Position)
		Beasts.act(view.beast, at, data, (eye - at.Position).Magnitude < 130, function()
			landed(at.Position)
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
		}
		views[info.id] = view -- its body is made when it comes near
	end
end

local function moved(packed: buffer)
	for _, each in Wire.unpack(packed) do
		local view = views[each.id]
		if view then
			view.toX, view.toZ = each.x, each.z
			if each.hits ~= view.hits % 16 then
				view.hits = each.hits
				view.swing = 1
				local foe = Units.nearestFoe(view.x, view.z, 45, view.info.owner ~= 0)
				if foe then
					view.angle = math.atan2(-(foe.x - view.x), -(foe.z - view.z))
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

local function gone(id: number, why: string)
	local view = views[id]
	if not view then
		return
	end
	views[id] = nil
	if why ~= "swap" then
		local color = if view.info.owner == 0
			then Color3.fromRGB(150, 110, 190)
			else Color3.new(1, 1, 1)
		puff(
			Ground.point(view.x, view.z, 3),
			color,
			if view.info.boss then 30 else 7,
			1.5 * view.info.scale
		)
	end
	if why == "ko" then
		Sounds.play("KnockedOut", Ground.point(view.x, view.z, 3), 0.05)
	end
	if view.model then
		view.model:Destroy()
	end
end

local function step(dt: number)
	local parts, frames, made = {}, {}, 0
	local camera = workspace.CurrentCamera
	local eye = camera.CFrame.Position
	for _, view in views do
		local dx, dz = view.toX - view.x, view.toZ - view.z
		local far = math.sqrt(dx * dx + dz * dz)
		local blend = if far > 30 then 1 else math.min(1, dt * 11)
		view.x += dx * blend
		view.z += dz * blend
		if
			not view.model
			and made < 5 -- a few a frame
			and (Vector3.new(view.x, eye.Y, view.z) - eye).Magnitude < VIEW_DISTANCE
		then
			dress(view)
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
				local pace = if dt > 0 then far * blend / dt else 0
				view.pace += (math.min(pace, 40) - view.pace) * math.min(1, dt * 8)
				if view.pace > 2 and view.swing < 0.3 then
					local want = math.atan2(-dx, -dz)
					local turn = (want - view.angle + math.pi) % (math.pi * 2) - math.pi
					view.angle += turn * math.min(1, dt * 10)
				elseif view.info.working then
					view.angle = (view.info.turn or 0) - math.pi / 2
				end
				view.phase += dt * math.max(view.pace * 0.62, if view.info.working then 7 else 0)
				view.swing = math.max(0, view.swing - dt * 3.4)
				view.flash = math.max(0, view.flash - dt * 6)
				if view.beast then
					Beasts.pose(
						view.beast,
						CFrame.new(Ground.point(view.x, view.z)) * CFrame.Angles(0, view.angle, 0),
						view.phase * 0.45,
						math.min(1, view.pace / 10),
						view.swing,
						view.flash,
						parts,
						frames
					)
					continue
				end
				local scale = view.info.scale
				local stride = math.min(1, view.pace / 14) * 0.85
				local bob = math.abs(math.sin(view.phase)) * 0.25 * stride
				local squash = view.flash * 0.35 -- jolts back when hit
				table.insert(parts, root :: BasePart)
				table.insert(
					frames,
					CFrame.new(
						Ground.point(
							view.x,
							view.z,
							(3 + bob) * scale + lifted(view) + hopped(view)
						)
					)
						* CFrame.Angles(0, view.angle, 0)
						* CFrame.new(0, 0, squash)
						* CFrame.Angles(squash * 0.6, 0, 0)
				)
				local legs = math.sin(view.phase) * stride
				local joints = view.joints
				local right, left = legs, legs
				if view.info.working then
					right = 1.3 + math.sin(view.phase) * 0.9
				elseif view.info.kind == "Archer" and view.swing > 0 then
					left, right = -1.5, 1.5 - view.swing * 0.5
				elseif view.swing > 0 then
					right = 2.6 * view.swing
				end
				if joints["Right Shoulder"] then
					joints["Right Shoulder"].Transform = CFrame.Angles(0, 0, right)
				end
				if joints["Left Shoulder"] then
					joints["Left Shoulder"].Transform =
						CFrame.Angles(0, 0, if view.info.kind == "Tank" then -0.9 else left)
				end
				if joints["Right Hip"] then
					joints["Right Hip"].Transform = CFrame.Angles(0, 0, -legs)
				end
				if joints["Left Hip"] then
					joints["Left Hip"].Transform = CFrame.Angles(0, 0, -legs)
				end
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
