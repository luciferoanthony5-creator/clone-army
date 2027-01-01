-- A photo booth in the sky for the store pictures: copies of the player's own avatar, posed, before a plain wall.
-- Play mode: steps.js "client @art/booth.luau", then a shot for every pose and wall; art/booth_cut.py cuts them out. Attributes of workspace: Pose (name), Wall (1 white, 0 black).
local player, RunService = game.Players.LocalPlayer, game:GetService("RunService")
local old = workspace:FindFirstChild("Booth") if old then old:Destroy() end
local booth = Instance.new("Folder") booth.Name = "Booth" booth.Parent = workspace
local models = game.ReplicatedStorage.PeopleModels
local A, rad = CFrame.Angles, math.rad
local function D(x, y, z) return A(rad(x), rad(y), rad(z)) end
local CENTRE = CFrame.new(0, 4000, 0)
-- child, parent, joint
local BONES = { { "UpperTorso", "LowerTorso", "Waist" }, { "Head", "UpperTorso", "Neck" } }
for _, s in { "Right", "Left" } do
	for _, b in { { "UpperArm", "UpperTorso", "Shoulder" }, { "LowerArm", s .. "UpperArm", "Elbow" }, { "Hand", s .. "LowerArm", "Wrist" }, { "UpperLeg", "LowerTorso", "Hip" }, { "LowerLeg", s .. "UpperLeg", "Knee" }, { "Foot", s .. "LowerLeg", "Ankle" } } do
		table.insert(BONES, { s .. b[1], b[2], s .. b[3] })
	end
end
-- turns of the joints; hold: weapon, hand, size, turn; cam: where it stands from the middle, where it looks, view angle
local SWORD = { "long_sword", "RightHand", 0.8, D(-90, 0, 0) }
local POSES = { -- a raised right arm goes out to the side with less than zero round Z, the left one with more
	hero = { LowerTorso = D(0, -14, 0), Waist = D(4, 4, 0), Neck = D(4, 6, 4), RightShoulder = D(0, 0, -48) * D(138, 0, 0), RightElbow = D(26, 0, 0), RightWrist = D(-72, 0, 0),
		LeftShoulder = D(0, 0, -20) * D(-22, 0, 0), LeftElbow = D(70, 0, 0), LeftHip = D(10, 0, -7), RightHip = D(-4, 0, 7), hold = SWORD, tilt = 24, cam = { Vector3.new(0.9, -0.8, -14), Vector3.new(0.9, 1.5, 0), 26 } },
	rush = { LowerTorso = D(0, -14, 0), Waist = D(-8, 8, 0), Neck = D(10, 0, 0), RightShoulder = D(0, 0, -40) * D(136, 0, 0), RightElbow = D(28, 0, 0), RightWrist = D(-72, 0, 0), LeftShoulder = D(-40, 0, -14), LeftElbow = D(80, 0, 0),
		RightHip = D(-32, 0, 4), RightKnee = D(-38, 0, 0), LeftHip = D(58, 0, -4), LeftKnee = D(-54, 0, 0), hold = SWORD, tilt = 18, cam = { Vector3.new(0.5, 1, -17), Vector3.new(0.5, 1.2, 0), 30 } },
	yay = { LowerTorso = D(0, 10, 0), Waist = D(6, 0, 0), Neck = D(10, 0, 3), RightShoulder = D(0, 0, -34) * D(172, 0, 0), RightElbow = D(12, 0, 0), LeftShoulder = D(0, 0, 34) * D(172, 0, 0), LeftElbow = D(12, 0, 0), LeftHip = D(0, 0, -8), RightHip = D(0, 0, 8), cam = { Vector3.new(0.5, 1, -17), Vector3.new(0, 1.2, 0), 30 } },
	hammer = { LowerTorso = D(0, 12, 0), Waist = D(-4, -6, 0), Neck = D(8, 0, 0), RightShoulder = D(0, 0, -44) * D(136, 0, 0), RightElbow = D(30, 0, 0), RightWrist = D(-74, 0, 0), LeftShoulder = D(0, 0, -16) * D(-16, 0, 0), LeftElbow = D(64, 0, 0), LeftHip = D(24, 0, -6), LeftKnee = D(-22, 0, 0), RightHip = D(-10, 0, 8), hold = { "war_hammer", "RightHand", 0.72, D(-90, 0, 0) }, tilt = 16, cam = { Vector3.new(0.5, 1, -17), Vector3.new(0.5, 1.2, 0), 30 } },
	bow = { LowerTorso = D(0, 12, 0), Neck = D(4, -6, 0), LeftShoulder = D(0, 0, 44) * D(140, 0, 0), LeftElbow = D(20, 0, 0), LeftWrist = D(-70, 0, 0), RightShoulder = D(0, 0, 20) * D(-20, 0, 0), RightElbow = D(70, 0, 0), RightHip = D(0, 0, 8), LeftHip = D(14, 0, -8), LeftKnee = D(-8, 0, 0), hold = { "long_bow", "LeftHand", 0.9, CFrame.identity }, tilt = -12, cam = { Vector3.new(0.5, 1, -17), Vector3.new(-0.5, 1.2, 0), 30 } },
}
-- the copy without its weapon, unfolded from its middle
local character = player.Character
character.Archivable = true
local function make(pose)
	local copy = character:Clone()
	local extras = {}
	for _, each in copy:GetDescendants() do if each:IsA("BasePart") then each.Anchored, each.CanCollide = true, false end end
	local gear = copy:FindFirstChild("Gear") if gear then gear:Destroy() end
	for _, each in copy:GetChildren() do
		if each:IsA("Accessory") then
			local handle = each:FindFirstChild("Handle")
			local weld = handle and handle:FindFirstChild("AccessoryWeld")
			local on = weld and (if weld.Part0 == handle then weld.Part1 else weld.Part0)
			if on then extras[handle] = { on.Name, character[on.Name].CFrame:ToObjectSpace(character:FindFirstChild(each.Name).Handle.CFrame) } end
		end
	end
	for _, each in copy:GetDescendants() do if each:IsA("JointInstance") or each:IsA("LuaSourceContainer") or each:IsA("AnimationConstraint") or each:IsA("BallSocketConstraint") or each:IsA("Animator") or each:IsA("BillboardGui") or each:IsA("ParticleEmitter") or each:IsA("Highlight") then each:Destroy() end end
	copy.Humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	copy.Humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	copy.Humanoid.EvaluateStateMachine = false
	copy.HumanoidRootPart.Transparency = 1
	copy.HumanoidRootPart.CFrame = CENTRE
	copy.LowerTorso.CFrame = CENTRE * CFrame.new(0, -0.6, 0) * (pose.LowerTorso or CFrame.identity)
	for _, b in BONES do
		local part, on, name = copy[b[1]], copy[b[2]], b[3] .. "RigAttachment"
		part.CFrame = on.CFrame * on[name].CFrame * (pose[b[3]] or CFrame.identity) * part[name].CFrame:Inverse()
	end
	for handle, at in extras do handle.CFrame = copy[at[1]].CFrame * at[2] end
	copy.Parent = booth
	if pose.hold then
		local name, hand, size = table.unpack(pose.hold)
		local part = models[name]:Clone()
		part.Size *= size part.Anchored = true
		local grip = copy[hand]:FindFirstChild(if hand == "RightHand" then "RightGripAttachment" else "LeftGripAttachment")
		-- upright in the fist and flat to the camera, whatever the hand does
		local at = copy[hand].CFrame * (grip and grip.Position or Vector3.zero)
		part.CFrame = CFrame.new(at) * A(0, 0, -rad(pose.tilt or 0)) * CFrame.new(part:GetAttribute("Middle") * size)
		part.Parent = booth
	end
	return copy
