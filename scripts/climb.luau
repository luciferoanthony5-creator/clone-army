-- Can the mountains be flown over with the double jump and the dash? Goes to two spots before each of them, far from the
-- trails, and jumps and dashes across for 9 s. In Play mode (about 75 s):
--   node scripts/steps.js "bot scripts/climb.luau 120"
local shared = game.ReplicatedStorage.Shared
local Config, Rules, Powers, Ground = require(shared.Config), require(shared.Rules), require(shared.Powers), require(shared.Ground)
local player, run = game.Players.LocalPlayer, game:GetService("RunService")
local log = {}
local function note(line) table.insert(log, line) workspace:SetAttribute("BotLog", table.concat(log, "\n")) end
local function spots(wall, away) -- outside the mountain on one side, with the way across
	local found = {}
	for x = -Config.Wide, Config.Wide, 24 do
		for z = -Config.Deep, Config.Deep, 24 do
			local gap = Rules.gapTo(wall, x, z)
			if gap > 7 and gap < 16 and Rules.trailGap(wall, x, z) > away and Rules.gapTo(Config.Sea, x, z) > 10 then
				local dx, dz = Rules.gapTo(wall, x + 4, z) - gap, Rules.gapTo(wall, x, z + 4) - gap
				local way = -Vector3.new(dx, 0, dz)
				if way.Magnitude > 0.5 then table.insert(found, { at = Vector3.new(x, 0, z), way = way.Unit }) end
			end
		end
	end
	return found
end
task.spawn(function()
	for _, wall in Config.Barriers do
		if not wall.tall then continue end
		local all, away = {}, 110
		while #all == 0 and away > 15 do all = spots(wall, away) away -= 20 end
		note(`{wall.name}: {#all} spots {away + 20} from a trail, {wall.tall} tall`)
		for pick = 1, math.min(2, #all) do
			local spot = all[math.max(1, pick * #all // 3)]
			local character = player.Character
			local root, human = character.HumanoidRootPart, character.Humanoid
			root.Anchored = true character:PivotTo(CFrame.new(spot.at + Vector3.yAxis * 150)) task.wait(2.5)
			character:PivotTo(CFrame.lookAlong(Ground.point(spot.at.X, spot.at.Z, 4), spot.way)) root.Anchored = false task.wait(0.6)
			local energy, flipAt, dashAt, walkAt, flips = Powers.Energy.most, 0, 0, 0, 0
			local spare = 0 -- what is left until the next landing
			local begun, deepest, high, clock = os.clock(), 0, 0, os.clock()
			while os.clock() - begun < 9 do
				run.PreSimulation:Wait()
				local now = os.clock()
				energy = math.min(Powers.Energy.most, energy + (now - clock) * Powers.Energy.refill) clock = now
				if now > walkAt then walkAt = now + 0.5 human:MoveTo(root.Position + spot.way * 200) end
				if human.FloorMaterial ~= Enum.Material.Air and human:GetState() == Enum.HumanoidStateType.Running and now - flipAt > 0.2 then flipAt = now spare = 2 root.AssemblyLinearVelocity = spot.way * 20 + Vector3.yAxis * Powers.Air.jump
				elseif human:GetState() ~= Enum.HumanoidStateType.Running and now - flipAt > 0.3 and root.AssemblyLinearVelocity.Y < 5 and spare > 0 and energy >= Powers.Air.energy then
					energy -= Powers.Air.energy flipAt = now flips += 1
					spare -= 1
					if spare == 0 then dashAt = now -- first the double jump, then the dash
					else root.AssemblyLinearVelocity = spot.way * 20 + Vector3.yAxis * Powers.Air.jump end
				end
				if now - dashAt < Powers.Dash.glide then
					root.AssemblyLinearVelocity = spot.way * (Powers.Dash.glideSpeed + Powers.Dash.glideEnd) / 2
				end
				deepest = math.min(deepest, Rules.gapTo(wall, root.Position.X, root.Position.Z))
				high = math.max(high, root.Position.Y)
			end
			local far = (root.Position - spot.at) * Vector3.new(1, 0, 1)
			note(string.format("%s %d: %d studs across of %d, deepest %d in, highest %d, %d flips, %s", wall.name or "mountain", pick, far:Dot(spot.way), (wall.half or 0) * 2, -deepest, high, flips, if far:Dot(spot.way) > (wall.half or 0) * 1.6 then "OVER IT" else "held"))
		end
	end
	note("end")
end)
return "started"
