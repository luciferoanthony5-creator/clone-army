-- Checks the special hits, the air, blocks and dodges against real guards. In Play mode (about 45 s):
--   node scripts/steps.js "bot scripts/air.luau"
local player = game.Players.LocalPlayer
local shared = game.ReplicatedStorage.Shared
local Powers, Rules, Wire, Ground = require(shared.Powers), require(shared.Rules), require(shared.Wire), require(shared.Ground)
local act, fx = Wire.get("Act"), Wire.get("Fx")
local log, passed, failed, seen, state = {}, 0, 0, {}, nil
local function note(line) table.insert(log, line) workspace:SetAttribute("BotLog", table.concat(log, "\n")) end
local function check(what, ok, more) if ok then passed += 1 else failed += 1 end note((if ok then "ok " else "FAILED ") .. what .. " " .. tostring(more or "")) end
local where = {}
Wire.get("Move").OnClientEvent:Connect(function(packed) for _, unit in Wire.unpack(packed) do where[unit.id] = unit end end)
Wire.get("Gone").OnClientEvent:Connect(function(id) where[id] = nil end)
Wire.get("State").OnClientEvent:Connect(function(now) state = now end)
fx.OnClientEvent:Connect(function(name, data, more) table.insert(seen, { name = name, data = data, more = more, at = os.clock() }) end)
local function test(line) act:FireServer("Test", line) end
local function last(name, since) for i = #seen, 1, -1 do if seen[i].at < since then return nil elseif seen[i].name == name then return seen[i].data, seen[i].more end end return nil end
local function wait_(name, since, long) local till = os.clock() + (long or 1) repeat local a, b = last(name, since) if a then return a, b end task.wait() until os.clock() > till return nil end
local function root() return player.Character.HumanoidRootPart end
local function up() return root().Position.Y - Ground.at(root().Position.X, root().Position.Z) - 3 end
local owners, kinds = {}, {}
Wire.get("Units").OnClientEvent:Connect(function(list) for _, u in list do owners[u.id] = u.owner kinds[u.id] = u.kind end end)
local function near()
	local best, far = nil, 1e9
	for id, u in where do local d = (Vector3.new(u.x, 0, u.z) - root().Position * Vector3.new(1, 0, 1)).Magnitude if d < far and u.hp > 0 and owners[id] == 0 then best, far = u, d end end
	return best, far
end
local function stand(gap) local u = near() if not u then return nil end player.Character:PivotTo(CFrame.lookAt(Vector3.new(u.x, Ground.at(u.x, u.z) + 3.2, u.z + (gap or 5)), Vector3.new(u.x, Ground.at(u.x, u.z) + 3.2, u.z))) task.wait(0.35) return near() end
local row
local function way(u) local d = Vector3.new(u.x - root().Position.X, 0, u.z - root().Position.Z) return if d.Magnitude > 0.1 then d.Unit else -Vector3.zAxis end
-- throws the nearest up and hits it four times in the air
local function airRow()
	task.wait(1.3) local u = stand() u = row(u, 3) local t = os.clock() act:FireServer("Swing", way(u), "up")
	local arcs = wait_("Arcs", t) if not arcs then return nil end
	local id, arc = arcs[1].id, { at = os.clock(), from = 0, speed = arcs[1].speed, bounce = 0 }
	local hold = game:GetService("RunService").PreSimulation:Connect(function()
		local v = where[id] if not v then return end
		root().CFrame = CFrame.new(v.x, Ground.at(v.x, v.z) + 3 + math.max(6, Rules.arcHeight(arc, os.clock())), v.z + 4) root().AssemblyLinearVelocity = Vector3.zero
	end)
	task.wait(0.7)
	local final
	for step = 1, 4 do
		t = os.clock() local v = where[id] if not v then break end
		if step == 4 then hold:Disconnect() end
		act:FireServer("Swing", way(v), "air") final = wait_("Hits", t, 0.6)
		local got = last("Arcs", t) if got then for _, a in got do if a.id == id then arc = { at = os.clock(), from = a.from, speed = a.speed, bounce = a.bounce } end end end
		task.wait(math.max(0, t + Powers.Styles[state.style].attack.cooldown + 0.02 - os.clock()))
	end
	hold:Disconnect()
	return final
