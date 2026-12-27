--!strict
-- Input, the guide arrow, and the reactions (sound, shake, numbers) to what the server reports.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Ground = require(ReplicatedStorage.Shared.Ground)
local Paths = require(ReplicatedStorage.Shared.Paths)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Wire = require(ReplicatedStorage.Shared.Wire)
local Hud = require(script.Hud)
local Sounds = require(script.Sounds)
local Units = require(script.Units)

local player = Players.LocalPlayer
local act = Wire.get("Act")
local state: any = nil
local shake = 0
local YELLOW = Color3.fromRGB(255, 215, 70)
local RED = Color3.fromRGB(255, 80, 80)
local GREEN = Color3.fromRGB(110, 235, 120)

local function rootPart(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Swinging --------------------------------------------------------------------------------
local swungAt = 0
local swings: { [Humanoid]: AnimationTrack } = {}

local function swing()
	local root = rootPart()
	local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if
		not root
		or not human
		or human.Health <= 0
		or os.clock() - swungAt < Config.Sword.cooldown
	then
		return
	end
	if state and state.carrying then
		return
	end
	swungAt = os.clock()
	local direction = root.CFrame.LookVector
	local foe = Units.nearestFoe(root.Position.X, root.Position.Z, Config.Sword.range + 5, true)
	if foe then -- turn toward the nearest guard, so it works the same with a thumb or a mouse
		local to = Vector3.new(foe.x - root.Position.X, 0, foe.z - root.Position.Z)
		if to.Magnitude > 0.5 then
			direction = to.Unit
			root.CFrame = CFrame.lookAt(root.Position, root.Position + direction)
		end
	end
	local track = swings[human]
	if not track then
		local animation = Instance.new("Animation")
		animation.AnimationId = if human.RigType == Enum.HumanoidRigType.R15
			then "rbxassetid://522635514"
			else "rbxassetid://129967390"
		local animator = human:WaitForChild("Animator") :: Animator
		track = animator:LoadAnimation(animation)
		track.Priority = Enum.AnimationPriority.Action
		swings[human] = track
	end
	track:Play(0.05, 1, 1.6)
	Sounds.play("Swing")
	act:FireServer("Swing", direction)
end

local held = false
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.B and RunService:IsStudio() then
		(require(script.SoundBoard) :: any)()
	elseif
		input.UserInputType == Enum.UserInputType.MouseButton1
		or input.KeyCode == Enum.KeyCode.ButtonR2
	then
		held = true
	elseif input.KeyCode == Enum.KeyCode.One or input.KeyCode == Enum.KeyCode.DPadLeft then
		Hud.onOrder("follow")
	elseif input.KeyCode == Enum.KeyCode.Two or input.KeyCode == Enum.KeyCode.DPadUp then
		Hud.onOrder("charge")
	elseif input.KeyCode == Enum.KeyCode.Three or input.KeyCode == Enum.KeyCode.DPadRight then
		Hud.onOrder("retreat")
	elseif input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonY then
		Hud.toggle()
	elseif input.KeyCode == Enum.KeyCode.DPadDown then
		Hud.toggleSound()
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if
		input.UserInputType == Enum.UserInputType.MouseButton1
		or input.KeyCode == Enum.KeyCode.ButtonR2
	then
		held = false
	end
end)

Hud.onAttack = swing
Hud.onOrder = function(order)
	act:FireServer("Order", order)
	Sounds.play(if order == "charge" then "Charge" else "Follow", nil, 0.8)
	if order == "charge" then
		shake = math.max(shake, 0.25)
	end
end

-- Guide arrow -----------------------------------------------------------------------------
local marker = Instance.new("Part")
marker.Name = "GuideArrow"
marker.Size = Vector3.new(2.6, 2.6, 2.6)
marker.Color = YELLOW
marker.Material = Enum.Material.Neon
marker.Anchored, marker.CanCollide, marker.CanQuery, marker.CanTouch, marker.CastShadow =
	true, false, false, false, false
local toAttachment = Instance.new("Attachment")
toAttachment.Parent = marker
local beam = Instance.new("Beam")
beam.Width0, beam.Width1 = 1.4, 1.4
beam.Color = ColorSequence.new(YELLOW)
beam.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.8),
	NumberSequenceKeypoint.new(0.25, 0.35),
	NumberSequenceKeypoint.new(1, 0.35),
})
beam.LightEmission = 0.6
beam.FaceCamera = true
beam.Attachment1 = toAttachment
beam.Parent = marker
marker.Parent = workspace

