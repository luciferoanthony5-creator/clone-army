-- A scripted player for play tests: buys clones, marches to the goal, fights, grabs the pod and
-- carries it home, using the same remotes and prompts a person does. In Play mode:
--   node scripts/st.js lua Client scripts/bot.luau     then read workspace attribute "BotLog"
local player = game.Players.LocalPlayer
local act = game.ReplicatedStorage.Remotes.Act
local state, log, started = nil, {}, os.clock()
local function note(line)
	table.insert(log, string.format("%.0fs %s", os.clock() - started, line))
	workspace:SetAttribute("BotLog", table.concat(log, "\n"))
end
game.ReplicatedStorage.Remotes.State.OnClientEvent:Connect(function(now) state = now end)
game.ReplicatedStorage.Remotes.Fx.OnClientEvent:Connect(function(name, data)
	if name ~= "Hits" and name ~= "Kill" and name ~= "Hurt" then
		note(name .. " " .. (if type(data) == "table" then game.HttpService:JSONEncode(data) else tostring(data)))
	end
end)
local controls = player.PlayerScripts:FindFirstChild("PlayerModule")
if controls then require(controls):GetControls():Disable() end
act:FireServer("Ready")
task.spawn(function()
	repeat task.wait() until state
	local lastGoal = ""
	while os.clock() - started < 70 do
		task.wait(0.15)
		local character = player.Character
		local human = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not human or not root or human.Health <= 0 then
			if lastGoal ~= "dead" then note("died") lastGoal = "dead" end
			continue
		end
		local home = workspace.Map.Homes[state.home]
		if state.goal .. state.goalText ~= lastGoal then
			lastGoal = state.goal .. state.goalText
			note(`goal: {state.goalText} (coins {state.coins}, clones {#state.clones})`)
		end
		local inside = math.abs(root.Position.X - home:GetPivot().Position.X) < 33 and math.abs(root.Position.Z) < 33
		if state.goal == "machine" and inside then
			act:FireServer("Clone", "Brawler")
			task.wait(0.8)
		elseif state.goal == "home" then
			human:MoveTo(home:GetPivot().Position)
		elseif state.goal == "camp" then
			if inside then -- spend first: army, training, sword, then clones
				for _, name in { "Army", "Training", "Sword", "Work" } do
					local price = state.upgrades[name]
					if price > 0 and state.coins >= price then act:FireServer("Upgrade", name) task.wait(0.3) end
				end
				if state.coins >= state.prices.Brawler and #state.clones < state.army + state.work then
					local kinds = {}
					for kind, price in state.prices do if price > 0 and state.coins >= price then table.insert(kinds, kind) end end
					act:FireServer("Clone", kinds[math.random(#kinds)]) task.wait(0.15)
				end
			end
			local camp, far = nil, math.huge
			for _, each in workspace.Map.Camps:GetChildren() do
				local d = (each:GetPivot().Position - root.Position).Magnitude
				local status = each:GetAttribute("State")
				if (status == "open" and d < 70) then camp, far = each, -1
				elseif status == "guarded" and each:GetAttribute("Level") == state.goalLevel and d < far then camp, far = each, d end
			end
			if camp then
				if state.coins > 1e5 and inside and #state.clones < 30 then continue end -- rich test player: fill up first
				human:MoveTo((if far == -1 then camp.Pod.Position else camp:GetPivot().Position))
				if far == -1 and (camp.Pod.Position - root.Position).Magnitude < 9 then
					for _, prompt in workspace:GetDescendants() do
						if prompt:IsA("ProximityPrompt") and prompt.Name == "Grab" and prompt.Enabled and (prompt.Parent.Position - root.Position).Magnitude < 14 then
							prompt:InputHoldBegin() task.wait(0.8) prompt:InputHoldEnd()
						end
					end
				elseif far < 45 then
					act:FireServer("Order", "charge")
					act:FireServer("Swing", root.CFrame.LookVector)
				end
			end
		end
	end
	note("end")
end)
return "bot started"
