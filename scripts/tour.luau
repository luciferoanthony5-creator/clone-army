-- Tries everything a tester can: every command, style, move, finishing move, egg, cage and boss,
-- and checks what each one changed. In Play mode, as a new player (about 110 s):
--   node scripts/steps.js "bot scripts/tour.luau"
local player = game.Players.LocalPlayer
local shared = game.ReplicatedStorage.Shared
local Powers = require(shared.Powers)
local act, fx, stateOf = game.ReplicatedStorage.Remotes.Act, game.ReplicatedStorage.Remotes.Fx, game.ReplicatedStorage.Remotes.State
local log, seen, state, passed, failed = {}, {}, nil, 0, 0
local slowest, frames, begun = 0, 0, os.clock()
local function note(line) table.insert(log, line) workspace:SetAttribute("BotLog", table.concat(log, "\n")) end
stateOf.OnClientEvent:Connect(function(now) state = now end)
fx.OnClientEvent:Connect(function(name, data) seen[name] = (seen[name] or 0) + 1 seen["last" .. name] = data end)
game:GetService("RunService").Heartbeat:Connect(function(dt) frames += 1 slowest = math.max(slowest, dt) end)
local function test(line) act:FireServer("Test", line) end
local function check(what, ok, wait) -- waits a moment for the answer to come
	local till = os.clock() + (wait or 2.5)
	local good, more = false, nil
	repeat good, more = ok() if not good then task.wait(0.05) end until good or os.clock() > till
	if good then passed += 1 else failed += 1 note("FAILED " .. what .. " " .. tostring(more or "")) end
	return good
end
local function speed(label) -- frames a second since the last call
	note(string.format("%s: %.0f frames a second, longest frame %.0f ms", label, frames / (os.clock() - begun), slowest * 1000))
	slowest, frames, begun = 0, 0, os.clock()
end
local function count(map) local n = 0 for _ in map do n += 1 end return n end
local function spot() return player.Character.HumanoidRootPart.Position end
local function campNear() local best, far = nil, 1e9 for _, c in workspace.Map.Camps:GetChildren() do local d = (c:GetAttribute("At").Position - spot()).Magnitude if d < far then best, far = c, d end end return best, far end
-- Stands next to a guard and gives the way to it, as the game does for a player's punch.
local function face()
	local best, far
	local till = os.clock() + 3 -- a refilled camp needs a moment until its guards can be seen
	repeat
		best, far = nil, 1e9
		for _, body in workspace.Units:GetChildren() do
			local head = body:IsA("Model") and body.PrimaryPart -- a guard's body is one mesh, named after its look
			if head and (body:GetAttribute("Folk") or string.find(head.Name, "^troll") or string.find(head.Name, "^golem")) and (head.Position - spot()).Magnitude < far then best, far = head.Position, (head.Position - spot()).Magnitude end
		end
		if far > 60 then task.wait(0.1) end
	until far < 60 or os.clock() > till
	if not best then return Vector3.zAxis, spot() end
	player.Character:PivotTo(CFrame.new(best + Vector3.new(0, 4, 7))) task.wait(0.5) -- the server learns of a jump late
	return -Vector3.zAxis, best