local function goalAt(root: BasePart): Vector3?
	local map = workspace:FindFirstChild("Map")
	if not state or not map then
		return nil
	end
	local home = map:FindFirstChild("Homes") and (map :: any).Homes:FindFirstChild(state.home)
	if state.goal == "machine" then
		local at = home and home:GetAttribute("At") :: CFrame?
		return at and (at * CFrame.new(0, 1, 7)).Position -- the machine's step
	elseif state.goal == "home" then
		local at = home and home:GetAttribute("At") :: CFrame?
		return at and at.Position
	end
	for _, pod in workspace:GetChildren() do -- a pod to grab right here comes first
		local grab = pod.Name == "FrozenPod"
			and pod:FindFirstChild("Grab", true) :: ProximityPrompt?
		if
			grab
			and grab.Enabled
			and ((pod :: Model):GetPivot().Position - root.Position).Magnitude < 70
		then
			return (pod :: Model):GetPivot().Position
		end
	end
	local best, bestFar = nil, math.huge
	for _, camp in (map :: any).Camps:GetChildren() do
		local frame = camp:GetAttribute("At") :: CFrame?
		if not frame then
			continue
		end
		local at = frame.Position
		local far = (at - root.Position).Magnitude
		local status = camp:GetAttribute("State")
		if
			status == "guarded"
			and camp:GetAttribute("Level") == state.goalLevel
			and far < bestFar
		then
			best, bestFar = at, far
		end
	end
	return best
end

local shown: Vector3? = nil -- where the arrow is drawn
local walled: { Paths.Walled } = {}
local function guideTo(root: BasePart): Vector3?
	local target = goalAt(root)
	local map = workspace:FindFirstChild("Map") :: any
	if not target or not map then
		return target
	end
	if #walled < #Config.Homes + #Config.Places then
		table.clear(walled)
		for _, each in map.Homes:GetChildren() do
			local at = each:GetAttribute("At") :: CFrame?
			if at then
				local frame = at * CFrame.Angles(0, math.pi, 0) -- a home's open front is -Z
				table.insert(walled, { frame = frame, radius = Config.HomeSize / 2 })
			end
		end
		for _, each in map.Camps:GetChildren() do
			local at = each:GetAttribute("At") :: CFrame?
			if at then
				local radius = Rules.campRadius(each:GetAttribute("Level") :: number)
				table.insert(walled, { frame = at, radius = radius })
			end
		end
	end
	return Paths.guide(root.Position, target, walled)
end

-- The arrow stays close enough to be seen and stands on the ground.
local ARROW_REACH = 110
local function onGround(root: BasePart, target: Vector3): Vector3
	local way = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z)
	if way.Magnitude > ARROW_REACH then
		target = root.Position + way.Unit * ARROW_REACH
		return Ground.point(target.X, target.Z)
	end
	return Vector3.new(target.X, math.max(target.Y, Ground.at(target.X, target.Z)), target.Z)
end

local function homeDistance(root: BasePart): number
	local map = workspace:FindFirstChild("Map")
	local home = map and state and (map :: any).Homes:FindFirstChild(state.home)
	local at = home and home:GetAttribute("At") :: CFrame?
	return if at then (at.Position - root.Position).Magnitude else 0
end

