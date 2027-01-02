-- Two stand-in players fight with the real code of Fight and Army, in Edit mode and in a few seconds, without the
-- memory that a two-player test takes:  node scripts/steps.js "edit @scripts/duel.luau"
-- The copy of the server code talks to a stub instead of the network; nothing of it stays in the place.
local shared = game.ReplicatedStorage.Shared
local Config, Rules = require(shared.Config), require(shared.Rules)
local copy = game.ServerScriptService.Server:Clone()
local stub = Instance.new("ModuleScript")
stub.Name = "StubWire"
stub.Source = [[local sent = {} local W = { PerPacket = 100, sent = sent, pack = function() return 0 end }
local function add(to, name, data) table.insert(sent, { to = to, name = name, data = data }) end
local remote = { FireClient = function(_, to, name, data) add(to, name, data) end, FireAllClients = function(_, name, data) add(nil, name, data) end }
function W.get() return remote end return W]]
stub.Parent = copy
for _, each in copy:GetDescendants() do
	if each:IsA("ModuleScript") and each ~= stub then
		each.Source = string.gsub(each.Source, "require%(ReplicatedStorage%.Shared%.Wire%)", "(require(game.ServerStorage.DuelTest.StubWire) :: any)")
	end
end
copy.Name = "DuelTest"
copy.Parent = game.ServerStorage
local log, failed = {}, 0
local function check(what, ok, more) if not ok then failed += 1 end table.insert(log, (if ok then "ok " else "FAILED ") .. what .. " " .. tostring(more or "")) end
local ok, problem = pcall(function()
	local Army, Fight, Camps = require(copy.Army), require(copy.Fight), require(copy.Camps)
	local Wire = require(stub)
	Army.start()
	local A, cloneHits = Config.Arena, 0
	local function person(id, x, z, strong)
		local human = { MaxHealth = 100, Health = 100 }
		local character = { human = human } function character:FindFirstChildOfClass() return human end function character:ScaleTo() end
		local player = { UserId = id, Character = character } function player:SetAttribute() end
		local profile = Rules.newProfile()
		if strong then profile.levels.Sword, profile.levels.Health, profile.xp = 15, 14, Rules.xpFor(50) end
		human.MaxHealth = Rules.health(profile) human.Health = human.MaxHealth
		Army.leaders[player] = { player = player, x = x, z = z, dirX = 0, dirZ = 1, order = "charge", alive = true, up = 0, peak = 0, peakAt = 0 }
		Fight.states[player] = Fight.new() Fight.states[player].hand = "fists" -- the hands start empty
		return player, profile, human
	end
	local weak, weakSave, weakBody = person(1, A.x, A.z - 3, false)
	local strong, strongSave, strongBody = person(2, A.x, A.z + 3, true)
	Fight.onRivalHit = function(player, damage, by, ult)
		player.Character.human.Health -= Fight.defend(player, damage, Army.leaders[by], nil, by, ult)
	end
	local cloneHit = Army.onCloneHit
	Army.onCloneHit = function(...) cloneHits += 1 cloneHit(...) end
	local function put(player, x, z) Army.leaders[player].x, Army.leaders[player].z = x, z end
	local function tick() Fight.step(weak, weakSave, Fight.states[weak], 0.1) Fight.step(strong, strongSave, Fight.states[strong], 0.1) end
	-- the share of the full health that one hit takes
	local function hit(from, save, body, way)
		body.Health = body.MaxHealth
		local fight = Fight.states[from]
		fight.readyAt, fight.comboAt, fight.restUntil, fight.combo = {}, 0, 0, 0
		tick() Fight.swing(from, save, fight, way) task.wait(0.2)
		return (body.MaxHealth - body.Health) / body.MaxHealth
	end
	local ahead = Vector3.zAxis
	local before = { weakSave.coins, weakSave.xp, weakSave.power, next(weakSave.mastery) }
	local one = hit(weak, weakSave, strongBody, ahead) Fight.states[weak].swing = nil
	local two = hit(strong, strongSave, weakBody, -ahead) Fight.states[strong].swing = nil
	check("a new and a full grown player hit equally hard in the arena", math.abs(one - two) < 0.002 and one > 0.03, `{one} {two}`)
	check("hits there charge only the arena's own finishing move", Fight.states[weak].arena == A.charge and weakSave.power == 0, Fight.states[weak].arena)
	weakSave.power = 40 Fight.states[weak].arena = 100 strongBody.Health = strongBody.MaxHealth
	Fight.ult(weak, weakSave, Fight.states[weak], ahead) task.wait(3.2)
	local ult = 1 - strongBody.Health / strongBody.MaxHealth
	check("a finishing move there works and keeps the one saved up outside", weakSave.power == 40 and Fight.states[weak].arena == 0 and math.abs(ult - Config.Duel.mostUlt) < 0.01, ult)
	weakSave.power = 0
	check("nothing is won or lost", weakSave.coins == before[1] and weakSave.xp == before[2] and next(weakSave.mastery) == nil)
	Fight.states[weak].safeUntil = 0
	table.insert(Camps.list, { carrier = strong, state = "carried" })
	check("whoever carries a cage is left alone there", Camps.carriedBy(strong) ~= nil and hit(weak, weakSave, strongBody, ahead) == 0)
	table.clear(Camps.list)
	put(weak, A.x, A.z + A.r - 2) put(strong, A.x, A.z + A.r + 3)
	check("no hit over the wall, from inside", hit(weak, weakSave, strongBody, ahead) == 0)
	check("no hit over the wall, from outside", hit(strong, strongSave, weakBody, -ahead) == 0)
	-- clones of both, told to charge
	local units = {}
	for index, player in { weak, strong, weak, strong } do table.insert(units, Army.add({ owner = player, kind = "Brawler", hp = 60, damage = 9, x = A.x + index, z = A.z })) end
	put(weak, A.x, A.z - 3) put(strong, A.x, A.z + 3) Army.engage(weak, strong)
	for _ = 1, 40 do Army.step(0.1) end
	local out = true
	for _, unit in units do out = out and not Rules.inArena(unit.x, unit.z, A.wall - 0.5) end
	check("all clones stand outside and none of them fights", out and cloneHits == 0, cloneHits)
	for _, unit in units do check("  each is at the wall", (Vector3.new(unit.x - A.x, 0, unit.z - A.z)).Magnitude < A.r + A.wall + 12) end
	-- and out on the road all is as it was
	put(weak, A.x, A.z - 120) put(strong, A.x, A.z - 114)
	local road = hit(strong, strongSave, weakBody, -ahead)
	check("outside, levels count as before", road > one * 2, road)
	weakBody.Health, strongBody.Health = 1e9, 1e9 Army.engage(weak, strong)
	for _, unit in units do unit.x, unit.z = A.x, A.z - 117 end
	for _ = 1, 30 do Army.step(0.1) end
	check("outside, charging clones still join in", cloneHits > 0 or next(Army.units) == nil or #units > 0 and units[1].hits > 0, cloneHits)
	check("nobody is told who beat whom", (function() for _, each in Wire.sent do if each.name == "Kill" then return false end end return true end)())
end)
copy:Destroy()
if not ok then failed += 1 table.insert(log, "FAILED " .. tostring(problem)) end
return table.concat(log, "\n") .. `\n{failed} failed`
