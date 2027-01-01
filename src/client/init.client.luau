--!strict
-- Keys, the guide arrow, and the reactions (sound, shake, numbers) to what the server reports.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Ground = require(ReplicatedStorage.Shared.Ground)
local Paths = require(ReplicatedStorage.Shared.Paths)
local Powers = require(ReplicatedStorage.Shared.Powers)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Wire = require(ReplicatedStorage.Shared.Wire)
local Battle = require(script.Battle)
local Boat = require(script.Boat)
local Body = require(script.Body)
local Bars = require(script.Bars)
local Eye = require(script.Eye)
local Fighter = require(script.Fighter)
local Guide = require(script.Guide)
local Hud = require(script.Hud)
local Impact = require(script.Impact)
local Leaps = require(script.Leaps)
local Numbers = require(script.Numbers)
local PathWindow = require(script.PathWindow)
local PowerWindows = require(script.PowerWindows)
local ShopWindow = require(script.ShopWindow)
local Show = require(script.Show)
local Sounds = require(script.Sounds)
local Streak = require(script.Streak)
local Tips = require(script.Tips)
local TestMenu = require(script.TestMenu)
local Units = require(script.Units)
local Vfx = require(script.Vfx)
local Guard = require(script.Guard)
local Beasts = require(script.Beasts)

local player = Players.LocalPlayer
local act = Wire.get("Act")
local state: any = nil
local style = "Sword" -- also when the state has not come yet
local YELLOW = Color3.fromRGB(255, 215, 70)
local RED = Color3.fromRGB(255, 80, 80)
local GREEN = Color3.fromRGB(110, 235, 120)

