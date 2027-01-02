-- The loop of the game, played by a script: town, the first camp alone, its egg to the nest, the first soldier, then
-- King Gloop's raid with three soldiers, his egg out. In Play mode (about 15 minutes; the start alone 70 s):
--   node scripts/steps.js play "wait 5000" "bot scripts/loop.luau 1100" stop
local PART = "all" -- or "camp" or "raid" alone, or "guide": a new player who does just what the guide says, to the
-- first raid; says what each step took. "fights": camps 2 to 4, two tries each (about three minutes)
local ROOM, LAST = 1, 1000 -- the room a raid begins in, and the seconds it may take
local player = game.Players.LocalPlayer
local remotes = game.ReplicatedStorage.Remotes
local Wire = require(game.ReplicatedStorage.Shared.Wire)
local Config = require(game.ReplicatedStorage.Shared.Config)
local act = remotes.Act
local log, state, foes, seen, began = {}, nil, {}, {}, os.clock()
local function note(line) table.insert(log, string.format("%.0fs %s", os.clock() - began, line)) workspace:SetAttribute("BotLog", table.concat(log, "\n")) end
remotes.State.OnClientEvent:Connect(function(now) state = now end)
remotes.Units.OnClientEvent:Connect(function(list) for _, u in list do if u.owner == 0 then foes[u.id] = Vector3.new(u.x, 0, u.z) end end end)
remotes.Gone.OnClientEvent:Connect(function(id) foes[id] = nil end)
remotes.Move.OnClientEvent:Connect(function(packed) for _, u in Wire.unpack(packed) do if foes[u.id] then foes[u.id] = Vector3.new(u.x, 0, u.z) end end end)
remotes.Fx.OnClientEvent:Connect(function(name, data)
	seen[name] = (seen[name] or 0) + 1
	if name == "Raid" and data.title == "OUT!" then seen.out = true end
	if name == "Raid" or name == "Opened" or name == "Grabbed" or name == "Dropped" or name == "RaidWon" or name == "Cleared" or name == "No" or name == "Say" then
		note(name .. " " .. (if type(data) == "table" then game.HttpService:JSONEncode(data) else tostring(data)))
	end
end)
local controls = player.PlayerScripts:FindFirstChild("PlayerModule")
if controls then require(controls):GetControls():Disable() end
local function parts() local c = player.Character return c and c:FindFirstChild("HumanoidRootPart"), c and c:FindFirstChildOfClass("Humanoid") end
local function flat(v) return v * Vector3.new(1, 0, 1) end
local last, stuck = "", 0
local function step() -- one look: walks, fights, steals
	local root, human = parts()
	local words = string.gsub(string.gsub(state.goalText, ", %d+ left", ""), "%d+ s$", "") -- each wave once
	if words ~= last then last = words note(`{state.goal}: {last} (health {human and math.floor(human.Health)}, soldiers {#state.clones}, coins {state.coins})`) end
	if not root or human.Health <= 0 then return end
	if state.carrying then seen.carried = seen.carried or os.clock() return root, human end
	for _, egg in workspace:GetChildren() do
		local prompt = egg.Name == "StolenEgg" and egg:FindFirstChild("Grab", true)
		if prompt and prompt.Enabled and (egg:GetPivot().Position - root.Position).Magnitude < 110 then
			stuck = if root.AssemblyLinearVelocity.Magnitude < 2 and (egg:GetPivot().Position - root.Position).Magnitude > 9 then stuck + 1 else 0
			if stuck > 5 then -- behind a tent: round by the open front of the camp
				stuck = 0
				for _, camp in workspace.Map.Camps:GetChildren() do
					local at = camp:GetAttribute("At")
					if at and (at.Position - egg:GetPivot().Position).Magnitude < 40 then
						local side = if at:PointToObjectSpace(root.Position).X > 0 then 1 else -1
						human:MoveTo((at * CFrame.new(side * 42, 0, 0)).Position) task.wait(1.5)
						human:MoveTo((at * CFrame.new(side * 30, 0, 42)).Position) task.wait(2)
						human:MoveTo((at * CFrame.new(0, 0, 42)).Position) task.wait(1.5)
					end
				end
			end
			human:MoveTo(egg:GetPivot().Position)
			if (egg:GetPivot().Position - root.Position).Magnitude < 10 then prompt:InputHoldBegin() task.wait(0.7) prompt:InputHoldEnd() end
			return
		end
	end
	local best, least = nil, if PART == "guide" then 48 else 70
	for _, at in foes do local d = (at - flat(root.Position)).Magnitude if d < least then best, least = at, d end end
	if best then
		stuck = if least > 12 and root.AssemblyLinearVelocity.Magnitude < 2 then stuck + 1 else 0
		if stuck > 5 and math.abs(root.Position.Z) > Config.Deep + 150 then -- in a raid, beside a door: to the middle, then through it
			stuck = 0
			local middle = math.sign(root.Position.Z) * (Config.Deep + 350)
			human:MoveTo(Vector3.new(root.Position.X - 6, root.Position.Y, middle)) task.wait(1.4)
			human:MoveTo(Vector3.new(root.Position.X + 24, root.Position.Y, middle)) task.wait(1.2)
		end
		human:MoveTo(Vector3.new(best.X, root.Position.Y, best.Z))
		if least < 9 then act:FireServer("Swing", (best - flat(root.Position)).Unit) end
		return
	end
	return root, human
