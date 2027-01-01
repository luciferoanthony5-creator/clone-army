-- Energy, as the server counts it: dashes in a row until it is empty, then a move that must be refused, then
-- one that works again after a rest. In Play mode (about 15 s): node scripts/steps.js "bot scripts/energy.luau 40"
local shared = game.ReplicatedStorage.Shared
local Powers = require(shared.Powers)
local act, fx, stateOf = game.ReplicatedStorage.Remotes.Act, game.ReplicatedStorage.Remotes.Fx, game.ReplicatedStorage.Remotes.State
local log, moves, state = {}, 0, nil
local function note(line) table.insert(log, line) workspace:SetAttribute("BotLog", table.concat(log, "\n")) end
stateOf.OnClientEvent:Connect(function(now) state = now end)
fx.OnClientEvent:Connect(function(name) if name == "Move" then moves += 1 end end)
act:FireServer("Ready")
task.spawn(function()
	repeat task.wait() until state
	act:FireServer("Style", "Sword") task.wait(11) -- full
	local way = Vector3.zAxis
	local function move(slot) local had = moves act:FireServer("Move", slot, way) task.wait(0.4) return moves > had end
	local both = move(1) and move(2)
	note((if both then "ok" else "FAILED") .. " both moves from full energy")
	-- 60 are left and a little comes back: five dashes use it up
	for _ = 1, 5 do act:FireServer("Dash", way) task.wait(Powers.Dash.cooldown + 0.05) end
	act:FireServer("Style", "Archer") task.wait(0.3) -- its moves are not waiting, so only energy can refuse
	note((if not move(2) then "ok" else "FAILED") .. " too little energy refuses a move")
	task.wait(3)
	note((if move(2) then "ok" else "FAILED") .. " it comes back by itself")
	note("end")
end)
return "started"