local function rootPart(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Keys that are not about fighting: see Fighter for those.
UserInputService.InputBegan:Connect(function(input, processed)
	if processed or Fighter.key(input) then
		return
	end
	if input.KeyCode == Enum.KeyCode.G then
		PowerWindows.toggleMoves()
	elseif input.KeyCode == Enum.KeyCode.K then
		ShopWindow.toggle()
	elseif input.KeyCode == Enum.KeyCode.J then
		PathWindow.toggle()
	elseif input.KeyCode == Enum.KeyCode.T and Config.isTester(player) then
		TestMenu.toggle()
	elseif input.KeyCode == Enum.KeyCode.Z or input.KeyCode == Enum.KeyCode.DPadLeft then
		Hud.onOrder("follow")
	elseif input.KeyCode == Enum.KeyCode.V or input.KeyCode == Enum.KeyCode.DPadUp then
		Hud.onOrder("charge")
	elseif input.KeyCode == Enum.KeyCode.B or input.KeyCode == Enum.KeyCode.DPadRight then
		Hud.onOrder("retreat")
	elseif input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonY then
		Hud.toggle()
	elseif input.KeyCode == Enum.KeyCode.DPadDown then
		Hud.toggleSound()
	end
end)

Hud.onOrder = function(order)
	act:FireServer("Order", order)
	Sounds.play(if order == "charge" then "Charge" else "Follow", nil, 0.8)
	if order == "retreat" and state and state.order ~= order then
		Hud.say("Your soldiers head home!")
	end
	if order == "charge" then
		Eye.shake(0.25)
	end
end

-- Guide arrow -----------------------------------------------------------------------------
local marker = Instance.new("Part")
marker.Name = "GuideArrow"
marker.Size = Vector3.new(2.6, 2.6, 2.6)
marker.Color = YELLOW
marker.Material = Enum.Material.Neon
marker.Anchored, marker.CanCollide, marker.CanQuery, marker.CanTouch, marker.CastShadow =
	true, false, false, false, false
marker.Parent = workspace

local function homeDistance(root: BasePart): number
	local map = workspace:FindFirstChild("Map")
	local home = map and state and (map :: any).Homes:FindFirstChild(state.home)
	local at = home and home:GetAttribute("At") :: CFrame?
	return if at then (at.Position - root.Position).Magnitude else 0
end

local function goalAt(root: BasePart): Vector3?
	local map = workspace:FindFirstChild("Map")
	if
		not state
		or not map
		or state.goal == "none"
		or state.goal == "shop" -- a sign on the menu button leads there
	then
		return nil
	end
	local home = map:FindFirstChild("Homes") and (map :: any).Homes:FindFirstChild(state.home)
	if state.goal == "egg" then
		local egg = home and home:FindFirstChild("Egg") :: Model?
		local at = home and home:GetAttribute("At") :: CFrame?
		return if egg then egg:GetPivot().Position else at and at.Position
	elseif state.goal == "home" then
		local at = home and home:GetAttribute("At") :: CFrame?
		return at and at.Position
	end
	if state.goal == "gate" then
		for _, camp in (map :: any).Camps:GetChildren() do
			if camp:GetAttribute("State") == "gate" then
				return (camp:GetAttribute("At") :: CFrame).Position
			end
		end
	end
	for _, pod in workspace:GetChildren() do -- a pod to grab right here comes first
		local grab = pod.Name == "FrozenPod"
			and pod:FindFirstChild("Grab", true) :: ProximityPrompt?
		if
			grab
			and grab.Enabled
			and ((pod :: Model):GetPivot().Position - root.Position).Magnitude < 70
		then
			return (pod :: Model):GetPivot().Position
		end
	end
	local best, bestFar = nil, math.huge
	for _, camp in (map :: any).Camps:GetChildren() do
		local frame = camp:GetAttribute("At") :: CFrame?
		if not frame then
			continue
		end
		local at = frame.Position
		local far = (at - root.Position).Magnitude
		local status = camp:GetAttribute("State")
		if
			status == "guarded"
			and camp:GetAttribute("Level") == state.goalLevel
			and far < bestFar
		then
			best, bestFar = at, far
		end
	end
	return best
end

local shown: Vector3? = nil -- where the arrow is drawn
local walled: { Paths.Walled } = {}
-- Where the arrow goes, and the doorway of the own home if the way leads through it.
local function guideTo(root: BasePart): (Vector3?, Vector3?)
	local target = goalAt(root)
	local map = workspace:FindFirstChild("Map") :: any
	if not target or not map then
		return target, nil
	end
	if #walled < #Config.Homes + #Config.Places then
		table.clear(walled)
		for _, each in map.Homes:GetChildren() do
			local at = each:GetAttribute("At") :: CFrame?
			if at then
				local frame = at * CFrame.Angles(0, math.pi, 0) -- a home's open front is -Z
				table.insert(walled, { frame = frame, radius = Config.HomeSize / 2 })
			end
		end
		for _, each in map.Camps:GetChildren() do
			local at = each:GetAttribute("At") :: CFrame?
			if at then
				local radius = Rules.campRadius(each:GetAttribute("Level") :: number)
				table.insert(walled, { frame = at, radius = radius })
			end
		end
	end
	if Boat.seat() then
		return Rules.landing(root.Position, target), nil
	end
	local next_ = Paths.guide(root.Position, target, walled)
	local home = map.Homes:FindFirstChild(state.home)
	local at = home and home:GetAttribute("At") :: CFrame?
	if at then
		local door = (at * CFrame.new(0, 0, -Config.HomeSize / 2 - 8)).Position
		if ((next_ - door) * Vector3.new(1, 0, 1)).Magnitude < 1 then
			return Paths.guide(door, target, walled), Vector3.new(door.X, at.Y + 1, door.Z)
		end
	end
	return next_, nil
end

-- The arrow stays close enough to be seen and stands on the ground.
local ARROW_REACH = 110
local function onGround(root: BasePart, target: Vector3): Vector3
	local way = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z)
	if way.Magnitude > ARROW_REACH then
		target = root.Position + way.Unit * ARROW_REACH
		return Ground.point(target.X, target.Z)
	end
	return Vector3.new(target.X, math.max(target.Y, Ground.at(target.X, target.Z)), target.Z)
end

-- Clones only fight when told to charge: says so in a fight where they stand by, now and then.
local calledAt = -math.huge
local function callArmy()
	if not state or state.order == "charge" or os.clock() - calledAt < 40 then
		return
	end
	local ready = false
	for _, clone in state.clones do
		ready = ready or (clone.job == "army" and not clone.down)
	end
	if ready then
		calledAt = os.clock()
		Hud.say(
			if UserInputService.KeyboardEnabled
				then "Press V to charge: your soldiers join the fight!"
				else "Tap Charge: your soldiers join the fight!"
		)
	end
end

