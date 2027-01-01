-- Real fights in Play, to check what scripts/fights.luau foretells: a scripted player with the strength the path wants for a
-- level walks up, charges, hits and dodges nothing. ROWS: level, fighters, whether it should win, and true for one whom nothing
-- hurts, as if they dodged everything. About a minute for each part:
--   node scripts/steps.js play "wait 4000" "bot scripts/trial.luau 150" stop
local ROWS = { { 1, 0, false, true }, { 1, 2, true }, { 2, 99, true }, { 5, 15, false, true }, { 5, 99, true, true } }
local MOST = 75 -- seconds for a fight; one that has not ended by then is not won
local player = game.Players.LocalPlayer
local remotes = game.ReplicatedStorage.Remotes
local act, fx = remotes.Act, remotes.Fx
local log, seen, said = {}, {}, ""
local function note(line) table.insert(log, line) workspace:SetAttribute("BotLog", table.concat(log, "\n")) end
local Wire, foes = require(game.ReplicatedStorage.Shared.Wire), {}
remotes.Units.OnClientEvent:Connect(function(list) for _, info in list do if info.owner == 0 then foes[info.id] = Vector3.new(info.x, 0, info.z) end end end)
remotes.Gone.OnClientEvent:Connect(function(id) foes[id] = nil end)
remotes.Move.OnClientEvent:Connect(function(packed) for _, each in Wire.unpack(packed) do if foes[each.id] then foes[each.id] = Vector3.new(each.x, 0, each.z) end end end)
fx.OnClientEvent:Connect(function(name, data) seen[name] = (seen[name] or 0) + 1 if name == "Say" and string.find(tostring(data), "heal") then said = data end end)
local function test(line) act:FireServer("Test", line) end
local controls = player.PlayerScripts:FindFirstChild("PlayerModule")
if controls then require(controls):GetControls():Disable() end
act:FireServer("Ready")
task.spawn(function()
	local ok, why = pcall(function()
		for _, row in ROWS do
			if row[1] < 5 and row[4] then MOST = 45 else MOST = 75 end
			repeat task.wait(0.2) until player.Character and player.Character:FindFirstChild("Humanoid") and player.Character.Humanoid.Health > 0
			test("reset") test(`ready {row[1]} {row[2]}`) task.wait(0.6)
			test(if row[1] == 5 then "boss kaboom" else `go {row[1]}`) task.wait(2.5)
			if row[4] then test("god") end act:FireServer("Hand", "weapon") act:FireServer("Order", "charge")
			seen, said = {}, ""
			local camp, far = nil, 1e9
			for _, each in workspace.Map.Camps:GetChildren() do
				local d = (each:GetAttribute("At").Position - player.Character.HumanoidRootPart.Position).Magnitude
				if d < far then camp, far = each, d end
			end
			local from, human = os.clock(), player.Character.Humanoid
			human.Health = human.MaxHealth
			repeat
				local root = player.Character:FindFirstChild("HumanoidRootPart")
				if root then
					local goal, least = camp:GetAttribute("At").Position, 60
					for _, at in foes do
						local d = ((at - root.Position) * Vector3.new(1, 0, 1)).Magnitude
						if d < least then goal, least = Vector3.new(at.X, root.Position.Y, at.Z), d end
					end
					human:MoveTo(goal)
					local way = (goal - root.Position) * Vector3.new(1, 0, 1)
					act:FireServer("Swing", way) act:FireServer("Move", 1, way, goal) act:FireServer("Move", 2, way, goal)
				end
				task.wait(0.22)
			until seen.Cleared or human.Health <= 0 or os.clock() - from > MOST
			local won = seen.Cleared ~= nil
			note(string.format("%s level %d with %s: %s after %.0f s, %d guards beaten%s", if won == row[3] then "ok " else "BAD", row[1], if row[2] == 99 then "the army of the path" else row[2] .. " clones", if won then "won" elseif human.Health <= 0 then "died" else "not won", os.clock() - from, seen.Kill or 0, if said ~= "" then `, told: "{said}"` else ""))
			if human.Health <= 0 then task.wait(5) end
		end
	end)
	if not ok then note("ERROR " .. tostring(why)) end
	note("end")
end)
return "trial started"