end
-- nothing but the booth: no buttons, no effects that would tint the wall
for _, gui in player.PlayerGui:GetChildren() do if gui:IsA("ScreenGui") then gui.Enabled = false end end
pcall(function() game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.All, false) end)
local Lighting = game.Lighting
for _, holder in { Lighting, workspace.CurrentCamera } do for _, each in holder:GetChildren() do if each:IsA("PostEffect") then each.Enabled = false elseif each:IsA("Atmosphere") then each:Destroy() end end end
Lighting.FogEnd, Lighting.Brightness, Lighting.ClockTime, Lighting.GeographicLatitude = 1e6, 3.6, 9.6, -28
Lighting.Ambient, Lighting.OutdoorAmbient = Color3.fromRGB(120, 130, 150), Color3.fromRGB(150, 160, 180)
local wall = Instance.new("Part")
wall.Size, wall.Anchored, wall.CanCollide, wall.CastShadow, wall.Material = Vector3.new(400, 400, 1), true, false, false, Enum.Material.SmoothPlastic
wall.Parent = booth
local paper = Instance.new("SurfaceGui") -- its own light, and no glow that eats the edges (Neon does)
paper.Face, paper.LightInfluence, paper.SizingMode, paper.PixelsPerStud = Enum.NormalId.Back, 0, Enum.SurfaceGuiSizingMode.PixelsPerStud, 2
paper.Parent = wall
local sheet = Instance.new("Frame")
sheet.Size, sheet.BorderSizePixel = UDim2.fromScale(1, 1), 0
sheet.Parent = paper
local shown, body, link = nil, nil, nil
workspace:SetAttribute("Pose", "hero") workspace:SetAttribute("Wall", 1)
link = RunService.RenderStepped:Connect(function()
	if not booth.Parent then link:Disconnect() return end
	local name = workspace:GetAttribute("Pose")
	local pose = POSES[name]
	if name ~= shown then
		for _, each in booth:GetChildren() do if each ~= wall then each:Destroy() end end
		shown = name make(pose)
	end
	sheet.BackgroundColor3 = if workspace:GetAttribute("Wall") == 1 then Color3.new(1, 1, 1) else Color3.new(0, 0, 0)
	local camera, at, to = workspace.CurrentCamera, pose.cam[1], pose.cam[2]
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = pose.cam[3]
	-- lying on its side: a standing body then fills the long edge of the picture (art/booth_cut.py turns it back)
	camera.CFrame = CFrame.lookAt(CENTRE.Position + at, CENTRE.Position + to) * A(0, 0, math.pi / 2)
	for _, holder in { Lighting, camera, workspace } do for _, each in holder:GetChildren() do if each:IsA("PostEffect") then each:Destroy() end end end
	wall.CFrame = camera.CFrame * CFrame.new(0, 0, -60)
end)
return "booth"