-- Reactions -------------------------------------------------------------------------------
local FX: { [string]: (any, any?) -> () } = {
	Say = function(line)
		Hud.say(line)
	end,
	No = function(line)
		Hud.say(line, RED)
		Sounds.play("No")
	end,
	Cloned = function(data)
		local map = workspace:FindFirstChild("Map")
		local home = map and (map :: any).Homes:FindFirstChild(data.home)
		local out = home and home:FindFirstChild("Out", true)
		if out then
			Units.puff(out.Position, Color3.fromRGB(120, 235, 255), 12, 1.6)
			Sounds.play("Clone", out.Position)
		end
	end,
	Power = function(value)
		Battle.setPower(value)
		if value >= 100 and not Streak.full then
			Streak.call("FINISHER READY!", YELLOW)
		end
		Streak.full = value >= 100
	end,
	Move = Show.move,
	Swing = Show.swing,
	Dash = Show.othersDash,
	Thrown = function(data)
		Show.thrown(data, function(root, way)
			if not Fighter.dashing and not Eye.filming then
				Eye.shake(0.5)
				Leaps.push(root, way, if data.soft then 30 else Powers.Combo.throw, 0.22)
				if data.up then -- high enough for whoever threw to follow
					root.AssemblyLinearVelocity += Vector3.new(0, data.up * 1.5, 0)
				elseif not data.soft then
					root.AssemblyLinearVelocity += Vector3.new(0, 26, 0)
				end
			end
		end)
	end,
	Level = function(data)
		task.delay(0.9, function() -- after what brought it
			Sounds.play("Upgraded")
			Hud.banner(`LEVEL {data.level}!`, "You hit harder and have more health", YELLOW)
		end)
	end,
	Mastery = function(data) -- a blow with the weapon has landed
		local rule = Powers.Mastery
		if state then
			state.mastery[data.style] = data.landed
			Battle.setMastery(Rules.mastery(state, style))
		end
		if data.level == rule.second then
			Sounds.play("Upgraded")
			local move = Powers.Moves[Powers.Styles[data.style].moves[2]]
			Hud.banner("NEW MOVE!", `{move.name} is open`, YELLOW)
		elseif data.level == rule.cheap then
			Sounds.play("Upgraded")
			Hud.banner(`MASTERY {data.level}!`, "Your moves cost less energy now", YELLOW)
		elseif data.level then
			Streak.call(`MASTERY {data.level}!`, YELLOW)
		end
	end,
	Quest = function(data)
		local quest = Config.Quest
		task.delay(if data.done then 1.2 else 3, function() -- after the banner of what caused it
			if data.done then
				Sounds.play("Coins")
				Sounds.play("Cleared")
				Hud.banner("QUEST DONE!", `+{quest.reward} coins. Open an egg at home!`, GREEN)
			else
				Sounds.play("Upgraded")
				Hud.banner(
					"NEW QUEST!",
					`Beat {quest.camps} camps. Reward: {quest.reward} coins`,
					YELLOW
				)
			end
		end)
	end,
	Egg = function(data)
		local shell = data.nest and data.nest:FindFirstChild("Shell") :: Model?
		if not shell then
			return
		end
		local rest, begun, beat = shell:GetPivot(), os.clock(), 0
		local foot = rest * CFrame.new(0, -3, 0)
		local color = (Config.Mutations :: any)[data.mut].color
		repeat -- rocks on its foot, harder and harder
			local share = (os.clock() - begun) / Config.Egg.hatch
			local lean = math.sin(os.clock() * (18 + share * 16)) * (0.06 + share * 0.2)
			shell:PivotTo(foot * CFrame.Angles(0, 0, lean) * foot:ToObjectSpace(rest))
			if share * 4 > beat then
				beat += 1
				Sounds.play("BoxShake", rest.Position)
			end
			RunService.Heartbeat:Wait()
		until os.clock() - begun > Config.Egg.hatch
		shell:PivotTo(rest)
		Sounds.play("BoxOpen", rest.Position)
		Units.puff(rest.Position, Color3.fromRGB(255, 244, 220), 20, 1.8)
		Units.puff(rest.Position, color, 20, 2.2)
		for _, piece in shell:GetChildren() do -- gone for a moment, then the nest has a new one
			(piece :: BasePart).Transparency = 1
		end
		task.wait(1.6)
		for _, piece in shell:GetChildren() do
			(piece :: BasePart).Transparency = 0
		end
	end,
	Ult = Show.ult,
	TestHelp = TestMenu.help,
	Picked = function(name)
		Hud.say(name .. "!", GREEN)
		Sounds.play("Style")
	end,
	Shop = function()
		ShopWindow.open()
	end,
	Bought = function(name)
		local weapon = Powers.Styles[name]
		ShopWindow.bought(name)
		Sounds.play("Upgraded")
		Sounds.play("Cleared")
		local move = Powers.Moves[weapon.moves[1]].name
		if not Fighter.armed then -- the first one: out of the shop, to see it in the hand
			task.wait(0.9)
			ShopWindow.close()
		end
		if not ShopWindow.shown() then -- there the card says it
			Hud.banner(
				string.upper(weapon.weapon) .. "!",
				`Yours now, with the move {move}`,
				weapon.hot
			)
		end
	end,
	Upgraded = function(name)
		ShopWindow.bought(name)
		if not ShopWindow.shown() then
			Hud.say((Config.Upgrades :: any)[name].name .. "!", GREEN)
		end
		Sounds.play("Upgraded")
	end,
	Hits = function(hits, heavy)
		callArmy()
		local root, character = rootPart(), player.Character
		if not root or not character then
			return
		end
		local still = GuiService.ReducedMotionEnabled
		local info = Powers.Styles[style]
		local plain = math.max(state and state.hit or 1, 1)
		local last, launch, spike, first = heavy == "throw", false, false, nil :: Vector3?
		if heavy == true and not still then
			Units.freeze(hits)
		end
		Units.struck(hits, last)
		for index, hit in hits do
			local at = Ground.point(hit.x, hit.z, (if hit.big then 7 else 3) + (hit.up or 0))
			local way = (at - root.Position) * Vector3.new(1, 0, 1)
			way = if way.Magnitude > 0.5 then way.Unit else root.CFrame.LookVector
			first = first or at
			launch, spike = launch or hit.launch == true, spike or hit.spike == true
			local strong = math.clamp(hit.damage / plain, 0.4, 6)
			if hit.id then
				Units.pushed(hit.id, way * (8 + math.min(strong, 4) * 5))
			end
			local rival = hit.user and Show.rootOf(hit.user)
			if rival then
				Vfx.blink(rival.Parent :: Model, RED, 0.2)
			end
			if index <= 8 then
				Impact.hit(hit, at, way, info.glow, strong, index)
			end
			Numbers.hit({
				key = hit.id or hit.user,
				damage = hit.damage,
				at = at + Vector3.yAxis * (if hit.big then 5 else 3),
				way = way,
				last = last,
				crit = hit.crit,
				kill = hit.kill,
				strong = strong,
			})
			if hit.hurl then
				Streak.call("GIANT THROW!", Color3.fromRGB(255, 150, 60))
				Vfx.hoop(at, way, 5, Color3.new(1, 1, 1), 0.3)
			end
			if hit.counter and index == 1 then
				Streak.call("COUNTER!", Color3.fromRGB(150, 240, 255))
			end
		end
		if hits[1].crash then
			return -- part of a hit that has counted already
		end
		local sum = 0
		for _, hit in hits do
			sum += hit.damage
		end
		Streak.hit(Fighter.kind, 1, sum)
		Hud.fight()
		Tips.fight()
		local strong = last or launch or spike or heavy == true
		if not still then
			-- the blow is felt in the arms: everything stops for a blink
			Body.stop(character, if strong then 0.07 else 0.035)
		end
		Eye.shake(if strong then 0.28 else 0.12)
		-- a row climbs, hit by hit
		local step = tonumber(string.match(Fighter.kind, "^row(%d)")) or 1
		Sounds.play(
			if Fighter.hand ~= "weapon" or style == "Giant" then "HitPunch" else "Hit",
			nil,
			nil,
			0.92 + step * 0.07 + math.min(Streak.count(), 40) * 0.004
		)
		if last and first then
			Impact.ground(first, 4, 10)
		end
		if launch then
			Streak.call("LAUNCH!", Color3.fromRGB(255, 236, 170))
			Sounds.play("Launch", first, 0.2)
		elseif spike then
			Streak.call("SPIKE!", Color3.fromRGB(255, 150, 60))
		end
	end,
	Arcs = Units.arcs,
	Tell = Units.tell,
	Clones = function(list)
		for _, each in list do
			Numbers.clones(each.damage, Ground.point(each.x, each.z, 6))
		end
	end,
	Joint = function(data)
		Units.leap(data.ids)
		Streak.call(if data.pass then "CLONE PASS!" else "TEAM HIT!", Color3.fromRGB(130, 206, 255))
	end,
	Pose = function(data)
		local root = Show.rootOf(data.user)
		if root then
			Body.act(root.Parent :: Model, data.name, Vector3.new(data.dx, 0, data.dz))
			if data.name == "Flip" then
				Vfx.rings(root.Position)
			end
		end
	end,
	Blocked = function(data)
		Show.blocked(data, false)
		if data.user == player.UserId then
			Battle.guard(data.left)
			Eye.shake(0.3)
		end
	end,
	Perfect = function(data)
		Show.blocked(data, true)
		if data.user == player.UserId then
			Units.slow(Vector3.new(data.x, 0, data.z), 24, 0.45)
			Streak.call("PERFECT BLOCK!", Color3.fromRGB(150, 240, 255))
		end
	end,
	Dizzy = function(data)
		Impact.dizzy(data.id, data.seconds)
	end,
	ArrowBack = function(data)
		local root, view = Show.rootOf(data.user), Units.views[data.id]
		if root and view then
			local from, to = root.Position + Vector3.yAxis, Ground.point(view.x, view.z, 3)
			local arrow = Vfx.sliver(
				CFrame.lookAt(from, to),
				Vector3.new(0.4, 0.4, 5),
				Color3.fromRGB(150, 240, 255),
				0.3
			)
			Vfx.tween(arrow, 0.15, { CFrame = CFrame.lookAt(to, to + (to - from)) })
		end
		if data.user == player.UserId then
			Fighter.kind = "arrow"
			Streak.call("ARROW BACK!", Color3.fromRGB(150, 240, 255))
		end
	end,
	GuardBreak = function(data)
		local root = Show.rootOf(data.user)
		if root then
			Body.act(root.Parent :: Model, "Reel", root.CFrame.LookVector)
			Vfx.streaks(
				{ hot = Color3.new(1, 1, 1), glow = Color3.fromRGB(120, 200, 255) },
				root.Position,
				7,
				12
			)
			Sounds.play("Crash", root.Position)
		end
		if data.user == player.UserId then
			Fighter.block(false)
			Battle.guard(0)
			Streak.call("GUARD BROKEN!", RED)
			Eye.shake(0.8)
		end
	end,
	Dodge = function(data)
		local root = Show.rootOf(data.user)
		if not root then
			return
		end
		Show.ghostOf(root.Parent :: Model, Color3.fromRGB(150, 240, 255), 0.5)
		if data.user == player.UserId then
			Units.slow(root.Position, 26, 0.8)
			Streak.call("PERFECT DODGE!", Color3.fromRGB(150, 240, 255))
			Sounds.play("Perfect", nil, 0.1, 0.8)
		end
	end,
	Broken = function(data)
		local at = Ground.point(data.x, data.z, 6)
		if (at - workspace.CurrentCamera.CFrame.Position).Magnitude > 160 then
			return
		end
		Bars.broken()
		Impact.dizzy(data.id, Powers.Broken.seconds)
		Vfx.nova({ hot = Color3.new(1, 1, 1), glow = YELLOW }, at, 16, 24)
		Impact.ground(at, 9, 16)
		Eye.shake(1)
		Sounds.play("Crash", at)
		Streak.call("BOSS STUNNED! HIT IT!", YELLOW)
	end,
	Beast = function(data)
		local me = rootPart()
		local mark = data.marks[1]
		if data.name and me and mark then
			local far = (me.Position - Ground.point(mark.x, mark.z)).Magnitude
			if far < 90 then
				Hud.banner(string.upper(data.name) .. "!", "Run out of the red marks!", RED, true)
			end
		end
		Units.beastMove(data, function(at)
			local root = rootPart()
			local far = if root then (root.Position - at).Magnitude else math.huge
			Eye.shake(math.clamp(1.6 - far / 80, 0, 1.3))
			Sounds.play("BossSlam", at)
		end)
	end,
	Clash = function(data)
		Show.clash(data)
		local root = rootPart()
		if root and table.find(data.users, player.UserId) then
			Eye.shake(0.5)
			local away = (root.Position - Vector3.new(data.x, root.Position.Y, data.z))
				* Vector3.new(1, 0, 1)
			if away.Magnitude > 0.1 and not Fighter.dashing then
				-- against a guard the player stays nearly in place, or a camp would push them out
				local hard = if #data.users > 1 then Config.Clash.push else Config.Clash.push * 0.4
				Leaps.push(root, away.Unit, hard, 0.14)
			end
		end
	end,
	Kill = function(data)
		local at = Ground.point(data.x, data.z, 4)
		Hud.pop("+" .. data.coins, at + Vector3.yAxis * 3, YELLOW)
		Hud.earned(data.coins, data.xp)
		Impact.coins(at, if data.boss then 14 else 4)
		if data.own then
			Streak.knockout(Fighter.kind)
		end
		if data.boss then
			Units.cheer(player.UserId)
			Eye.shake(0.6)
			if not Eye.filming then -- a finishing move has its own
				Show.freeze()
			end
		end
	end,
	Hurt = function(data)
		callArmy()
		local root = rootPart()
		local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not root or not human then
			return
		end
		local share = data.damage / math.max(human.MaxHealth, 1)
		local way = if data.x
			then (root.Position - Vector3.new(data.x, root.Position.Y, data.z))
			else Vector3.zero
		way = if way.Magnitude > 0.1 then way.Unit else -root.CFrame.LookVector
		Eye.shake(0.25 + math.min(share, 0.5) * 1.4)
		Battle.hurt(share, if data.x then way else nil)
		Numbers.hurt(data.damage, root.Position + Vector3.yAxis * 3, share)
		Hud.fight()
		Streak.hurt()
		local character = root.Parent :: Model
		Vfx.blink(character, RED, 0.18)
		if Body.doing(character) == nil then
			Body.act(character, "Flinch", way)
		end
		Sounds.play("Hurt", nil, 0.15)
	end,
	Coins = function(value)
		Hud.say("+" .. value .. " coins", YELLOW)
		Sounds.play("Coins")
	end,
	Cleared = function(data)
		local root = rootPart()
		if root and not Eye.filming then -- the last blow of a camp hangs in the air
			Units.slow(root.Position, 60, 0.7)
		end
		Units.cheer(player.UserId)
		Sounds.play("Cleared")
		Hud.earned(data.coins, data.xp)
		Hud.banner(
			"CAMP CLEARED!",
			if data.unlocked
				then `Unlocked: {data.unlocked}!  +{data.coins} coins`
				else `+{data.coins} coins. Grab the crate!`,
			YELLOW
		)
	end,
	Grabbed = function(name)
		Sounds.play("Grab")
		Eye.shake(0.4)
		Hud.banner("RUN HOME!", `You have a {name}`, RED, true)
	end,
	Dropped = function()
		Sounds.play("Drop")
		Hud.say(`Crate dropped! Anybody can take it. {Config.DropSeconds} seconds!`, RED, 4)
	end,
	Raid = function(data)
		Sounds.play(if data.bad then "Drop" else "Grab")
		Eye.shake(0.4)
		Hud.banner(data.title, data.text, if data.bad then RED else YELLOW)
	end,
	RaidWon = function(data)
		Sounds.play("Cleared")
		Units.cheer(player.UserId)
		Hud.banner(
			"RAID WON!",
			string.format(
				"%d:%02d min  +%d coins",
				data.seconds // 60,
				data.seconds % 60,
				data.coins
			),
			YELLOW
		)
	end,
	Key = function(data)
		Sounds.play("Cleared")
		Hud.banner("CRATE AT THE GATE!", `You have {data.keys} for raids`, GREEN)
	end,
	Trained = function()
		Sounds.play("Upgraded")
	end,
	SoldierLevel = function(data)
		Hud.say(`{(Config.Kinds :: any)[data.kind].name} is level {data.level} now!`, YELLOW)
	end,
	Opened = function(data)
		local at = Ground.point(data.x, data.z, 4)
		local color = (Config.Mutations :: any)[data.mut].color
		Units.puff(at, Color3.fromRGB(190, 235, 255), 18, 1.6)
		Units.puff(at, color, 18, 2)
		if data.user == player.UserId then
			Sounds.play("Opened")
			Eye.shake(0.6)
			Hud.banner(
				string.upper(data.name) .. "!",
				if data.out
					then `takes the place of a {data.out}  +{data.coins} coins`
					elseif data.coins > 0 then `No room, so it became {data.coins} coins`
					elseif data.job == "home" then "waits at home"
					else "fights at your side",
				color
			)
		end
	end,
}