end
act:FireServer("Ready")
task.spawn(function()
	repeat task.wait() until state
	-- as a new player: nothing is open yet
	test("reset") task.wait(0.4)
	check("reset", function() return state.coins < 1000 and (seen.lastPower or 0) == 0 and state.style == "Sword" and count(state.ults) == 0 end)
	check("the hands start empty", function() return player:GetAttribute("Hand") == "empty" end)
	act:FireServer("Style", "Giant") act:FireServer("Hand", "weapon") act:FireServer("PickUlt", "BlackSun") act:FireServer("BuyStyle", "Sword") act:FireServer("Move", 1, Vector3.zAxis) task.wait(0.6)
	check("locked things stay locked", function() return count(state.classes) == 0 and count(state.ults) == 0 and seen.Move == nil and player:GetAttribute("Hand") == "fists" and #player.Character.Gear:GetChildren() == 0 end)
	test("coins 1200") check("coins", function() return state.coins >= 1200 end)
	-- the three things hands can hold, and the first weapon
	act:FireServer("Hand", "empty") check("hands can be empty", function() return player:GetAttribute("Hand") == "empty" end)
	act:FireServer("Hand", "weapon") check("no weapon to draw yet", function() return player:GetAttribute("Hand") == "fists" end)
	test("go 1") task.wait(2) test("clear") check("the first camp", function() return state.best == 1 and not next(state.classes) end, 6)
	local had = state.coins
	act:FireServer("BuyStyle", "Sword") check("the sword is bought and in the hand", function() return state.classes.Sword and had - state.coins == Powers.Styles.Sword.price and player:GetAttribute("Hand") == "weapon" and #player.Character.Gear:GetChildren() > 0 end)
	act:FireServer("BuyStyle", "Wizard") task.wait(0.4) check("the staff is not for sale yet", function() return not state.classes.Wizard and state.style == "Sword" end)
	act:FireServer("Hand", "empty") task.wait(0.4) test("go 2") task.wait(2.5)
	do local way = face() local hits = seen.Hits or 0 act:FireServer("Order", "follow") act:FireServer("Swing", way) task.wait(0.6) check("empty hands punch", function() return (seen.Hits or 0) > hits and player:GetAttribute("Hand") == "fists" end, 2) end
	test("reset") check("new again, with nothing charged", function() return (seen.lastPower or 0) == 0 and not next(state.classes) end) -- the camp above has charged it
	test("go") task.wait(1)
	test("give all") check("give all", function() return state.coins >= 1e6 and count(state.ults) == 1 and #state.clones >= 3 end)
	test("upgrades 0") check("no upgrades", function() return state.upgrades.Sword > 0 end)
	test("upgrades") check("best upgrades", function() return state.upgrades.Sword <= 0 end)
	test("army lava") check("lava army", function() return state.clones[1].mut == "Lava" end)
	test("god") check("never hurt", function() return player:GetAttribute("God") == true end)
	speed("at home")
	-- each style: its gear, its hit and both moves must hurt guards
	test("go 3") task.wait(2.5)
	for name, style in Powers.Styles do
		act:FireServer("Style", name) act:FireServer("Hand", "weapon") check(name .. " style", function() local gear = player.Character:FindFirstChild("Gear") return state.style == name and gear and (#gear:GetChildren() > 0 or name == "Giant") and player.Character.Head.Transparency == 0 end)
		test("refill") act:FireServer("Order", "follow")
		local _, far = campNear() check(name .. " stands at a camp", function() return far < 90, far end)
		local camp = campNear()
		local at = camp:GetAttribute("At").Position
		for index, id in style.moves do
			player.Character:PivotTo(CFrame.new(at + Vector3.new(0, 5, 6))) task.wait(0.3)
			local way, there = face()
			local moves, hits = seen.Move or 0, seen.Hits or 0
			act:FireServer("Move", index, way, there)
			check(id .. " starts", function() return (seen.Move or 0) > moves and seen.lastMove.move == id end)
			check(id .. " hits", function() return (seen.Hits or 0) > hits end)
			task.wait(1) test("refill") -- the rest of the move would beat the new guards too
		end
		player.Character:PivotTo(CFrame.new(at + Vector3.new(0, 5, 6))) task.wait(0.3)
		local hits = seen.Hits or 0
		check(name .. " attack hits", function() local way = face() act:FireServer("Swing", way) task.wait(0.2) return (seen.Hits or 0) > hits end)
		if (seen.Hits or 0) == hits then local n = 0 for _, b in workspace.Units:GetChildren() do if b:IsA("Model") and b.PrimaryPart and (b.PrimaryPart.Position - spot()).Magnitude < 60 then n += 1 end end note(string.format("%s hit nothing: %d bodies within 60 studs", name, n)) end
	end
	speed("moves")
	local charged = seen.lastPower or 0
	note(string.format("after 10 moves and 5 attacks the finishing move is at %.1f%%", charged))
	check("it charges slowly", function() return charged > 5 and charged < 75, charged end)
	act:FireServer("Ult", Vector3.zAxis) task.wait(0.6) check("not before it is full", function() return seen.Ult == nil end)
	test("clear") check("a beaten camp charges it a lot", function() return seen.lastPower >= charged + 10, seen.lastPower end)
	test("refill")
	test("nowait") check("no waiting", function() return player:GetAttribute("NoWait") == true end)
	for name in Powers.Ults do
		test("ult " .. name) check(name .. " picked", function() return state.ult == name end)
		task.wait(0.15)
		local ults, hits = seen.Ult or 0, seen.Hits or 0
		act:FireServer("Ult", player.Character.HumanoidRootPart.CFrame.LookVector)
		check(name .. " starts", function() return (seen.Ult or 0) > ults and seen.lastUlt.ult == name end)
		check(name .. " hits", function() return (seen.Hits or 0) > hits end, Powers.ultTime(name) + 2)
		task.wait(1.2) test("refill")
	end
	speed("finishing moves")
	for _, mut in { "slimy", "golden", "frozen", "lava", "galaxy" } do
		local had = seen.Opened or 0
		test("cage " .. mut .. " tank") check(mut .. " cage", function() return (seen.Opened or 0) > had end)
	end
	-- the Tank's armour and wall, measured on real blows
	local function blow(name, wall)
		act:FireServer("Style", name) act:FireServer("Hand", "weapon") task.wait(0.4) test("refill") act:FireServer("Order", "follow") task.wait(0.3)
		face()
		if wall then act:FireServer("Move", 2, Vector3.zAxis) task.wait(0.6) end
		seen.lastHurt = nil
		local till = os.clock() + 4
		repeat task.wait(0.05) until seen.lastHurt or os.clock() > till
		return seen.lastHurt and seen.lastHurt.damage or 0
	end
	-- the familiars stay in town, or the blows hit them
	test("go town") task.wait(1.5)
	for _, clone in state.clones do if clone.job == "army" then act:FireServer("Job", clone.id, "home") end end
	check("familiars can stay in town", function() for _, clone in state.clones do if clone.job == "army" then return false end end return true end)
	test("go 3") task.wait(2.5)
	test("god")
	local plain, armoured, walled = blow("Sword"), blow("Tank"), blow("Tank", true)
	note(string.format("a guard's blow: Swordsman %.1f, Tank %.1f, behind the iron wall %.1f", plain, armoured, walled))
	local function right(blow, share) -- a level 3 guard, or a Tank among them
		local hit = require(game.ReplicatedStorage.Shared.Rules).guardStats(3, "Brawler").damage
		return math.abs(blow - hit * share) < 0.15 or math.abs(blow - hit * 0.8 * share) < 0.15
	end
	check("armour", function() return right(plain, 1) and right(armoured, 0.67) and right(walled, 0.67 * 0.25) end)
	test("god")
	test("clear") check("clear", function() return (seen.Cleared or 0) > 0 or campNear():GetAttribute("State") ~= "guarded" end)
	test("commands") check("commands list", function() return seen.lastTestHelp and #seen.lastTestHelp > 15 end)
	test("nonsense") check("unknown command", function() return seen.lastNo ~= nil end)
	test("go") task.wait(1) check("go to the town", function() local town = require(game.ReplicatedStorage.Shared.Config).Town return (Vector3.new(town.x, spot().Y, town.z) - spot()).Magnitude < 90 end)
	note(`{passed} passed, {failed} failed`) note("end")
end)
return "tour started"