end
act:FireServer("Ready")
task.spawn(function()
	local ok, why = pcall(function()
		repeat task.wait() until state
		if PART == "fights" then -- camps 2 to 4 with the gear the guide asks for, two tries each
			for level = 2, 4 do
				for try = 1, 2 do
					act:FireServer("Test", "ready " .. level) task.wait(1) act:FireServer("Hand", "weapon") act:FireServer("Test", "go " .. level) task.wait(1.5)
					local _, body = parts()
					local low, from, cleared, full = math.huge, os.clock(), seen.Cleared or 0, body.MaxHealth
					while os.clock() - from < 50 and (seen.Cleared or 0) == cleared and low > 0 do
						step()
						_, body = parts()
						low = math.min(low, body and body.Health or 0)
						task.wait(0.1)
					end
					note(string.format("camp %d try %d: %s after %.0f s, lowest health %d of %d, soldiers %d", level, try, if (seen.Cleared or 0) > cleared then "WON" elseif low <= 0 then "KNOCKED OUT" else "NO END", os.clock() - from, low, full, #state.clones))
					act:FireServer("Test", "go town") task.wait(if low <= 0 then 6 else 1)
				end
			end
		elseif PART ~= "raid" then
			act:FireServer("Test", "reset") task.wait(1.5)
			act:FireServer("Hand", "fists")
			local root = parts()
			note(`start: {math.floor((flat(root.Position) - Vector3.new(Config.Town.x, 0, Config.Town.z)).Magnitude)} from the middle of the town, {#state.clones} soldiers, {state.coins} coins`)
			local till = os.clock() + 120
			while os.clock() < till and #state.clones == 0 do
				local free, human = step()
				local arrow = workspace:FindFirstChild("GuideArrow")
				if free and arrow then human:MoveTo(arrow.Position) end
				task.wait(0.12)
			end
			if seen.carried then note(string.format("carried for %.0f s", os.clock() - seen.carried)) end
			task.wait(2)
			note(if #state.clones == 1 and seen.Opened then `ok the first soldier: level {state.clones[1].level}, hit {state.clones[1].hit}, health {state.clones[1].hp}; next: {state.goal} {state.goalText}` else "FAILED no soldier")
		end
		if PART == "fights" then
			note("fights done")
		elseif PART == "guide" then
			local till, falls, down = os.clock() + LAST, 0, false
			local Journey = require(game.ReplicatedStorage.Shared.Journey)
			while os.clock() < till and state.goal ~= "none" and not (state.goal == "gate" and not state.carrying) do
				local free, human = step()
				local arrow = workspace:FindFirstChild("GuideArrow")
				local _, body = parts()
				local now = body == nil or body.Health <= 0
				if now and not down then falls += 1 note("knocked out, time " .. falls) end
				down = now
				if state.goal == "shop" and not state.carrying then
					local need = Journey.missing(state.levels, state.best + 1)
					if string.find(state.goalText, "weapon") then act:FireServer("BuyStyle", "Sword") task.wait(0.5) act:FireServer("Style", "Sword") act:FireServer("Hand", "weapon")
					elseif need then act:FireServer("Upgrade", need.upgrade) end
					task.wait(1)
				elseif free and arrow then human:MoveTo(arrow.Position) end
				task.wait(0.12)
			end
			note(`{if state.goal == "gate" then "ok" else "STOPPED"} {state.goal}: {state.goalText}; fell {falls} times, soldiers {#state.clones}, best camp {state.best}`)
		elseif PART ~= "camp" then
			act:FireServer("Test", "ready 4") task.wait(1)
			act:FireServer("Hand", "weapon")
			act:FireServer("Test", "raid " .. ROOM) task.wait(2)
			local till = os.clock() + LAST
			local room = ROOM
			while os.clock() < till and not seen.RaidWon do
				room = tonumber(string.match(state.goalText, "^(%d+)/")) or (if string.find(state.goalText, "^Beat .*!$") then #Config.Raid.rooms + 1 else room)
				if seen.out then -- fell too often: in again at the same room, so that the whole length is measured
					seen.out = nil
					note("knocked out for good in room " .. room .. ", goes on there")
					task.wait(5) act:FireServer("Hand", "weapon") act:FireServer("Test", "raid " .. room) task.wait(3)
				end
				local free, human = step()
				if free then human:MoveTo(free.Position + Vector3.new(60, 0, if math.abs(free.Position.Z % 50) > 1 then math.sign(math.sign(free.Position.Z) * (Config.Deep + 350) - free.Position.Z) * 8 else 0)) end
				task.wait(0.12)
			end
			task.wait(2.5)
			note(if seen.RaidWon then `ok raid won, soldiers {#state.clones}` else "FAILED raid: " .. state.goalText)
		end
	end)
	if not ok then note("FAILED " .. tostring(why)) end
	note("through") workspace:SetAttribute("BotLog", table.concat(log, "\n") .. "\nend")
end)
return "started"
