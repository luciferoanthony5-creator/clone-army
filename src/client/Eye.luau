--!strict
-- What the camera does in a fight: shakes, a push the way a blow goes, a wider or closer view, and lines
-- of speed at the edges. It comes on top of the player's own camera and never takes it away. A
-- finishing film has the camera for itself. Players who ask for less motion get none of it.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Eye = {}
Eye.scale = 1 -- the player's own slider
Eye.filming = false
Eye.crowd = 0 -- 0 to 1: how many enemies are round the player

local WIDTH = 70 -- the usual field of view
local shake, push, punch, wide = 0, Vector3.zero, 0, 0
local wideTill, slant, slantTo = 0, 0, 0
local slantOn: Vector3? = nil
local lines: { Frame } = {}
local rush = 0

function Eye.shake(amount: number)
	shake = math.max(shake, amount)
end

-- A short push the way the blow goes.
function Eye.kick(way: Vector3, amount: number)
	push = way * amount
end

-- A blink closer.
function Eye.punch(amount: number)
	punch = math.max(punch, amount)
end

-- Wider for a while, with lines of speed.
function Eye.rush(amount: number, seconds: number)
	wide, wideTill, rush = amount, os.clock() + seconds, 1
end

-- In the air the camera leans to the side of the two who fight there; nil ends it.
function Eye.side(foe: Vector3?)
	slantOn = foe or slantOn
	slantTo = if foe then 1 else 0
end

local function makeLines()
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder = "Speed", true, false, -5
	for index = 1, 22 do
		local line = Instance.new("Frame")
		line.BackgroundColor3 = Color3.new(1, 1, 1)
		line.BorderSizePixel = 0
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.BackgroundTransparency = 1
		local thin = Instance.new("UIGradient") -- thin toward the middle of the screen
		thin.Transparency = NumberSequence.new(1, 0)
		thin.Parent = line
		line.Parent = gui
		lines[index] = line
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

local function drawLines(dt: number)
	local shown = rush > 0.02
	rush = if os.clock() < wideTill then 1 else rush * math.max(0, 1 - dt * 9)
	if not shown then
		if lines[1].Visible then
			for _, line in lines do
				line.Visible = false
			end
		end
		return
	end
	local beat = os.clock() * 24 // 1
	for index, line in lines do
		local roll = math.noise(index * 7.3, beat * 0.77) + 0.5
		local angle = (index + roll) / #lines * math.pi * 2
		local far = 0.5 + roll * 0.12
		line.Visible = true
		line.Position = UDim2.fromScale(0.5 + math.cos(angle) * far, 0.5 + math.sin(angle) * far)
		line.Rotation = math.deg(math.atan2(math.sin(angle) * 9, math.cos(angle) * 16))
		line.Size = UDim2.new(0.16 + roll * 0.1, 0, 0, 3)
		line.BackgroundTransparency = 1 - rush * 0.55
	end
end

-- Roblox's own camera goes on from wherever it finds itself, so what is added here has to be taken off
-- again before it moves: otherwise a lean would add up until the camera looks out of the ground.
local clean: CFrame?, left: CFrame? = nil, nil
local function undo()
	local camera = workspace.CurrentCamera
	if clean and camera.CFrame == left then
		camera.CFrame = clean
	end
	clean, left = nil, nil
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	local before = camera.CFrame
	if Eye.filming then -- the film has the camera; only the shakes reach it
		local much = shake * Eye.scale
		if much > 0.01 and not GuiService.ReducedMotionEnabled then
			camera.CFrame *= CFrame.new(
				(math.random() - 0.5) * much,
				(math.random() - 0.5) * much,
				0
			)
		end
		shake *= math.max(0, 1 - dt * 9)
		return
	end
	local still = GuiService.ReducedMotionEnabled
	if still then
		shake, push, punch, wide, rush, slantTo = 0, Vector3.zero, 0, 0, 0, 0
	end
	if os.clock() > wideTill then
		wide *= math.max(0, 1 - dt * 8)
	end
	local want = WIDTH + (wide + Eye.crowd * 6 - punch) * Eye.scale
	camera.FieldOfView += (want - camera.FieldOfView) * math.min(1, dt * 16)
	slant += (slantTo * Eye.scale - slant) * math.min(1, dt * 5)
	if slant > 0.01 and slantOn then
		local at = camera.CFrame
		local eye = at.Position + at.RightVector * 5 * slant
		local look = at.Position + at.LookVector * (slantOn - at.Position).Magnitude
		camera.CFrame = CFrame.lookAt(eye, look:Lerp(slantOn, 0.4 * slant))
	end
	camera.CFrame += push * Eye.scale
	if shake > 0.01 then
		local much = shake * Eye.scale
		camera.CFrame *= CFrame.new((math.random() - 0.5) * much, (math.random() - 0.5) * much, 0) * CFrame.Angles(
			0,
			0,
			(math.random() - 0.5) * much * 0.02
		)
	end
	clean, left = before, camera.CFrame
	shake *= math.max(0, 1 - dt * 9)
	push *= math.max(0, 1 - dt * 13)
	punch *= math.max(0, 1 - dt * 7)
	drawLines(dt)
end

function Eye.start()
	makeLines()
	RunService:BindToRenderStep("CloneArmyEyeUndo", Enum.RenderPriority.Camera.Value - 1, undo)
	RunService:BindToRenderStep("CloneArmyEye", Enum.RenderPriority.Camera.Value + 2, step)
end

return Eye
