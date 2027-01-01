-- The sea: a boat costs coins for each crossing, clones come over only on it, a player can swim. In Play mode, about 60 s;
-- with PART = "swim" the whole swim beside a dock route (about 85 s):
--   node scripts/steps.js play "wait 4000" "bot scripts/sea.luau 120" stop
local PART = "boat" -- or "swim"
local player = game.Players.LocalPlayer
local remotes, shared = game.ReplicatedStorage.Remotes, game.ReplicatedStorage.Shared
local Wire, Config, Rules = require(shared.Wire), require(shared.Config), require(shared.Rules)
local act = remotes.Act
local log, state, passed, failed, mine, at, said = {}, nil, 0, 0, {}, {}, ""
local function note(line) table.insert(log, line) workspace:SetAttribute("BotLog", table.concat(log, "\n")) end
remotes.State.OnClientEvent:Connect(function(now) state = now end)
remotes.Fx.OnClientEvent:Connect(function(name, data) if name == "Say" or name == "No" then said = tostring(data) end end)
remotes.Units.OnClientEvent:Connect(function(list) for _, info in list do if info.owner == player.UserId and not info.working then mine[info.id] = true at[info.id] = Vector3.new(info.x, 0, info.z) end end end)
remotes.Gone.OnClientEvent:Connect(function(id) mine[id] = nil end)
remotes.Move.OnClientEvent:Connect(function(packed) for _, each in Wire.unpack(packed) do if mine[each.id] then at[each.id] = Vector3.new(each.x, 0, each.z) end end end)
local function test(line) act:FireServer("Test", line) end
local function check(what, ok, wait)
	local till, good, more = os.clock() + (wait or 3), nil, nil
	repeat good, more = ok() if not good then task.wait(0.05) end until good or os.clock() > till
	if good then passed += 1 else failed += 1 end
	note(`{if good then "ok" else "FAILED"} {what} {if more == nil then "" else tostring(more)}`)
	return good
end
local function root() return player.Character.HumanoidRootPart end
local function on(land) -- whether all clones are on that side, and how many
	local n, all, wet = 0, 0, 0
	for id in mine do all += 1 if Rules.landOf(at[id].X, at[id].Z) == land then n += 1 end if Rules.gapTo(Config.Sea, at[id].X, at[id].Z) < -10 and not Rules.dry(at[id].X, at[id].Z) then wet += 1 note(`   in the water: {at[id]}, {math.floor(-Rules.gapTo(Config.Sea, at[id].X, at[id].Z))} from the shore`) end end
	return all > 0 and n == all and wet == 0, `{n} of {all}, {wet} in the water`