Wire.get("Fx").OnClientEvent:Connect(function(name: string, data: any, more: any?)
	if FX[name] then
		FX[name](data, more)
	end
end)

Show.film = function(on)
	Eye.filming = on
	Hud.film(on)
end
Show.shout = Hud.shout
Show.shake = Eye.shake
Leaps.onFlip = function()
	Tips.used("Flip")
end
-- A new rank of the row: a ring in its colour runs out from the player.
Streak.onRank = function(rank, color)
	local root = rootPart()
	if root and not Eye.filming then
		Vfx.hoop(root.Position - Vector3.yAxis * 2, Vector3.yAxis, 8, color, 0.4)
		Sounds.play("Perfect", nil, 0.2, 0.9 + rank * 0.12) -- each rank rings higher
	end
end
Units.onSpiked = function(at)
	Impact.ground(at, 6, 14)
	Vfx.cracks({ hot = Color3.new(1, 1, 1), glow = Color3.fromRGB(255, 150, 60) }, at, 7, 5)
	Sounds.play("Slam", at, 0.1)
	Eye.shake(0.6)
end
Eye.start()
Impact.start()
Leaps.start()
Fighter.start()
Hud.start()
Beasts.onStep = function(at, weight) -- you feel a boss walk before you see it
	local root = rootPart()
	local far = if root then (root.Position - at).Magnitude else math.huge
	Eye.shake(math.clamp(0.4 - far / 160, 0, 0.35) * weight)
	Sounds.play("BossStep", at, 0.12)
	Units.puff(at + Vector3.yAxis * 0.5, Color3.fromRGB(150, 128, 104), 5, 1.6 * weight)
	Units.hop(at, 20, 0.9 * weight)
