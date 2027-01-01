-- An empty field beside home with a camera that stays at the player's side. Used by looks.js.
local player = game.Players.LocalPlayer
local old = workspace:FindFirstChild("Stage") if old then old:Destroy() end
local stage = Instance.new("Folder") stage.Name = "Stage" stage.Parent = workspace
local root = player.Character.HumanoidRootPart
local Ground = require(game.ReplicatedStorage.Shared.Ground)
-- the flattest open spot round here, away from everything that was built
local best, least, home = nil, 1e9, root.Position
for index = 0, 47 do
	local angle, far = index * math.pi / 8, 110 + index // 16 * 30
	local x, z = home.X + math.cos(angle) * far, home.Z + math.sin(angle) * far
	local low, high = 1e9, -1e9
	for step = 0, 8 do local y = Ground.at(x, z + step * 12 - 48) low, high = math.min(low, y), math.max(high, y) end
	if low > 2 and high - low < least then best, least = Vector3.new(x, 0, z), high - low end
end
local at = best + Vector3.new(0, Ground.at(best.X, best.Z - 30) + 3.5, -30)
root.CFrame = CFrame.lookAlong(at, Vector3.zAxis)
local camera = workspace.CurrentCamera
camera.CameraType = Enum.CameraType.Custom
camera.CFrame = CFrame.lookAt(at - Vector3.new(0, -5, 13), at)
-- from the side: the key A runs along the field
local link
link = game:GetService("RunService").PreRender:Connect(function()
	if not stage.Parent then link:Disconnect() return end
	local eye = root.Position + Vector3.new(11, 2.5, 3)
	camera.CFrame = CFrame.lookAt(eye, root.Position + Vector3.new(0, 0.4, 0))
end)
return string.format("stage, %.1f studs uneven", least)
