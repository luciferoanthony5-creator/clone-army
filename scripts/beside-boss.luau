-- Puts the player before the boss that is near, the camera behind. Used by looks.js.
local root = game.Players.LocalPlayer.Character.HumanoidRootPart
local best, far, till = nil, 1e9, os.clock() + 4
repeat
	for _, body in workspace.Units:GetChildren() do
		if body:IsA("Model") then
			local at, size = body:GetBoundingBox()
			local d = (at.Position - root.Position).Magnitude
			if size.Y > 11 and d < far then best, far = at.Position, d end
		end
	end
	if not best then task.wait(0.1) end
until best or os.clock() > till
if not best then return "no guard" end
local way = ((best - root.Position) * Vector3.new(1, 0, 1)).Unit
local at = best - way * 17
root.CFrame = CFrame.lookAlong(Vector3.new(at.X, root.Position.Y + 2, at.Z), way)
workspace.CurrentCamera.CFrame = CFrame.lookAt(root.Position - way * 14 + Vector3.yAxis * 7, root.Position + way * 5)
return string.format("boss %.0f away", far)
