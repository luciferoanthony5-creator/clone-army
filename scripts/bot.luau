-- A scripted player for play tests: buys clones, marches to the goal, fights, grabs the pod and
-- carries it home, using the same remotes and prompts a person does. In Play mode:
--   node scripts/st.js lua Client scripts/bot.luau     then read workspace attribute "BotLog"
local LAST = 75 -- seconds; 330 plays through the quest, 660 goes on along the journey (compare with scripts/pace.luau)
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
act:FireServer("Ready") act:FireServer("Hand", "fists") -- the hands start empty
task.spawn(function()
	repeat task.wait() until state
	local lastGoal = ""
	local Paths = require(game.ReplicatedStorage.Shared.Paths)
	Paths.breathe = function() if os.clock() % 0.05 < 0.01 then task.wait() end end
	local Journey = require(game.ReplicatedStorage.Shared.Journey)
	local Config, Rules = require(game.ReplicatedStorage.Shared.Config), require(game.ReplicatedStorage.Shared.Rules)
	local walls = {}
	for _, home in workspace.Map.Homes:GetChildren() do table.insert(walls, { frame = home:GetAttribute("At") * CFrame.Angles(0, math.pi, 0), radius = Config.HomeSize / 2 }) end
	for _, camp in workspace.Map.Camps:GetChildren() do table.insert(walls, { frame = camp:GetAttribute("At"), radius = Rules.campRadius(camp:GetAttribute("Level")) }) end
	local strong, out, stuck = "", 0, 0
	while os.clock() - started < LAST do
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
			note(`goal: {state.goalText} (coins {state.coins}, clones {#state.clones}, level {state.level})`)
		end
		local own = home:GetAttribute("At"):PointToObjectSpace(root.Position)
		local inside = math.abs(own.X) < 33 and math.abs(own.Z) < 33
		local stand = home:FindFirstChild("Stand_Sword")
		local now = `sword {stand and stand:FindFirstChild("Text", true).Text:gsub("\n", " ")}, health {human.MaxHealth}`
		if now ~= strong then strong = now note(now) end
		local down = 0
		for _, clone in state.clones do if clone.down then down += 1 end end
		if down ~= out then out = down note(`{down} of {#state.clones} clones knocked out`) end
		local arrow = workspace:FindFirstChild("GuideArrow") -- the way round walls and mountains
		local function follow() if arrow then human:MoveTo(arrow.Position) end end
		local quest = string.find(state.goalText, "Quest") ~= nil
		stuck = if root.AssemblyLinearVelocity.Magnitude < 1 and not inside then stuck + 1 else 0
		if stuck > 0 then human.Jump = true end
		if stuck > 8 then -- pushing against a post of a camp: round by its open front
			stuck = 0
			local best, least = nil, 70
			for _, each in workspace.Map.Camps:GetChildren() do
				local d = (each:GetAttribute("At").Position - root.Position).Magnitude
				if d < least then best, least = each, d end
			end
			local out_ = root.CFrame * CFrame.new(if math.random() < 0.5 then 9 else -9, 0, 9)
			human:MoveTo(out_.Position) task.wait(0.6)
			if best then human:MoveTo((best:GetAttribute("At") * CFrame.new(0, 0, 20)).Position) task.wait(1.6) end
		end
		if state.goal == "machine" and inside then
			act:FireServer("Clone", "Brawler")
			task.wait(0.8)
		elseif state.goal == "work" then
			if inside then act:FireServer("Job", state.hint, "work") else follow() end
			task.wait(0.8)
		elseif state.goal == "swap" then
			if inside then act:FireServer("Job", state.hint, "army") task.wait(0.8) else human:MoveTo(Paths.guide(root.Position, home:GetAttribute("At").Position, walls)) end
		elseif state.goal == "home" then
			if inside then human:MoveTo(home:GetAttribute("At").Position) else follow() end
		elseif state.goal == "egg" then
			local egg = home.Egg
			if (egg:GetPivot().Position - root.Position).Magnitude < 11 then
				local prompt = egg:FindFirstChildWhichIsA("ProximityPrompt", true)
				prompt:InputHoldBegin() task.wait(prompt.HoldDuration + 0.4) prompt:InputHoldEnd() task.wait(2)
			else follow() end
		elseif state.goal == "shop" then
			act:FireServer("BuyStyle", "Sword") act:FireServer("Hand", "weapon") task.wait(0.5)
		elseif state.goal == "camp" or state.goal == "none" then
			if inside then -- spend first: army, training, sword, then clones
				local need = Journey.missing(state.levels, math.min(state.best + 1, 5))
				for _, name in if need then { need.upgrade, need.upgrade } else { "Sword", "Health", "Army", "Training", "Work" } do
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
				local d = (each:GetAttribute("At").Position - root.Position).Magnitude
				local status = each:GetAttribute("State")
				if (status == "open" and d < 70) then camp, far = each, -1
				elseif status == "guarded" and Rules.counts(each:GetAttribute("Beast")) and each:GetAttribute("Level") == (if state.best < 5 and Journey.missing(state.levels, state.best + 1) then math.max(state.best, 1) else state.goalLevel) and d < far then camp, far = each, d end
			end
			if camp then
				if state.coins > 1e5 and inside and #state.clones < 30 then continue end -- rich test player: fill up first
				if far == -1 then human:MoveTo(Paths.guide(root.Position, camp.Pod.Position, walls)) elseif far < 60 then human:MoveTo(camp:GetAttribute("At").Position) else human:MoveTo(Paths.guide(root.Position, camp:GetAttribute("At").Position, walls)) end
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
