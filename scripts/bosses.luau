-- Fights the beast bosses with a golden army (a plain one needs about 75 s for Old Kaboom),
-- upgrades half way (up to 130 s). In a test version, in Play mode:
--   node scripts/steps.js "client @scripts/bosses.luau" "wait 135000" "client return workspace:GetAttribute('BotLog')"
local player = game.Players.LocalPlayer
local act, fx = game.ReplicatedStorage.Remotes.Act, game.ReplicatedStorage.Remotes.Fx
local log, seen = {}, {}
local function note(line) table.insert(log, line) workspace:SetAttribute("BotLog", table.concat(log, "\n")) end
fx.OnClientEvent:Connect(function(name, data) seen[name] = (seen[name] or 0) + 1 if name == "Kill" and data.boss then seen.Boss = (seen.Boss or 0) + 1 end end)
local function test(line) act:FireServer("Test", line) end
act:FireServer("Ready") act:FireServer("Hand", "fists") -- the hands start empty
task.spawn(function()
	test("give all") task.wait(1) test("god") test("style sword") test("upgrades 5")
	for _, boss in { "kaboom", "gloop", "bonejaw" } do
		seen = {}
		test("army golden") task.wait(0.3) test("boss " .. boss) task.wait(2.5)
		local from, power = os.clock(), 0
		act:FireServer("Order", "charge")
		repeat
			local camp, far = nil, 1e9
			for _, each in workspace.Map.Camps:GetChildren() do
				local d = (each:GetAttribute("At").Position - player.Character.HumanoidRootPart.Position).Magnitude
				if d < far then camp, far = each, d end
			end
			local to = camp:GetAttribute("At").Position
			player.Character.Humanoid:MoveTo(to)
			local way = (to - player.Character.HumanoidRootPart.Position) * Vector3.new(1, 0, 1)
			act:FireServer("Swing", way) act:FireServer("Move", 1, way, to) act:FireServer("Move", 2, way, to) act:FireServer("Ult", way)
			task.wait(0.2)
		until (seen.Boss or 0) > 0 or os.clock() - from > 40
		note(string.format("%s: %s after %.0f s, %d big moves, %d guards beaten, hurt %d times", boss, if (seen.Boss or 0) > 0 then "BEATEN" else "still standing", os.clock() - from, seen.Beast or 0, seen.Kill or 0, seen.Hurt or 0))
	end
	note("end")
end)
return "bosses started"
