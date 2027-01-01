-- The testers' "everyone gets everything", and the way into the arena and back. In a fresh game in Play mode (about 30 s):
--   node scripts/steps.js "bot scripts/everyone.luau 50"
local player = game.Players.LocalPlayer
local shared = game.ReplicatedStorage.Shared
local Config, Rules, Wire, Powers = require(shared.Config), require(shared.Rules), require(shared.Wire), require(shared.Powers)
local act, log, state, said, where, owners = Wire.get("Act"), {}, nil, {}, {}, {}
local function note(line) table.insert(log, line) workspace:SetAttribute("BotLog", table.concat(log, "\n")) end
local function check(what, ok, more) note((if ok then "ok " else "FAILED ") .. what .. " " .. tostring(more or "")) end
Wire.get("State").OnClientEvent:Connect(function(now) state = now end)
Wire.get("Fx").OnClientEvent:Connect(function(name, data) if name == "Say" then said[data] = true end end)
Wire.get("Units").OnClientEvent:Connect(function(list) for _, u in list do owners[u.id] = if u.working then 0 else u.owner end end)
Wire.get("Gone").OnClientEvent:Connect(function(id) where[id] = nil end)
Wire.get("Move").OnClientEvent:Connect(function(packed) for _, u in Wire.unpack(packed) do where[u.id] = u end end)
local function test(line) act:FireServer("Test", line) end
act:FireServer("Ready")
task.spawn(function()
	repeat task.wait() until state and player.Character
	test("reset") task.wait(1)
	act:FireServer("Clone", "Brawler") act:FireServer("Clone", "Brawler") task.wait(0.8)
	local coins, clones = state.coins, #state.clones
	test("everyone") task.wait(1)
	local all = state.level == Config.Level.most and state.best == #Config.Camps and player:GetAttribute("Lent") == true
	for name, upgrade in Config.Upgrades do all = all and state.levels[name] == upgrade.max end
	for name in Powers.Styles do all = all and Rules.mastery({ mastery = state.mastery }, name) == #Powers.Mastery.hits and Rules.hasStyle(state, name) end
	for name in Powers.Ults do all = all and Rules.hasUlt(state, name) end
	check("everybody has every class, move, upgrade and the highest level", all, `level {state.level}, {#state.clones} clones`)
	act:FireServer("Style", "Wizard") task.wait(0.6)
	check("a lent class can be worn", state.style == "Wizard", state.style)
	test("everyone") task.wait(1)
	check("switched off, their own save is as before", state.level == 1 and state.best == 0 and #state.clones == clones and math.abs(state.coins - coins) < 8 and next(state.classes) == nil and not player:GetAttribute("Lent"), `{coins} then {state.coins} coins`)
	test("army golden") task.wait(0.5)
	test("go arena") task.wait(1.5)
	local A = Config.Arena
	player.Character:PivotTo(CFrame.new(A.x, 12, A.z)) task.wait(3)
	local root = player.Character.HumanoidRootPart
	check("the arena says what it is, once inside", said["Arena: no clones, nothing to win or lose"] == true)
	check("one stands on its sand", math.abs(root.Position.Y - 11.2) < 1, root.Position.Y)
	local mine, inside = 0, 0
	for id, u in where do if owners[id] == player.UserId then mine += 1 if Rules.inArena(u.x, u.z, A.wall - 1) then inside += 1 end end end
	check("the clones wait outside", mine > 0 and inside == 0, `{mine} clones, {inside} inside`)
	local old, before = player.Character, state.coins
	old.Humanoid.Health = 0
	local till = os.clock() + 9
	repeat task.wait(0.1) until (player.Character ~= old and player.Character and player.Character:FindFirstChild("HumanoidRootPart")) or os.clock() > till
	task.wait(1)
	local now = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local far = now and (Vector3.new(now.Position.X - A.x, 0, now.Position.Z - A.z)).Magnitude or 0
	check("who falls comes back before the gate", player.Character ~= old and far > A.r and far < A.r + A.wall + 20, far)
	check("and has lost nothing", state.coins >= before, `{before} then {state.coins}`)
	note("end")
end)
return "started"
