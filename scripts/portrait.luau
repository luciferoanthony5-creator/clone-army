-- Clean close pictures of a class: no buttons, the camera beside the player (attribute Side of workspace, in studs:
-- where it stands, seen from the player). Away again: workspace.Portrait:Destroy()
local old = workspace:FindFirstChild("Portrait") if old then old:Destroy() end
local mark = Instance.new("Folder") mark.Name = "Portrait" mark.Parent = workspace
local player, camera, link = game.Players.LocalPlayer, workspace.CurrentCamera, nil
local hidden = {}
for _, gui in player.PlayerGui:GetDescendants() do if (gui:IsA("ScreenGui") or gui:IsA("BillboardGui")) and gui.Enabled then gui.Enabled = false table.insert(hidden, gui) end end
link = game:GetService("RunService").RenderStepped:Connect(function()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not mark.Parent or not root then link:Disconnect() for _, gui in hidden do gui.Enabled = true end return end
	camera.CFrame = CFrame.lookAt(root.CFrame * (workspace:GetAttribute("Side") or Vector3.new(-7, 1.5, -7)), root.Position)
end)
return "portrait"