end
Units.start()
Guard.start()
Wire.get("State").OnClientEvent:Connect(function(now)
	state = now
	style = now.style
	Fighter.style, Fighter.carrying = now.style, now.carrying
	Fighter.armed = Rules.armed(now)
	Tips.armed = Fighter.armed
	Streak.full = now.power ~= nil and now.power >= 100
	Hud.update(now)
end)
task.spawn(function()
	repeat -- the server may still be loading this player's save
		act:FireServer("Ready")
		task.wait(1)
	until state
end)
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false) -- Battle draws its own bar
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, UserInputService.KeyboardEnabled)
end)

local target: Vector3? = nil
local doorway: Vector3? = nil
-- The way is worked out beside the game, a few milliseconds a frame: the first look at a big map
-- would stop a phone otherwise.
local thinkSince = 0
Paths.breathe = function()
	if os.clock() - thinkSince > 0.004 then
		task.wait()
		thinkSince = os.clock()
	end
end
-- Is a camp with guards this close?
local function campNear(at: Vector3, within: number): boolean
	local map = workspace:FindFirstChild("Map")
	local camps = map and map:FindFirstChild("Camps")
	for _, camp in if camps then camps:GetChildren() else {} do
		local spot = camp:GetAttribute("At")
		if
			typeof(spot) == "CFrame"
			and camp:GetAttribute("State") == "guarded"
			and ((spot.Position - at) * Vector3.new(1, 0, 1)).Magnitude < within
		then
			return true
		end
	end
	return false
