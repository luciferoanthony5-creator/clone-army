-- Fights the next camp with the army a player usually has by then. In Edit set the attribute
-- DebugBest (1 to 4) on ServerScriptService, press Play, then:
--   node scripts/st.js lua Client scripts/late.luau     and read workspace attribute "BotLog"
local player = game.Players.LocalPlayer
local act = game.ReplicatedStorage.Remotes.Act
local log, started = {}, os.clock()
local function note(line)
	table.insert(log, string.format("%.0fs %s", os.clock() - started, line))
	workspace:SetAttribute("BotLog", table.concat(log, "\n"))
end
game.ReplicatedStorage.Remotes.Fx.OnClientEvent:Connect(function(name, data)
	if name ~= "Hits" and name ~= "Kill" and name ~= "Hurt" then
		note(name .. " " .. (if type(data) == "table" then game.HttpService:JSONEncode(data) else tostring(data)))
	end
end)
task.spawn(function()
	local state
	game.ReplicatedStorage.Remotes.State.OnClientEvent:Connect(function(now) state = now end)
	act:FireServer("Ready") act:FireServer("Hand", "fists") -- the hands start empty
	repeat task.wait() until state
	for level = state.goalLevel, state.goalLevel do
		for _, camp in workspace.Map.Camps:GetChildren() do
			if camp:GetAttribute("Level") == level and camp:GetAttribute("State") == "guarded" then
				local begun = os.clock()
				note(`level {level} start`)
				repeat
					local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
					if root then
						local frame = camp:GetAttribute("At")
						local middle = frame.Position
						if (root.Position - middle).Magnitude > 75 then
							-- a jump this far outruns streaming: hold still until the ground is there
							root.Anchored = true
							player.Character:PivotTo(frame * CFrame.new(0, 5, 56))
							pcall(player.RequestStreamAroundAsync, player, root.Position, 10)
							local ground = require(game.ReplicatedStorage.Shared.Ground)
							local waited = os.clock()
							repeat
								task.wait(0.2)
							until camp:FindFirstChild("Ground") and math.abs(ground.at(root.Position.X, root.Position.Z) - middle.Y) < 12 or os.clock() - waited > 12
							root.Anchored = false
							act:FireServer("Order", "charge")
							task.wait(5) -- gather outside the camp; the army sprints after its leader
						end
						act:FireServer("Order", "charge")
						act:FireServer("Swing", (middle - root.Position) * Vector3.new(1, 0, 1))
					end
					task.wait(0.4)
				until camp:GetAttribute("State") ~= "guarded" or os.clock() - begun > 45
				note(`level {level} {camp:GetAttribute("State")} after {math.floor(os.clock() - begun)}s, {state.goalText}`)
				-- carry the cage home by following the floor arrow, as a new player would
				local arrow = workspace:FindFirstChild("GuideArrow")
				local till, grabbed = os.clock() + 130, false
				while os.clock() < till and not (grabbed and state.goal ~= "home") do
					local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
					local root = human and human.RootPart
					if root and arrow then
						human:MoveTo(Vector3.new(arrow.Position.X, root.Position.Y, arrow.Position.Z))
						for _, each in workspace:GetDescendants() do
							if state.goal ~= "home" and each:IsA("ProximityPrompt") and each.Name == "Grab" and each.Enabled and (each.Parent.Position - root.Position).Magnitude < 11 then
								each:InputHoldBegin() task.wait(0.8) each:InputHoldEnd()
								task.wait(0.3)
								grabbed = state.goal == "home"
							end
						end
						if grabbed and math.random() < 0.2 then note(`carrying at {math.floor(root.Position.X)}, {math.floor(root.Position.Z)}`) end
					end
					task.wait(0.4)
				end
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				note(`stopped at {root and math.floor(root.Position.X)}, {root and math.floor(root.Position.Z)}, goal {state.goal}, arrow at {arrow and arrow.Position}`)
				break
			end
		end
	end
	note("end")
end)
return "late test started"
