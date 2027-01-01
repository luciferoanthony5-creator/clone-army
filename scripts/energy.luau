-- Energy, as the server counts it: dashes in a row until it is empty, then a move that must be refused, then
-- one that works again after a rest; the same with jumps in the air; and that the second move has to be learned. In Play mode (about 40 s): node scripts/steps.js "bot scripts/energy.luau 40"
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
	act:FireServer("Test", "reset") task.wait(1)
	local way = Vector3.zAxis
	local function move(slot) local had = moves act:FireServer("Move", slot, way) task.wait(0.4) return moves > had end
	note((if not move(1) then "ok" else "FAILED") .. " without a weapon there are no moves")
	act:FireServer("Test", "style sword") task.wait(0.5)
	note((if move(1) and not move(2) then "ok" else "FAILED") .. " the first weapon brings its first move, the second has to be learned")
	act:FireServer("Test", "unlock") act:FireServer("Test", "mastery 3") task.wait(11) -- full
	local both = move(1) and move(2)
	note((if both then "ok" else "FAILED") .. " both moves from full energy")
	-- 60 are left and a little comes back: five dashes use it up
	for _ = 1, 5 do act:FireServer("Dash", way) task.wait(Powers.Dash.cooldown + 0.05) end
	act:FireServer("Style", "Archer") task.wait(0.3) -- its moves are not waiting, so only energy can refuse
	note((if not move(2) then "ok" else "FAILED") .. " too little energy refuses a move")
	task.wait(3)
	note((if move(2) then "ok" else "FAILED") .. " it comes back by itself")
	task.wait(9)
	for _ = 1, 7 do act:FireServer("Pose", "Flip", way) task.wait(0.2) end
	act:FireServer("Style", "Wizard") task.wait(0.1)
	note((if not move(1) then "ok" else "FAILED") .. " jumps in the air use it up too")
	note("end")
end)
return "started"
