-- Fights the three beast bosses with the army a player usually has by then: plain and golden clones,
-- upgrades half way (about 80 s). In a test version, in Play mode:
--   node scripts/steps.js "client @scripts/bosses.luau" "wait 85000" "client return workspace:GetAttribute('BotLog')"
local player = game.Players.LocalPlayer
local act, fx = game.ReplicatedStorage.Remotes.Act, game.ReplicatedStorage.Remotes.Fx
local log, seen = {}, {}
local function note(line) table.insert(log, line) workspace:SetAttribute("BotLog", table.concat(log, "\n")) end
fx.OnClientEvent:Connect(function(name, data) seen[name] = (seen[name] or 0) + 1 if name == "Kill" and data.boss then seen.Boss = (seen.Boss or 0) + 1 end end)
local function test(line) act:FireServer("Test", line) end
act:FireServer("Ready")
task.spawn(function()
	test("give all") task.wait(1) test("god") test("style sword") test("upgrades 5")
	for _, boss in { "kaboom", "gloop", "rex" } do
		seen = {}
		test("army " .. (if boss == "kaboom" then "normal" else "golden")) task.wait(0.3) test("boss " .. boss) task.wait(2.5)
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
		until (seen.Boss or 0) > 0 or os.clock() - from > 22
		note(string.format("%s: %s after %.0f s, %d big moves, %d guards beaten, hurt %d times", boss, if (seen.Boss or 0) > 0 then "BEATEN" else "still standing", os.clock() - from, seen.Beast or 0, seen.Kill or 0, seen.Hurt or 0))
	end
	note("end")
end)
return "bosses started"