end
function row(u, count) for _ = 1, count do u = where[u.id] or u act:FireServer("Swing", way(u)) task.wait(Powers.Styles[state.style].attack.cooldown + 0.03) end return where[u.id] or u end
act:FireServer("Ready")
task.spawn(function()
	repeat task.wait() until state
	test("reset") test("style sword") act:FireServer("Hand", "weapon") task.wait(0.4) test("god") test("go 3") task.wait(2.5) act:FireServer("Order", "retreat") test("refill") task.wait(1.5)
	act:FireServer("Ready") task.wait(0.3)
	-- a kind that is not possible now is a plain hit
	local u, t, hits
	for _ = 1, 3 do -- a guard on its way can step out of reach
		if hits then break end
		u = stand() t = os.clock() act:FireServer("Swing", way(u), "spike") hits = wait_("Hits", t)
	end
	check("a spike on the ground is a plain hit", hits and not hits[1].spike and not last("Arcs", t))
	t = os.clock() act:FireServer("Swing", way(u), "slam") task.wait(0.4) check("no slam without a jump", not last("Arcs", t))
	-- the fourth, walking back
	task.wait(1.3) u = stand() u = row(u, 3) t = os.clock() act:FireServer("Swing", way(u), "up")
	local arcs = wait_("Arcs", t) check("the uppercut throws up", arcs and arcs[1].speed > 25, arcs and arcs[1].speed)
	-- follow it and hit it there
	if arcs then
		local arc = { at = os.clock(), from = 0, speed = arcs[1].speed, bounce = 0 }
		local id = arcs[1].id
		local hold = game:GetService("RunService").PreSimulation:Connect(function()
			local v = where[id] if not v then return end
			root().CFrame = CFrame.new(v.x, Ground.at(v.x, v.z) + 3 + math.max(6, Rules.arcHeight(arc, os.clock())), v.z + 4) root().AssemblyLinearVelocity = Vector3.zero
		end)
		task.wait(0.55)
		local highs, spiked = {}, false
		for step = 1, 4 do
			t = os.clock() local v = where[id] if not v then break end
			act:FireServer("Swing", way(v), "air")
			local got = wait_("Arcs", t, 0.6)
			if got then for _, a in got do if a.id == id then arc = { at = os.clock(), from = a.from, speed = a.speed, bounce = a.bounce } table.insert(highs, a.from) spiked = a.speed < 0 end end end
			task.wait(0.4)
		end
		hold:Disconnect()
		check("four hits land in the air", #highs == 4, #highs)
		check("each a little higher", #highs == 4 and highs[2] > highs[1] and highs[3] > highs[2], string.format("%.1f %.1f %.1f", highs[1] or 0, highs[2] or 0, highs[3] or 0))
		check("the last throws down, with a bounce", spiked and arc.bounce > 0)
	end
	-- heavy: only after the time to gather
	test("refill") task.wait(1.8) u = stand() u = row(u, 1) t = os.clock() act:FireServer("Swing", way(u), "heavy") task.wait(0.4)
	check("no heavy hit without gathering", not last("Arcs", t))
	task.wait(1) u = stand() t = os.clock() act:FireServer("Swing", way(u), "heavy") hits = wait_("Hits", t)
	check("a heavy hit hits hard and throws up", hits and hits[1].damage >= state.hit * 2.4 and wait_("Arcs", t), hits and hits[1].damage)
	-- a slam: up first, then down
	test("refill") task.wait(1.8) u = stand(4)
	root().CFrame += Vector3.yAxis * 16 task.wait(0.35) root().AssemblyLinearVelocity = -Vector3.yAxis * 110
	local falls = os.clock() repeat task.wait() until up() < 1.2 or os.clock() - falls > 0.1 and math.abs(root().AssemblyLinearVelocity.Y) < 2 or os.clock() - falls > 2 t = os.clock() act:FireServer("Swing", -Vector3.zAxis, "slam") hits = wait_("Hits", t)
	check("a slam hits all round", hits and wait_("Arcs", t), hits and #hits)
	-- defence
	test("god") test("upgrades") test("refill") task.wait(1.8) stand(4) task.wait(0.3)
	t = os.clock() check("guards raise their weapon first", wait_("Tell", t, 5) ~= nil)
	local told = os.clock() local hurt = wait_("Hurt", told, 1.5) check("and then hit", hurt and hurt.damage > 0 and hurt.x, hurt and hurt.damage)
	local plain = hurt and hurt.damage or 1
	-- standing on something high is no way out
	local crate = Instance.new("Part") crate.Anchored = true crate.Size = Vector3.new(8, 1, 8) crate.CFrame = CFrame.new(root().Position + Vector3.yAxis * 6) crate.Parent = workspace
	root().CFrame += Vector3.yAxis * 10.5 task.wait(1) t = os.clock()
	check("guards reach someone who stands high up", wait_("Hurt", t, 5) ~= nil, string.format("%.1f studs up", up()))
	crate:Destroy() task.wait(0.8) stand(4)
	t = os.clock() act:FireServer("Block", true) task.wait(0.5)
	local u2 = near() if u2 then player.Character:PivotTo(CFrame.lookAt(root().Position, Vector3.new(u2.x, root().Position.Y, u2.z))) end
	check("a block holds", wait_("Blocked", t, 5) ~= nil) hurt = wait_("Hurt", t, 0.3)
	check("a guard that takes too much breaks", wait_("GuardBreak", t, 12) ~= nil)
	act:FireServer("Block", false) task.wait(2)
	local perfect, dodge = false, false
	for _ = 1, 8 do
		if perfect then break end
		test("refill") task.wait(1.3) u2 = stand(4) if not u2 then continue end
		t = os.clock() if wait_("Tell", t, 3) then task.wait(0.2) t = os.clock() act:FireServer("Block", true) perfect = wait_("Perfect", t, 0.5) ~= nil act:FireServer("Block", false) end
	end
	check("a block just in time turns the blow away", perfect)
	for _ = 1, 6 do
		if dodge then break end
		-- blows have landed until now: whole again, or a beaten player waits at home
		if player.Character.Humanoid.Health < 60 then test("god") task.wait(1) test("god") test("go 3") task.wait(2) end
		test("refill") task.wait(1.3) stand(4) t = os.clock() if wait_("Tell", t, 3) then task.wait(0.2) t = os.clock() act:FireServer("Dash", Vector3.xAxis) dodge = wait_("Dodge", t, 0.5) ~= nil end
	end
	check("a dash just in time is a dodge", dodge)
	if dodge then
		u = near() t = os.clock() act:FireServer("Swing", way(u)) hits = wait_("Hits", t) check("the next hit is a counter", hits and hits[1].counter == true)
	end
	-- an arrow turned back: next to an archer
	local back, tries = false, ""
	for _ = 1, 8 do
		if back then break end
		local archer for id, k in kinds do if k == "Archer" and owners[id] == 0 and where[id] and where[id].hp > 0 then archer = where[id] end end
		if not archer then test("refill") task.wait(1.5) continue end
		player.Character:PivotTo(CFrame.lookAt(Vector3.new(archer.x, Ground.at(archer.x, archer.z) + 3.2, archer.z + 9), Vector3.new(archer.x, Ground.at(archer.x, archer.z) + 3.2, archer.z))) task.wait(0.4)
		local from, told = os.clock(), nil
		repeat
			task.wait()
			for i = #seen, 1, -1 do
				if seen[i].at < from then break end
				if seen[i].name == "Tell" and kinds[seen[i].data] == "Archer" and os.clock() - seen[i].at < 0.05 then told = true end
			end
		until told or os.clock() - from > 3
		if told then
			task.wait(0.15) t = os.clock() act:FireServer("Block", true)
			back = wait_("ArrowBack", t, 0.5) ~= nil and wait_("Hits", t, 0.6) ~= nil
			act:FireServer("Block", false) task.wait(0.7)
		else tries = tries .. " no warning" end
	end
	check("a perfect block sends an arrow back", back, tries)
	-- the Giant's row in the air ends in a throw
	test("god") test("give all") task.wait(0.3) test("upgrades 0") act:FireServer("Style", "Giant") act:FireServer("Hand", "weapon") test("go 3") task.wait(2) test("refill") task.wait(1.5)
	local thrown = airRow() local grabbed = 0
	for _, hit in thrown or {} do if hit.hurl then grabbed += 1 end end
	check("a Giant grabs one of them and throws it", grabbed == 1, thrown and #thrown)
	note(`{passed} passed, {failed} failed`) note("end")
end)
return "air started"
