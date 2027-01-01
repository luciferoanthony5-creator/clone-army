-- The way of a new player: clone, put one to work, the quest, the egg. Then the orders: retreat
-- marches home, follow comes back, also from an island. In Play mode (about 100 s, the orders alone 70 s):
--   node scripts/steps.js play "wait 4000" "bot scripts/start.luau 170" stop
local PART = "all" -- or "path" or "orders" alone
local player = game.Players.LocalPlayer
local remotes = game.ReplicatedStorage.Remotes
local Wire = require(game.ReplicatedStorage.Shared.Wire)
local act = remotes.Act
local log, seen, state, passed, failed = {}, {}, nil, 0, 0
local mine, at = {}, {}
local function note(line) table.insert(log, line) workspace:SetAttribute("BotLog", table.concat(log, "\n")) end
remotes.State.OnClientEvent:Connect(function(now) state = now end)
remotes.Fx.OnClientEvent:Connect(function(name) seen[name] = (seen[name] or 0) + 1 end)
remotes.Units.OnClientEvent:Connect(function(list) for _, info in list do if info.owner == player.UserId and not info.working then mine[info.id] = true at[info.id] = Vector3.new(info.x, 0, info.z) end end end)
remotes.Gone.OnClientEvent:Connect(function(id) mine[id] = nil end)
remotes.Move.OnClientEvent:Connect(function(packed) for _, each in Wire.unpack(packed) do if mine[each.id] then at[each.id] = Vector3.new(each.x, 0, each.z) end end end)
local function test(line) act:FireServer("Test", line) end
local function check(what, ok, wait)
	local till = os.clock() + (wait or 3)
	local good, more
	repeat good, more = ok() if not good then task.wait(0.05) end until good or os.clock() > till
	if good then passed += 1 else failed += 1 end
	note(`{if good then "ok" else "FAILED"} {what} {more or ""}`)
	return good
end
local function home() return workspace.Map.Homes[state.home]:GetAttribute("At").Position * Vector3.new(1, 0, 1) end
local function spot() return player.Character.HumanoidRootPart.Position * Vector3.new(1, 0, 1) end
local function far(from) -- the clone that is furthest away, and how many there are
	local most, n = 0, 0
	for id in mine do n += 1 most = math.max(most, (at[id] - from).Magnitude) end
	return math.floor(most), n
end
act:FireServer("Ready")
task.spawn(function()
	local ok, why = pcall(function()
		repeat task.wait() until state
		if PART ~= "orders" then
			test("reset") task.wait(1)
			check("starts at the machine", function() return state.goal == "machine", state.goalText end)
			for _ = 1, 3 do act:FireServer("Clone", "Brawler") task.wait(0.5) end
			check("then work", function() return state.goal == "work" and state.hint ~= nil, state.goalText end)
			act:FireServer("Job", state.hint, "work")
			check("a worker earns", function() return state.income >= 1, state.income end)
			check("then the camp", function() return state.goal == "camp", state.goalText end)
			test("quest") check("the quest", function() return string.find(state.goalText, "beat 3") ~= nil, state.goalText end)
			test("coins 100") check("then the first weapon", function() return state.goal == "shop", state.goalText end)
			act:FireServer("BuyStyle", "Sword") check("bought, and the quest goes on", function() return state.classes.Sword and state.goal == "none", state.goalText end)
			for round = 1, 3 do
				local cleared = seen.Cleared or 0
				test("go 1") task.wait(2) test("clear")
				check("camp " .. round, function() return (seen.Cleared or 0) > cleared, state.goalText end)
				task.wait(1.2)
			end
			check("then the egg", function() return state.goal == "egg" and state.coins >= 150, `{state.goalText} {state.coins} coins` end)
			local arrow = workspace:FindFirstChild("GuideArrow")
			check("the arrow shows", function() return arrow and arrow.Transparency < 1, arrow and tostring(arrow.Position) end)
			test("go") task.wait(1.5)
			local egg = workspace.Map.Homes[state.home].Egg
			check("the arrow is at the egg", function() return (arrow.Position - egg:GetPivot().Position).Magnitude < 20 end)
			player.Character:PivotTo(CFrame.new(egg:GetPivot().Position + Vector3.new(0, 4, 7))) task.wait(0.8)
			local had, opened = #state.clones, seen.Opened or 0
			local prompt = egg:FindFirstChildWhichIsA("ProximityPrompt", true)
			check("the egg can be opened", function() return prompt and prompt.Enabled end)
			prompt:InputHoldBegin() task.wait(prompt.HoldDuration + 0.4) prompt:InputHoldEnd()
			check("a clone hatches", function() return (seen.Opened or 0) > opened and #state.clones > had, #state.clones end, 5)
			check("the ribbon names the next step, without an arrow", function() return string.find(state.goalText, "Log Fort") ~= nil and workspace.GuideArrow.Transparency == 1, state.goalText end)
		end
		if PART == "path" then return end
		-- orders; the tester's trips bring the clones along
		if PART == "orders" then test("reset") task.wait(1) end
		test("army") test("god") task.wait(1)
		test("go 2") act:FireServer("Order", "follow") task.wait(3)
		local out = math.floor((spot() - home()).Magnitude)
		check("clones come along", function() local most, n = far(spot()) return n > 2 and most < 60, `{n} clones, furthest {most}` end, 10)
		local before, went = far(home()), os.clock()
		act:FireServer("Order", "retreat") task.wait(4)
		check("retreat: they are on the way", function() local most = far(home()) return most < before - 60 and most > 100, `{before} to {most} from home` end)
		check("retreat: all are home", function() local most, n = far(home()) return most < 75, `{n} clones, furthest {most}, camp {out} away, {math.floor(os.clock() - went)} s` end, 45)
		went = os.clock()
		act:FireServer("Order", "follow") task.wait(3)
		check("follow: they march back", function() local most = far(spot()) return most > 150 and most < out - 60, most end)
		check("follow: all are here again", function() local most = far(spot()) return most < 40, `{most} away, {math.floor(os.clock() - went)} s` end, 45)
		test("boss kaboom") task.wait(3)
		act:FireServer("Order", "retreat")
		local sea = require(game.ReplicatedStorage.Shared.Config).Sea
		local gapTo = require(game.ReplicatedStorage.Shared.Rules).sideOf
		local side = gapTo(sea, spot().X, spot().Z) > 0
		local function on(want) -- how many clones are on that side of the sea
			local n, all = 0, 0
			for id in mine do all += 1 if (gapTo(sea, at[id].X, at[id].Z) > 0) == want then n += 1 end end
			return n == all and all > 0, `{n} of {all}`
		end
		went = os.clock()
		check("retreat over the sea", function() local good, n = on(not side) return good, `{n}, {math.floor(os.clock() - went)} s` end, 45)
		act:FireServer("Order", "follow") went = os.clock()
		check("and back over it", function() local good, n = on(side) return good, `{n}, {math.floor(os.clock() - went)} s` end, 45)
	end)
	if not ok then note("ERROR " .. tostring(why)) end
	note(`{passed} passed, {failed} failed`) note("end")
end)
return "start test started"