end
task.spawn(function()
	while true do
		task.wait(0.25)
		local root = rootPart()
		if root then
			thinkSince = os.clock()
			local seen, door = guideTo(root)
			target, doorway = seen and onGround(root, seen), door
			if not target or not shown or (target - shown).Magnitude > 150 then
				shown = target
			end
			Sounds.music(
				if Units.bossNear(root.Position, 110)
					then "Boss"
					elseif campNear(root.Position, 95) then "Battle"
					elseif homeDistance(root) > 75 then "Island"
					else "Home"
			)
		end
	end
end)
RunService:BindToRenderStep("CloneArmy", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local root = rootPart()
	if root and target and shown and not Eye.filming then
		-- at the own home the way bends through the open front
		Guide.draw(root.Position, if doorway then { doorway, shown } else { shown }, dt)
	else
		Guide.hide()
	end
	local close = target and root and (target - root.Position).Magnitude < 26
	marker.Transparency = if target
			and not Eye.filming
			and not (close and state.goal == "camp")
		then 0
		else 1
	if target and shown then
		shown = shown:Lerp(target, 1 - math.exp(-dt * 7)) -- glides from spot to spot
		marker.CFrame = CFrame.new(
			shown
				+ Vector3.new(
					0,
					(if state and state.goal == "egg" then 11 else 13)
						+ math.sin(os.clock() * 4) * 1.2,
					0
				)
		) * CFrame.Angles(math.rad(45), os.clock() * 2, math.rad(45))
	end
end)
