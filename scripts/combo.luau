-- Checks the row of four plain hits against real guards: damage, the throw, the wait. In Play mode (about 12 s):
--   node scripts/steps.js "bot scripts/combo.luau"
local player = game.Players.LocalPlayer
local shared = game.ReplicatedStorage.Shared
local Powers, Rules, Wire = require(shared.Powers), require(shared.Rules), require(shared.Wire)
local act, fx = Wire.get("Act"), Wire.get("Fx")
local log, passed, failed, hits, state = {}, 0, 0, {}, nil
local function note(line) table.insert(log, line) workspace:SetAttribute("BotLog", table.concat(log, "\n")) end
local function check(what, ok, more) if ok then passed += 1 else failed += 1 end note((if ok then "ok " else "FAILED ") .. what .. " " .. tostring(more or "")) end
local where = {} -- unit id -> x, z as the server last sent them
Wire.get("Move").OnClientEvent:Connect(function(packed) for _, unit in Wire.unpack(packed) do where[unit.id] = unit end end)
Wire.get("State").OnClientEvent:Connect(function(now) state = now end)
fx.OnClientEvent:Connect(function(name, data, more) if name == "Hits" and not data[1].crash then table.insert(hits, { at = os.clock(), list = data, more = more }) end end)
local function test(line) act:FireServer("Test", line) end
act:FireServer("Ready") act:FireServer("Hand", "fists") -- the hands start empty
task.spawn(function()
	repeat task.wait() until state
	test("reset") test("style sword") act:FireServer("Hand", "weapon") task.wait(0.5) test("god") test("go 3") task.wait(3) act:FireServer("Order", "retreat")
	for _, style in { "Sword", "Giant" } do
		if style == "Giant" then test("give all") task.wait(0.3) test("upgrades 0") task.wait(0.3) act:FireServer("Style", "Giant") act:FireServer("Hand", "weapon") task.wait(0.6) end
		test("refill") task.wait(1.5)
		-- stand before the nearest guard
		local root = player.Character.HumanoidRootPart
		local best, far = nil, 1e9
		for id, unit in where do
			local d = (Vector3.new(unit.x, root.Position.Y, unit.z) - root.Position).Magnitude
			if d < far and unit.hp > 0 and d > 0.5 then best, far = unit, d end
		end
		if not best then note("no guard seen for " .. style) continue end
		player.Character:PivotTo(CFrame.new(best.x, root.Position.Y + 2, best.z + 6)) task.wait(0.7)
		local attack = Powers.Styles[style].attack
		table.clear(hits)
		for step = 1, Powers.Combo.hits do
			local now = where[best.id] or best
			local way = Vector3.new(now.x - root.Position.X, 0, now.z - root.Position.Z)
			act:FireServer("Swing", if way.Magnitude > 0.1 then way.Unit else -Vector3.zAxis)
			if step == 4 then act:FireServer("Swing", -Vector3.zAxis) end -- too early: must be refused
			task.wait(if step < 4 then attack.cooldown + 0.03 else 0.1)
		end
		local before, flew = table.clone(where), {} -- it lands a moment later
		local till = os.clock() + 0.8
		while os.clock() < till do
			for id, unit in where do
				local was = before[id]
				if was then flew[id] = math.max(flew[id] or 0, math.sqrt((unit.x - was.x) ^ 2 + (unit.z - was.z) ^ 2)) end
			end
			task.wait()
		end
		check(style .. ": four hits, not five", #hits == 4, #hits)
		local first, last = hits[1], hits[#hits]
		if first and last then
			-- a critical hit is stronger by luck
			local function plain(hit) return hit.damage / (if hit.crit then Powers.Crit.mult else 1) end
			local ratio = plain(last.list[1]) / plain(first.list[1])
			check(style .. ": the last is harder", last.more == "throw" and ratio > Powers.Combo.last - 0.25 and ratio < Powers.Combo.last * 1.3, string.format("%.2f times", ratio))
			check(style .. ": only the last throws", not hits[1].more and hits[2] and not hits[2].more)
			for _, hit in last.list do
				if not hit.big and not hit.crash then --[[ whoever a thrown one flies against stays ]] check(string.format("%s: guard %d flies", style, hit.id), (flew[hit.id] or 0) > 5, string.format("%.1f studs", flew[hit.id] or 0)) end
			end
		end
	end
	note(`{passed} passed, {failed} failed`) note("end")
end)
return "combo started"