end
local function goTo(spot) root().Anchored = true player.Character:PivotTo(CFrame.new(spot)) task.wait(1.5) root().Anchored = false end
local function mineBoat() for _, each in game.CollectionService:GetTagged("Boat") do if each:GetAttribute("Owner") == player.UserId then return each end end end
local HIGH = Vector3.new(0, 12, 0)
local controls = player.PlayerScripts:FindFirstChild("PlayerModule")
if controls then require(controls):GetControls():Disable() end
act:FireServer("Ready")
task.spawn(function()
	local ok, why = pcall(function()
		repeat task.wait() until state
		local docks = Rules.docks()
		local near = if Rules.landOf(docks[1].at.X, docks[1].at.Z) == 0 then 1 else 2
		local here, there = docks[near], docks[if near % 2 == 1 then near + 1 else near - 1]
		local bell = workspace.Map.Ground["Dock" .. near]
		test("ready 4") test("coins 0") test("god") act:FireServer("Order", "follow") task.wait(1)
		if PART == "swim" then
			goTo(here.at + here.way * (Config.Dock + 14) + here.way:Cross(Vector3.yAxis) * 30 + Vector3.new(0, 4, 0))
			local began, human = os.clock(), player.Character.Humanoid
			local goal = there.at + there.way:Cross(Vector3.yAxis) * -30 - there.way * 14
			local half = false
			repeat
				human:MoveTo(Vector3.new(goal.X, root().Position.Y, goal.Z)) task.wait(0.2)
				if not half and os.clock() - began > 30 then half = true note(`half a minute: {human:GetState()}, {math.floor(((goal - root().Position) * Vector3.new(1, 0, 1)).Magnitude)} studs to go`) end
			until Rules.gapTo(Config.Sea, root().Position.X, root().Position.Z) > 4 and Rules.landOf(root().Position.X, root().Position.Z) == 1 or os.clock() - began > 110 or human.Health <= 0
			check("the player alone swims across", function() return human.Health > 0 and Rules.landOf(root().Position.X, root().Position.Z) == 1 and Rules.gapTo(Config.Sea, root().Position.X, root().Position.Z) > 0, `{math.floor(os.clock() - began)} s` end)
			check("the clones are still on the home side", function() return on(0) end)
			return
		end
		goTo(here.at + here.way * (Config.Dock - 12) + HIGH)
		for id in mine do at[id] = at[id] end
		local prompt
		check("the dock has its prompt", function() prompt = bell:FindFirstChildWhichIsA("ProximityPrompt", true) return prompt ~= nil, prompt and prompt.ActionText .. ": " .. prompt.ObjectText end, 8)
		local function ring() prompt:InputHoldBegin() task.wait(prompt.HoldDuration + 0.3) prompt:InputHoldEnd() task.wait(0.5) end
		for _ = 1, 4 do if not string.find(said, "costs") then task.wait(0.8) ring() end end
		check("no coins, no boat", function() return mineBoat() == nil and string.find(said, "costs") ~= nil, said end)
		test(`coins {Config.BoatPrice + 50}`) task.wait(0.5)
		-- the clones are brought here as if they had walked
		note("waiting for the clones at the dock")
		check("the clones come to the dock", function() local most = 0 for id in mine do most = math.max(most, (at[id] - root().Position * Vector3.new(1, 0, 1)).Magnitude) end return most < 90 and next(mine) ~= nil, math.floor(most) end, 70)
		local many = 0 for _ in mine do many += 1 end
		local before = state.coins
		ring()
		check("a boat for its price", function() return mineBoat() ~= nil and before - state.coins == Config.BoatPrice, `{before} to {state.coins}` end)
		check("the player is at the helm", function() return player.Character.Humanoid.SeatPart ~= nil end)
		task.wait(1)
		local deck = mineBoat().PrimaryPart
		local from, to = deck.Position, there.at + there.way * (Config.Dock + Config.Boat.long / 2 + 8)
		to = Vector3.new(to.X, from.Y, to.Z)
		for step = 1, 80 do deck.CFrame = CFrame.lookAt(from:Lerp(to, step / 80), to + (to - from)) deck.AssemblyLinearVelocity = Vector3.zero task.wait(0.05) end
		task.wait(0.6)
		player.Character.Humanoid.Sit = false
		check("the player steps onto the far dock", function() return Rules.landOf(root().Position.X, root().Position.Z) == 1 and Rules.onDock(root().Position.X, root().Position.Z) end, 5)
		check("the whole army is over", function() local good, n = on(1) return good, n end, 8)
		check("the boat is used up", function() return mineBoat() == nil end, 10)
		act:FireServer("Order", "retreat")
		task.wait(12)
		check("retreat without a boat: they wait on the far side", function() return on(1) end)
		check("and are home after a while", function() local good, n = on(0) local all = 0 for _ in mine do all += 1 end return good and all == many, n end, 30)
		act:FireServer("Order", "follow") task.wait(10)
		check("follow: nobody walks over the sea", function() return on(0) end)
	end)
	if not ok then note("ERROR " .. tostring(why)) end
	note(`{passed} passed, {failed} failed`) note("end")
end)
return "sea test started"
