-- Walks a player into one camp or boss place of every kind: from outside the front to the cage spot
-- and out again, and measures frames a second there, at home and in a wood. In Play mode, about 80 s:
--   node scripts/steps.js play "wait 6000" "client @scripts/places.luau" "client <wait for finished in BotLog>" stop
local player = game.Players.LocalPlayer
local act = game.ReplicatedStorage.Remotes.Act
local log, passed, failed = {}, 0, 0
local slowest, frames, begun = 0, 0, os.clock()
local function note(line) table.insert(log, line) workspace:SetAttribute("BotLog", table.concat(log, "\n")) end
game:GetService("RunService").Heartbeat:Connect(function(dt) frames += 1 slowest = math.max(slowest, dt) end)
local function fresh() slowest, frames, begun = 0, 0, os.clock() end
local function speed(label) note(string.format("%s: %.0f frames a second, longest frame %.0f ms", label, frames / (os.clock() - begun), slowest * 1000)) end
local function root() return player.Character.HumanoidRootPart end
local function flat(v) return Vector3.new(v.X, 0, v.Z) end
-- Walks to a spot; false and how far is left if one gets stuck.
local function walk(to, near)
	local till = os.clock() + 7
	repeat
		player.Character.Humanoid:MoveTo(Vector3.new(to.X, root().Position.Y, to.Z))
		task.wait(0.15)
	until (flat(root().Position) - flat(to)).Magnitude < near or os.clock() > till
	local left = (flat(root().Position) - flat(to)).Magnitude
	return left < near, left
end
-- Straight there, or round the fire if something is in the way.
local function way(at, from, to, near)
	local ok, left = walk(at * to, near)
	if ok then return "straight" end
	for _, side in { 7, -7 } do
		walk(at * Vector3.new(side, 0, (from.Z + to.Z) / 2), 3)
		ok, left = walk(at * to, near)
		if ok then return "round the side" end
	end
	local p = at:PointToObjectSpace(root().Position)
	return nil, string.format("stuck %.0f studs away, at %.0f, %.0f, %.0f", left, p.X, p.Y, p.Z)
end
act:FireServer("Ready")
task.spawn(function()
	local good, wrong = pcall(function()
		task.wait(1)
		act:FireServer("Test", "god") act:FireServer("Test", "upgrades 5") task.wait(1)
		fresh() task.wait(3) speed("at home")
		local done = {}
		local camps = workspace.Map.Camps:GetChildren()
		table.sort(camps, function(a, b) return tonumber(string.match(a.Name, "%d+")) < tonumber(string.match(b.Name, "%d+")) end)
		for _, model in camps do
			local style = model:GetAttribute("Style")
			if not done[style] then
				done[style] = true
				local at = model:GetAttribute("At") or model:GetPivot()
				local r = 20 + model:GetAttribute("Level") * 3
				local out, cage = Vector3.new(0, 0, r + 9), Vector3.new(0, 0, -r * 0.45)
				root().Anchored = true
				player.Character:PivotTo(at * CFrame.new(out + Vector3.new(0, 5, 0)))
				local till = os.clock() + 6 -- the place streams in
				repeat task.wait(0.2) until model:FindFirstChild("Look") or os.clock() > till
				task.wait(1) root().Anchored = false task.wait(0.4)
				fresh()
				local went, why = way(at, out, cage, 8)
				local back, whyBack
				if went then back, whyBack = way(at, cage, out, 5) end
				speed(style)
				if went and back then passed += 1 note(style .. ": in " .. went .. ", out " .. back)
				else failed += 1 note("FAILED " .. style .. (if went then " out: " .. whyBack else " in: " .. why)) end
			end
		end
	end)
	if not good then failed += 1 note("BROKE " .. tostring(wrong)) end
	note(string.format("finished: %d of %d places", passed, passed + failed))
end)
return "begun"
