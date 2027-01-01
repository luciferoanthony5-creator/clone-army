-- Measures whether every class shows right on the player's own avatar: at rest, in a run and in a block. In Play mode (about 15 s):
--   node scripts/steps.js "bot scripts/looks.luau"
-- The block needs a real key: steps.js "hold C" "wait 400" "client @scripts/block.luau" "up C". Pictures (scripts/looks.js) still have to be looked at.
local player = game.Players.LocalPlayer
local shared = game.ReplicatedStorage.Shared
local Powers, Wire, Gear = require(shared.Powers), require(shared.Wire), require(shared.Gear)
local act = Wire.get("Act")
local log, passed, failed, state = {}, 0, 0, nil
local function note(line) table.insert(log, line) workspace:SetAttribute("BotLog", table.concat(log, "\n")) end
local function check(what, ok, more) if ok then passed += 1 else failed += 1 note("FAILED " .. what .. " " .. tostring(more or "")) end end
Wire.get("State").OnClientEvent:Connect(function(now) state = now end)
local RunService = game:GetService("RunService")
act:FireServer("Ready")
task.spawn(function()
	repeat task.wait() until state
	act:FireServer("Test", "give all") task.wait(0.5) act:FireServer("Test", "go") task.wait(1)
	for name, style in Powers.Styles do
		act:FireServer("Style", name) act:FireServer("Hand", "weapon") task.wait(0.8)
		local character, held = player.Character, Gear.Styles[name]
		local gear = Gear.of(character)
		local parts = 0 for _, part in gear:GetChildren() do if not part.Name:find("_glow$") then parts += 1 end end
		check(name .. ": carries its own things", state.style == name and parts == #held, parts)
		check(name .. ": one set only", #character:GetChildren() > 0 and (function() local n = 0 for _, each in character:GetChildren() do if each.Name == "Gear" then n += 1 end end return n == 1 end)())
		local seen = true for _, part in character:GetChildren() do if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" and part.Transparency > 0.01 then seen = part.Name end end
		check(name .. ": the own avatar is seen", seen == true, seen)
		check(name .. ": its size", math.abs(character:GetScale() - (style.tall or 1)) < 0.02, character:GetScale())
		local push = RunService.PreSimulation:Connect(function() character.Humanoid:Move(Vector3.new(math.sin(os.clock() * 3), 0, math.cos(os.clock() * 3))) end)
		task.wait(0.5)
		for _, part in gear:GetChildren() do
			local weld = part:FindFirstChild("Hang")
			local off = weld and (part.Position - (weld.Part0.CFrame * weld.C0).Position).Magnitude
			check(name .. ": " .. part.Name .. " stays in the hand in a run", off and off < 0.3, off)
			check(name .. ": " .. part.Name .. " is not in the way", not part.CanCollide and not part.CanQuery and part.Massless)
		end
		push:Disconnect()
		local shield = Gear.shield(character)
		if shield then
			local rest = shield.Transparency
			check(name .. ": the shield at rest", rest == (if shield:GetAttribute("Hidden") then 1 else 0), rest)
		end
	end
	check("no class bodies left", workspace:FindFirstChild("Wardrobe") == nil)
	note(`{passed} passed, {failed} failed`) note("end")
end)
return "looks started"
