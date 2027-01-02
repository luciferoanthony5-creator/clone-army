-- Puts the player before the nearest guard, the camera behind, as at the start of a fight. Used by looks.js.
local player = game.Players.LocalPlayer
local root = player.Character.HumanoidRootPart
local best, far
local till = os.clock() + 3
repeat
	best, far = nil, 1e9
	for _, body in workspace.Units:GetChildren() do
		local head = body:IsA("Model") and body.PrimaryPart
		if head and (body:GetAttribute("Folk") or head.Name:find("^troll") or head.Name:find("^golem")) then
			local d = (head.Position - root.Position).Magnitude
			if d < far then best, far = head, d end
		end
	end
	if not best then task.wait(0.1) end
until best or os.clock() > till
if not best then return "no guard" end
local to = (best.Position - root.Position) * Vector3.new(1, 0, 1)
local way = if to.Magnitude > 1 then to.Unit else Vector3.zAxis
local at = best.Position - way * 6.5
root.CFrame = CFrame.lookAlong(Vector3.new(at.X, best.Position.Y + 1.5, at.Z), way)
workspace.CurrentCamera.CFrame = CFrame.lookAt(root.Position - way * 13 + Vector3.yAxis * 6, root.Position + way * 4)
return string.format("%s %.0f away", best.Parent:GetAttribute("Folk") or best.Name, far)
