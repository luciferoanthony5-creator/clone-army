--!strict
-- What the camera does in a fight: small shakes, and a slightly wider view in a dash or a crowd. Nothing else:
-- only finishing moves have a camera of their own (owner, 2026-12-31). It comes on top of the player's own
-- camera and never takes it away. Players who ask for less motion get none of it.
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")

local Eye = {}
Eye.scale = 1 -- the player's own slider
Eye.filming = false
Eye.crowd = 0 -- 0 to 1: how many enemies are round the player

local WIDTH = 70 -- the usual field of view
local shake, wide, wideTill = 0, 0, 0

function Eye.shake(amount: number)
	shake = math.max(shake, amount)
end

-- A little wider for a while.
function Eye.widen(amount: number, seconds: number)
	wide, wideTill = amount, os.clock() + seconds
end

-- Roblox's own camera goes on from wherever it finds itself, so what is added here has to be taken off
-- again before it moves: otherwise the shakes would add up.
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
		shake, wide = 0, 0
	end
	if os.clock() > wideTill then
		wide *= math.max(0, 1 - dt * 8)
	end
	local want = WIDTH + (wide + Eye.crowd * 6) * Eye.scale
	camera.FieldOfView += (want - camera.FieldOfView) * math.min(1, dt * 16)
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
end

function Eye.start()
	RunService:BindToRenderStep("CloneArmyEyeUndo", Enum.RenderPriority.Camera.Value - 1, undo)
	RunService:BindToRenderStep("CloneArmyEye", Enum.RenderPriority.Camera.Value + 2, step)
end

return Eye
