-- Shows finishing moves one after the other, to be filmed (4 s each). In Play mode, near a camp:
--   node scripts/steps.js "test give all" "test nowait" "test go 3" "wait 3000" "record ults 33 @scripts/ults.luau"
local act = game.ReplicatedStorage.Remotes.Act
local root = game.Players.LocalPlayer.Character.HumanoidRootPart
local home = root.CFrame
task.spawn(function()
	for _, name in string.split(workspace:GetAttribute("Ults") or "SkyCut,GiantYou,StarFall,BubblePop,CandyCrash,ThunderDrum,CloneWave,BlackSun", ",") do
		act:FireServer("Test", "refill")
		act:FireServer("Test", "ult " .. name)
		root.CFrame = home
		task.wait(0.3)
		act:FireServer("Ult", home.LookVector)
		task.wait(3.7)
	end
end)