-- Reactions -------------------------------------------------------------------------------
local FX: { [string]: (any) -> () } = {
	Say = function(line)
		Hud.say(line)
	end,
	No = function(line)
		Hud.say(line, RED)
		Sounds.play("No")
	end,
	Cloned = function(data)
		local map = workspace:FindFirstChild("Map")
		local home = map and (map :: any).Homes:FindFirstChild(data.home)
		local out = home and home:FindFirstChild("Out", true)
		if out then
			Units.puff(out.Position, Color3.fromRGB(120, 235, 255), 12, 1.6)
			Sounds.play("Clone", out.Position)
		end
	end,
	Upgraded = function(name)
		Hud.say((Config.Upgrades :: any)[name].name .. "!", GREEN)
		Sounds.play("Upgraded")
	end,
	Hits = function(hits)
		shake = math.max(shake, 0.18)
		Sounds.play("Hit")
		for _, hit in hits do
			Hud.pop(
				tostring(hit.damage),
				Ground.point(hit.x, hit.z, if hit.big then 12 else 6),
				Color3.new(1, 1, 1)
			)
		end
	end,
	Beast = function(data)
		local me = rootPart()
		local mark = data.marks[1]
		if data.name and me and mark then
			local far = (me.Position - Ground.point(mark.x, mark.z)).Magnitude
			if far < 90 then
				Hud.banner(string.upper(data.name) .. "!", "Run out of the red marks!", RED)
			end
		end
		Units.beastMove(data, function(at)
			local root = rootPart()
			local far = if root then (root.Position - at).Magnitude else math.huge
			shake = math.max(shake, math.clamp(1.6 - far / 80, 0, 1.3))
			Sounds.play("KnockedOut", at)
			Sounds.play("Hit", at)
		end)
	end,
	Kill = function(data)
		Hud.pop("+" .. data.coins, Ground.point(data.x, data.z, 7), YELLOW)
		Sounds.play("Coins", nil, 0.15)
		if data.boss then
			shake = 1.2
		end
	end,
	Hurt = function()
		shake = math.max(shake, 0.3)
		Sounds.play("Hurt", nil, 0.15)
	end,
	Coins = function(value)
		Hud.say("+" .. value .. " coins", YELLOW)
		Sounds.play("Coins")
	end,
	Cleared = function(data)
		Sounds.play("Cleared")
		Hud.banner(
			"CAMP CLEARED!",
			if data.unlocked
				then `{data.unlocked} clones unlocked!  +{data.coins} coins`
				else `+{data.coins} coins. Grab the cage!`,
			YELLOW
		)
	end,
	Grabbed = function(name)
		Sounds.play("Grab")
		shake = math.max(shake, 0.4)
		Hud.banner("RUN HOME!", `You have a {name}`, RED)
	end,
	Dropped = function()
		Sounds.play("Drop")
		Hud.say("You dropped the cage! Grab it again", RED, 4)
	end,
	Opened = function(data)
		local at = Ground.point(data.x, data.z, 4)
		local color = (Config.Mutations :: any)[data.mut].color
		Units.puff(at, Color3.fromRGB(190, 235, 255), 18, 1.6)
		Units.puff(at, color, 18, 2)
		if data.user == player.UserId then
			Sounds.play("Opened")
			shake = math.max(shake, 0.6)
			Hud.banner(
				string.upper(data.name) .. "!",
				if data.coins > 0
					then `No room, so it became {data.coins} coins`
					else "joins your army",
				color
			)
		end
	end,
}

Wire.get("Fx").OnClientEvent:Connect(function(name: string, data: any)
	if FX[name] then
		FX[name](data)
	end
end)

Hud.start()
Units.start()
Wire.get("State").OnClientEvent:Connect(function(now)
	state = now
	Hud.update(now)
end)
task.spawn(function()
	repeat -- the server may still be loading this player's save
		act:FireServer("Ready")
		task.wait(1)
	until state
end)
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, UserInputService.KeyboardEnabled)
end)

local target: Vector3? = nil
-- The way is worked out beside the game, a few milliseconds a frame: the first look at a big map
-- would stop a phone otherwise.
local thinkSince = 0
Paths.breathe = function()
	if os.clock() - thinkSince > 0.004 then
		task.wait()
		thinkSince = os.clock()
	end
end
task.spawn(function()
	while true do
		task.wait(0.25)
		local root = rootPart()
		if root then
			thinkSince = os.clock()
			local seen = guideTo(root)
			target = seen and onGround(root, seen)
			if not target or not shown or (target - shown).Magnitude > 150 then
				shown = target
			end
			Sounds.music(if homeDistance(root) > 75 then "Battle" else "Home")
		end
	end
end)
RunService:BindToRenderStep("CloneArmy", Enum.RenderPriority.Camera.Value + 1, function(dt)
	if held then
		swing()
	end
	local root = rootPart()
	if root then
		beam.Attachment0 = root:FindFirstChild("RootAttachment") :: Attachment?
			or root:FindFirstChildOfClass("Attachment")
	end
	beam.Enabled = target ~= nil and root ~= nil
	local close = target and root and (target - root.Position).Magnitude < 26
	marker.Transparency = if target and not (close and state.goal == "camp") then 0 else 1
	if target and shown then
		shown = shown:Lerp(target, 1 - math.exp(-dt * 7)) -- glides from spot to spot
		marker.CFrame = CFrame.new(
			shown
				+ Vector3.new(
					0,
					(if state and state.goal == "machine" then 5 else 13)
						+ math.sin(os.clock() * 4) * 1.2,
					0
				)
		) * CFrame.Angles(math.rad(45), os.clock() * 2, math.rad(45))
	end
	if shake > 0.01 then
		local camera = workspace.CurrentCamera
		camera.CFrame *= CFrame.new((math.random() - 0.5) * shake, (math.random() - 0.5) * shake, 0)
		shake *= math.max(0, 1 - dt * 9)
	end
end)
