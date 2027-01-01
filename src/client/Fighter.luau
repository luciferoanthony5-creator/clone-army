--!strict
-- The player's own attacks: keys and buttons, whom they aim at, and which kind of hit comes out. The
-- screen shows an attack at once and tells the server, which decides what it hits (server/Fight).
--   tap: the next hit of the row. The fourth: walking forward a stab, back an uppercut, else a spin.
--   hold: gathers a heavy hit that throws up. In the air: hits that keep both up, or a slam.
--   on a touch screen: tap anywhere, hold anywhere.
--   a dash goes where the player walks: A or D and the dash key is a dash to the side.
--   out of a dash or a run: a hit of its own. C: block; just in time it turns the blow away.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Ground = require(ReplicatedStorage.Shared.Ground)
local Powers = require(ReplicatedStorage.Shared.Powers)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Wire = require(ReplicatedStorage.Shared.Wire)
local Battle = require(script.Parent.Battle)
local Body = require(script.Parent.Body)
local Eye = require(script.Parent.Eye)
local Hud = require(script.Parent.Hud)
local Leaps = require(script.Parent.Leaps)
local Show = require(script.Parent.Show)
local Sounds = require(script.Parent.Sounds)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local Units = require(script.Parent.Units)

local Fighter = {}
Fighter.style = "Sword"
Fighter.carrying = false
Fighter.hand = "fists" :: Powers.Hand
Fighter.armed = false -- has a weapon at all
Fighter.dashing = false -- in the middle of a dash cut
Fighter.kind = "" -- of the last hit, for the counter

local player = Players.LocalPlayer
local act = Wire.get("Act")
local swungAt, swungWait, row = 0, 0, 0 -- the last plain hit, the wait after it, its place in the row
local dashAt, leapAt = -9, -9
local held, heldAt, gathering = false, 0, false
local blocking = false
local locked: number? = nil -- a guard's id
local early: { slot: string, at: number }? = nil -- a key pressed a little too soon
local EARLY = 0.3

local function rootPart(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- The player's body, when it may fight: alive, hands free, not in the middle of a film.
function Fighter.body(): (BasePart?, Humanoid?)
	local root = rootPart()
	local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if
		not root
		or root.Anchored
		or not human
		or human.Health <= 0
		or Fighter.dashing
		or human.SeatPart -- at the helm
		or Fighter.carrying
	then
		return nil, nil
	end
	return root, human
end
local fighter = Fighter.body

-- Aim ----------------------------------------------------------------------------------------

-- Another player to fight: in front, and nearer than the nearest guard, so that friends beside
-- someone at a camp are not aimed at.
local function rivalAhead(root: BasePart, look: Vector3, reach: number, foe: any): Vector3?
	local at = root.Position
	if Rules.inTown(at.X, at.Z) then
		return nil
	end
	local inside = Rules.inArena(at.X, at.Z)
	local least = reach
	if foe then
		least = math.min(least, Vector3.new(foe.x - at.X, 0, foe.z - at.Z).Magnitude)
	end
	local best: Vector3? = nil
	for _, other in Players:GetPlayers() do
		local body = other ~= player and other.Character
		local spot = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
		local human = body and body:FindFirstChildOfClass("Humanoid")
		if spot and human and human.Health > 0 and not human.SeatPart then
			local to = (spot.Position - at) * Vector3.new(1, 0, 1)
			if
				to.Magnitude < least
				and (to.Magnitude < 4 or to.Unit:Dot(look) > 0.5)
				and not Rules.inTown(spot.Position.X, spot.Position.Z)
				and Rules.inArena(spot.Position.X, spot.Position.Z) == inside
			then
				best, least = spot.Position, to.Magnitude
			end
		end
	end
	return best
end

local function lockedView(root: BasePart, reach: number): any
	local view = locked and Units.views[locked]
	if not view then
		locked = nil
		return nil
	end
	local far = (Vector3.new(view.x, root.Position.Y, view.z) - root.Position).Magnitude
	if far > 70 then
		locked = nil
	end
	return if far <= reach then view else nil
end

local function foeNear(root: BasePart, reach: number): any
	return lockedView(root, reach)
		or Units.nearestFoe(
			root.Position.X,
			root.Position.Z,
			reach,
			true,
			player:GetAttribute("Rival") :: number?
		)
end

-- Turns toward the nearest guard, so it works the same with a thumb or a mouse.
local function aimAt(root: BasePart, reach: number): (Vector3, any)
	local way = (root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	local foe = foeNear(root, reach)
	local rival = if locked then nil else rivalAhead(root, way, reach, foe)
	if rival then
		foe = { x = rival.X, z = rival.Z, y = rival.Y, info = {} }
	end
	if foe then
		local to = Vector3.new(foe.x - root.Position.X, 0, foe.z - root.Position.Z)
		if to.Magnitude > 0.5 then
			way = to.Unit
			root.CFrame = CFrame.lookAt(root.Position, root.Position + way)
		end
	end
	return way, foe
end

local function heightOf(foe: any): number
	if foe.y then -- another player
		return math.max(0, foe.y - Ground.at(foe.x, foe.z) - 3)
	end
	return Units.heightOf(foe)
end

-- Tab-less locking: the key takes the nearest, then the next one round, and lets go after the last.
local seen: { [number]: true } = {}
local function lock()
	local root = rootPart()
	if not root then
		return
	end
	local best, least = nil, 60
	for id, view in Units.views do
		local far = (Vector3.new(view.x, root.Position.Y, view.z) - root.Position).Magnitude
		if view.info.owner == 0 and not seen[id] and far < least then
			best, least = id, far
		end
	end
	if best then
		locked = best
		Tips.used("lock")
		seen[best] = true
		Sounds.play("Click")
	else
		locked = nil
		table.clear(seen)
		Sounds.play("Window")
	end
end

-- Plain hits -----------------------------------------------------------------------------------

local function sizeOf(): number
	return if player.Character then math.max(1, player.Character:GetScale()) else 1
end

local falling = false
-- From high up: straight down with the blade first. The hit comes with the ground.
local function slam(root: BasePart, high: number)
	falling = true
	local character = root.Parent :: Model
	local dive = high > 13
	local name = if dive then "Dive" else "Fall"
	Body.act(character, name, root.CFrame.LookVector)
	Leaps.drop()
	Leaps.stop()
	Sounds.play(
		if Fighter.hand ~= "weapon" or Fighter.style == "Giant" then "GiantSwing" else "Swing",
		nil,
		nil,
		0.7
	)
	local begun = os.clock()
	local link: RBXScriptConnection
	link = RunService.PreSimulation:Connect(function()
		if not root.Parent or not falling or os.clock() - begun > 1.5 then
			link:Disconnect()
			falling = false
			Body.release(character, name)
			return
		end
		local now = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(now.X * 0.9, -125, now.Z * 0.9)
	end)
end

Leaps.onLand = function(fell: number)
	local root = rootPart()
	if not falling or not root then
		return
	end
	falling = false
	local character = root.Parent :: Model
	Body.release(character, "Fall")
	Body.release(character, "Dive")
	local way = (root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	swungAt = os.clock()
	swungWait = Powers.Styles[Fighter.style].attack.cooldown * Powers.Hits.slam.wait
	Fighter.kind = "slam"
	Tips.used("slam")
	Show.special("slam", Fighter.style, root, way, sizeOf(), fell)
	Eye.shake(0.45)
	act:FireServer("Swing", way, "slam")
end

local function endGather()
	if gathering then
		gathering = false
		if player.Character then
			Body.release(player.Character, "Gather")
		end
	end
end

-- Which kind of hit it is now. `last`: the row is at its end.
local function pick(root: BasePart, human: Humanoid, way: Vector3, foe: any, last: boolean): string?
	local now = os.clock()
	local _, look = Powers.plain(Fighter.style, Fighter.hand)
	if Powers.Styles[look].far then
		return nil
	end
	if Leaps.airborne() and Leaps.height(root) > 2.5 then
		return if last then "spike" else "air"
	elseif now - dashAt < 0.55 then
		dashAt = -9
		return "dash"
	end
	local move = human.MoveDirection
	if last then
		local along = if move.Magnitude > 0.1 then move.Unit:Dot(way) else 0
		return if along > 0.6 then "stab" elseif along < -0.45 then "up" else nil
	elseif
		row == 0
		and now - leapAt > 1.35
		and human.WalkSpeed > 28 -- the open run
		and root.AssemblyLinearVelocity.Magnitude > 24
		and foe
	then
		leapAt = now
		return "leap"
	end
	return nil
end

-- Nothing in the hands: no hit, and now and then a word on how to fight again.
local emptyAt = -99
local function empty(): boolean
	if Fighter.hand ~= "empty" then
		return false
	end
	if os.clock() - emptyAt > 5 then
		emptyAt = os.clock()
		local input = UserInputService.PreferredInput
		Battle.refuse("fists")
		Hud.say(
			if input == Enum.PreferredInput.Touch
				then "Your hands are empty. Tap the fist to fight"
				elseif
					input == Enum.PreferredInput.Gamepad
				then "Your hands are empty. Press the left stick to fight"
				else "Your hands are empty. Press 1 to fight"
		)
	end
	return true
end

local function swing(asked: string?): boolean
	local root, human = fighter()
	local attack, style = Powers.plain(Fighter.style, Fighter.hand)
	local now = os.clock()
	if not root or not human or falling or now - swungAt < swungWait then
		return false
	end
	Fighter.block(false)
	local shoots = Powers.Styles[style].far == true
	-- the server counts the row by the same rule
	local next_ = if shoots then 1 else Rules.comboNext(row, now - swungAt, attack.cooldown)
	if next_ == 1 then
		row = 0
	end
	local last = next_ == Powers.Combo.hits
	local reach = attack.range + 9 -- the step into it closes the last bit
	local way, foe = aimAt(root, reach)
	local up = if foe then heightOf(foe) else 0
	-- in the air with nobody up there: down on whoever is below
	local high = Leaps.height(root)
	if
		not asked
		and Leaps.airborne()
		and high > 6
		and up < 2
		and root.AssemblyLinearVelocity.Y < 12
		and not shoots
	then
		slam(root, high)
		return true
	end
	local kind = asked or pick(root, human, way, foe, last)
	local special: any = if kind then Powers.Hits[kind] else {}
	if not kind or kind == "up" or kind == "stab" or kind == "air" or kind == "spike" then
		row = next_
	end
	swungAt = now
	swungWait = if kind
		then attack.cooldown * special.wait
		else Rules.comboWait(row, attack.cooldown)
	Fighter.kind = kind or `row{row}`
	Tips.used(Fighter.kind)
	local far = if foe
		then (Vector3.new(foe.x, root.Position.Y, foe.z) - root.Position).Magnitude
		else math.huge
	if kind and kind ~= "air" then
		Show.special(kind, style, root, way, sizeOf(), 0)
	else
		Show.attack(style, root, way, sizeOf(), row, foe and Ground.point(foe.x, foe.z, 3 + up))
	end
	if kind == "air" or kind == "spike" then
		if up > 1 then -- both stay up; each hit lifts them a little higher
			Leaps.float(
				root,
				-- up to the height of the enemy, so the two are face to face
				if kind == "spike"
					then 12
					else Powers.airLift(attack.cooldown) + math.clamp((up - high) * 2, 0, 30),
				attack.cooldown + 0.12
			)
			if far > 5 and far < 20 then
				Leaps.push(root, way, math.min((far - 4) / 0.1, 90), 0.1, true)
			end
		end
	elseif shoots then
		if Leaps.airborne() then -- hangs in the air while the stars fly
			Leaps.float(root, 14, 0.4)
		end
	elseif kind == "leap" or kind == "stab" or kind == "dash" then
		Leaps.push(root, way, if far < 30 then math.clamp((far - 4) / 0.16, 12, 80) else 45, 0.16)
	elseif far > 5 then -- a step into it, but not into the enemy
		local speed = if far < reach then math.clamp((far - 4.5) / 0.1, 12, 85) else 26
		Leaps.push(root, way, speed, 0.1)
	end
	if last or kind == "heavy" or kind == "leap" then
		task.delay(Powers.Combo.land, Eye.shake, 0.3)
	end
	Sounds.play(
		if style == "Giant"
			then "GiantSwing"
			elseif style == "Archer" then "Shot"
			elseif shoots then "WizardShot"
			else "Swing",
		nil,
		nil,
		0.94 + row * 0.05
	)
	act:FireServer("Swing", way, kind)
	return true
end

-- The button goes down and up again. Held, it gathers a heavy hit; the wizard just keeps on throwing.
function Fighter.attack(down: boolean)
	if down then
		if empty() then
			return
		end
		held, heldAt = true, os.clock()
		if not swing() then
			early = { slot = "hit", at = os.clock() }
		end
	else
		held = false
		local full = gathering and os.clock() - heldAt > Powers.Heavy.full
		endGather()
		if full then
			swing("heavy")
		end
	end
end

local function hold()
	local now = os.clock()
	if not held then
		return
	elseif Fighter.hand == "weapon" and Powers.Styles[Fighter.style].far then
		swing()
		return
	end
	local root = fighter()
	if not root or Leaps.airborne() or falling then
		endGather()
		heldAt = math.max(heldAt, now - Powers.Heavy.hold)
		return
	end
	if not gathering and now - heldAt > Powers.Heavy.hold and now - swungAt > 0.26 then
		gathering = true
		heldAt = now - Powers.Heavy.hold
		Body.act(root.Parent :: Model, "Gather", root.CFrame.LookVector)
		Show.gather(root, Powers.Styles[Fighter.style], Powers.Heavy.full - Powers.Heavy.hold)
	elseif gathering and now - heldAt > Powers.Heavy.full + 0.2 then
		endGather() -- full: it comes by itself, and the next one gathers while the button stays down
		if swing("heavy") then
			heldAt = os.clock() + 0.15
		end
	end
end

-- Block ------------------------------------------------------------------------------------------

function Fighter.block(on: boolean)
	if on == blocking then
		return
	end
	if on then
		local root = fighter()
		if not root or falling then
			return
		end
		endGather()
		local foe = foeNear(root, 30)
		if foe then
			aimAt(root, 30)
		end
		Sounds.play("Follow", nil, 0.1, 1.5)
	end
	blocking = on
	Battle.blocking(on)
	Tips.used("block")
	act:FireServer("Block", on)
end

-- Everyone's block shows on every screen, the own one at once.
local function watchBlocks()
	for _, each in Players:GetPlayers() do
		local body = each.Character
		if body then
			local up = if each == player then blocking else each:GetAttribute("Blocks") == true
			local doing = Body.doing(body)
			if up and doing == nil then
				Body.act(body, "Block", nil)
			elseif not up and doing == "Block" then
				Body.release(body, "Block")
			end
		end
	end
end

-- Moves -------------------------------------------------------------------------------------------

-- Where the wizard's stars land: under the mouse, or on the nearest guard for a thumb or a gamepad.
local function pointed(root: BasePart, way: Vector3, foe: any, reach: number): Vector3
	if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		local mouse = UserInputService:GetMouseLocation()
		local ray = workspace.CurrentCamera:ViewportPointToRay(mouse.X, mouse.Y)
		local only = RaycastParams.new()
		only.FilterType = Enum.RaycastFilterType.Include
		only.FilterDescendantsInstances =
			{ workspace.Terrain, workspace:FindFirstChild("Map") :: Instance }
		local hit = workspace:Raycast(ray.Origin, ray.Direction * 700, only)
		if hit then
			return hit.Position
		end
	end
	return if foe then Vector3.new(foe.x, 0, foe.z) else root.Position + way * reach * 0.6
end

-- The player is carried through the guard and back. The camera glides after them at its own pace, or it
-- would be thrown to and fro with them.
local function dashCut(root: BasePart, human: Humanoid, way: Vector3, prey: number?)
	local camera = workspace.CurrentCamera
	local up = root.Position.Y - Ground.at(root.Position.X, root.Position.Z)
	local eye = Instance.new("Part")
	eye.Size, eye.Transparency = Vector3.one, 1
	eye.Anchored, eye.CanCollide, eye.CanQuery, eye.CanTouch = true, false, false, false
	eye.Position = root.Position + Vector3.new(0, 1.5, 0)
	eye.Parent = workspace
	Fighter.dashing = true
	camera.CameraSubject = eye
	local pace = 6
	local follow = RunService.PreRender:Connect(function(dt)
		local at = if Fighter.dashing and prey then Units.find(prey) else nil
		local goal = if at then Ground.point(at.X, at.Z, up) else root.Position
		if not Fighter.dashing then
			pace += dt * 90 -- catches up with the player before it lets go
		end
		eye.Position = eye.Position:Lerp(goal + Vector3.new(0, 1.5, 0), 1 - math.exp(-dt * pace))
	end)
	local ok, problem = pcall(
		Show.dash,
		player.UserId,
		prey,
		root.Position,
		way,
		function(at: Vector3, run: Vector3)
			if root.Parent and human.Health > 0 then
				root.CFrame = CFrame.lookAlong(Ground.point(at.X, at.Z, up), run)
				root.AssemblyLinearVelocity = Vector3.zero
			end
		end
	)
	Fighter.dashing = false
	task.wait(0.35)
	follow:Disconnect()
	if camera.CameraSubject == eye then
		camera.CameraSubject = human
	end
	eye:Destroy()
	if not ok then
		warn(problem)
	end
end

local function dash(root: BasePart, human: Humanoid, quick: boolean)
	local way = human.MoveDirection
	way = if way.Magnitude > 0.1
		then way.Unit
		else (root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	if not quick and not Battle.has(Powers.Dash.energy) then
		Battle.lacks("dash")
		return
	elseif not Leaps.mayDash() then
		Battle.refuse("dash")
		return
	end
	local air = Leaps.airborne()
	local slide = blocking and not air
	endGather()
	Leaps.drop()
	Leaps.fast(way)
	local rule = Powers.Dash
	if air then
		Leaps.push(root, way, rule.glideSpeed, rule.glide, true, rule.glideEnd)
	else
		Leaps.push(root, way, rule.speed, rule.seconds)
	end
	if slide then
		blocking = false
		Battle.blocking(false)
	end
	Show.dashed(root, way, slide, air)
	Eye.widen(5, if air then rule.glide else rule.seconds)
	dashAt = os.clock()
	Sounds.play("Dash", nil, nil, if slide then 0.85 else 1)
	act:FireServer("Dash", way, slide, air)
	Battle.used("dash", if quick then 0 else Powers.Dash.cooldown)
	Battle.spend(if quick then 0 else Powers.Dash.energy)
end

-- Returns whether it could be done now.
local function press(slot: string): boolean
	local root, human = fighter()
	if not root or not human then
		return true -- hands full, or beaten: not a matter of waiting
	end
	local quick = player:GetAttribute("NoWait") == true -- a tester
	if slot ~= "dash" and not Fighter.armed then
		Hud.say("Get your first weapon in the shop!")
		return true
	elseif slot == "ult" then
		if not Battle.full() then
			Battle.refuse("ult")
			Hud.say("Fight, beat camps and bring crates to town to charge it!")
			return true
		end
		Fighter.block(false)
		endGather()
		local way = aimAt(root, 60)
		Battle.used("ult", 0)
		act:FireServer("Ult", way)
		return true
	elseif Battle.waiting(slot) and not quick then
		return false
	end
	falling = false
	if slot == "dash" then
		dash(root, human, quick)
		return true
	end
	local index = if slot == "one" then 1 else 2
	if not quick and Battle.locked(slot) then
		Battle.refuse(slot)
		Hud.say(
			`Land more hits with your {string.lower(Powers.Styles[Fighter.style].weapon)} to open this move!`
		)
		return true
	elseif not quick and not Battle.has(Battle.cost(slot)) then
		Battle.lacks(slot)
		return true
	end
	Fighter.block(false)
	endGather()
	local style = Fighter.style
	local move = Powers.Moves[Powers.Styles[style].moves[index]]
	local way, foe = aimAt(root, move.reach or 40)
	local through = move.shape == "through"
	Fighter.kind = Powers.Styles[style].moves[index]
	act:FireServer(
		"Move",
		index,
		way,
		if through then foe and foe.info.id else pointed(root, way, foe, move.reach or 40)
	)
	Fighter.hand = "weapon" -- a move draws the weapon, on the server as well
	Body.move(root.Parent :: Model, Powers.Styles[style].moves[index])
	if through then
		task.spawn(dashCut, root, human, way, foe and foe.info.id)
	end
	Battle.used(slot, if quick then 0 else move.cooldown)
	Battle.spend(if quick then 0 else Battle.cost(slot))
	return true
end

-- The weapon, fists, or nothing at all. Asking for what is in the hands already puts it away.
function Fighter.take(wanted: Powers.Hand)
	if not fighter() then
		return
	elseif wanted == "weapon" and not Fighter.armed then
		Battle.refuse("fists")
		Hud.say("Get your first weapon in the shop!")
		return
	elseif wanted == "fists" and Fighter.style == "Giant" and Fighter.armed then
		wanted = "weapon" -- its fists are its weapon
	end
	if wanted == Fighter.hand then
		wanted = "empty"
	end
	Fighter.hand = wanted
	row, held = 0, false
	endGather()
	act:FireServer("Hand", wanted)
	Sounds.play("Style", nil, nil, if wanted == "weapon" then 1 else 0.85)
end

-- A gamepad has one button: weapon, fists, nothing, and round again.
local function nextHand()
	local bare = Fighter.style == "Giant" or not Fighter.armed
	if Fighter.hand == "weapon" then
		Fighter.take(if bare then "empty" else "fists")
	elseif Fighter.hand == "fists" then
		Fighter.take("empty")
	else
		Fighter.take(if Fighter.armed then "weapon" else "fists")
	end
end

function Fighter.press(slot: string)
	if slot == "hand" then
		nextHand()
	elseif slot == "fists" or slot == "weapon" then
		Fighter.take(slot :: Powers.Hand)
	elseif slot == "block" then
		Fighter.block(true)
	elseif not press(slot) then
		early = { slot = slot, at = os.clock() }
		Battle.refuse(slot)
	end
end

-- Keys --------------------------------------------------------------------------------------------

-- E is also the key of the prompts at home and at a cage, which come first.
local prompts = 0
ProximityPromptService.PromptShown:Connect(function()
	prompts += 1
end)
ProximityPromptService.PromptHidden:Connect(function()
	prompts = math.max(0, prompts - 1)
end)
local KEYS: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.One] = "fists",
	[Enum.KeyCode.Two] = "weapon",
	[Enum.KeyCode.Q] = "one",
	[Enum.KeyCode.E] = "two",
	[Enum.KeyCode.LeftShift] = "dash",
	[Enum.KeyCode.R] = "ult",
	[Enum.KeyCode.ButtonL3] = "hand",
	[Enum.KeyCode.ButtonL2] = "one",
	[Enum.KeyCode.ButtonB] = "two",
	[Enum.KeyCode.ButtonL1] = "dash",
	[Enum.KeyCode.ButtonR1] = "ult",
}
local BLOCK = { [Enum.KeyCode.C] = true, [Enum.KeyCode.ButtonX] = true }
local LOCK = { [Enum.KeyCode.X] = true, [Enum.KeyCode.ButtonR3] = true }

local function isAttack(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1
		or input.KeyCode == Enum.KeyCode.ButtonR2
end

-- Returns whether the key was one of these.
function Fighter.key(input: InputObject): boolean
	local slot = KEYS[input.KeyCode]
	if slot then
		if input.KeyCode ~= Enum.KeyCode.E or prompts == 0 then
			Fighter.press(slot)
		end
	elseif BLOCK[input.KeyCode] then
		Fighter.block(true)
	elseif LOCK[input.KeyCode] then
		lock()
	elseif isAttack(input) then
		Fighter.attack(true)
	else
		return false
	end
	return true
end

-- Touch ---------------------------------------------------------------------------------------------

-- The whole screen is the attack button. A short tap hits, a finger that rests gathers a heavy hit, one
-- that moves turns the camera, as always. On the stick at the left only taps count, because a thumb
-- rests there to walk.
local TAP = 0.28 -- the longest it takes, in seconds
type Finger = {
	at: Vector3,
	began: number,
	stick: boolean,
	moved: number,
	rests: boolean,
}
local fingers: { [InputObject]: Finger } = {}

-- What lies under a finger: a button of ours, the walking stick, or only the world.
local function under(at: Vector3): (boolean, boolean)
	local button, stick = false, false
	local screens = player:FindFirstChildOfClass("PlayerGui")
	for _, each in if screens then screens:GetGuiObjectsAtPosition(at.X, at.Y) else {} do
		if each:IsA("GuiButton") then
			button = true
		elseif each:FindFirstAncestor("TouchGui") and string.find(each.Name, "Thumbstick") then
			stick = true
		end
	end
	return button, stick
end

local function short(): number
	local size = workspace.CurrentCamera.ViewportSize
	return math.min(size.X, size.Y)
end

local function touched(input: InputObject, processed: boolean)
	local button, stick = under(input.Position)
	if button or (processed and not stick) or Theme.anyOpen() then
		return
	end
	fingers[input] = {
		at = input.Position,
		began = os.clock(),
		stick = stick,
		moved = 0,
		rests = false,
	}
end

local function slid(input: InputObject)
	local finger = fingers[input]
	if finger then
		finger.moved = math.max(finger.moved, (input.Position - finger.at).Magnitude)
	end
end

local function lifted(input: InputObject)
	local finger = fingers[input]
	fingers[input] = nil
	if not finger then
		return
	end
	if finger.rests then
		-- too long for a tap and too short for a heavy hit: a plain one, so no touch is ever lost
		local full = gathering and os.clock() - heldAt > Powers.Heavy.full
		local plain = held and not full and os.clock() - finger.began < Powers.Heavy.full
		Fighter.attack(false)
		if plain then
			swing()
		end
	elseif os.clock() - finger.began < TAP and finger.moved < short() * 0.05 then
		Fighter.attack(true)
		Fighter.attack(false)
	end
end

local function rest()
	for _, finger in fingers do
		if
			not finger.rests
			and not finger.stick
			and not held
			and Fighter.hand ~= "empty"
			and finger.moved < short() * 0.05
			and os.clock() - finger.began > TAP
		then
			finger.rests = true
			held, heldAt = true, finger.began
		end
	end
end

local function letGo()
	table.clear(fingers)
	held = false
	endGather()
	Fighter.block(false)
end

-- Every frame ----------------------------------------------------------------------------------------

local glow: Highlight? = nil -- round whoever the next hit will reach
local crowdAt = 0
local taught = false
local function step()
	rest()
	hold()
	watchBlocks()
	local root, now = rootPart(), os.clock()
	if early then
		local done = now - early.at > EARLY
		if not done then
			done = if early.slot == "hit" then swing() else press(early.slot)
		end
		if done then
			early = nil
		end
	end
	local foe = if root
			and not Eye.filming
			and not Fighter.carrying
			and Fighter.hand ~= "empty"
		then foeNear(root, if locked then 70 else Powers.Styles[Fighter.style].attack.range + 9)
		else nil
	if foe and not taught and UserInputService.PreferredInput == Enum.PreferredInput.Touch then
		taught = true
		if swungAt == 0 then
			Hud.say("Tap anywhere to attack!", Color3.fromRGB(150, 240, 255), 5)
		end
	end
	local model = foe and foe.model
	if model and model.Parent and not foe.beast then
		local line = glow or Instance.new("Highlight")
		line.DepthMode = Enum.HighlightDepthMode.Occluded
		line.FillTransparency = 1
		line.OutlineColor = if locked
			then Color3.fromRGB(255, 80, 80)
			else Color3.fromRGB(255, 236, 170)
		line.OutlineTransparency = if locked then 0 else 0.35
		line.Adornee = model
		line.Parent = workspace
		glow = line
	elseif glow then
		glow.Adornee = nil
	end
	if root and now > crowdAt then
		crowdAt = now + 0.25
		Eye.crowd = math.clamp((Units.crowd(root.Position, 26) - 4) / 6, 0, 1)
	end
end

function Fighter.start()
	Battle.onPress = Fighter.press
	Battle.hand = function()
		return Fighter.hand
	end
	-- the server has the last word, also after a new start
	player:GetAttributeChangedSignal("Hand"):Connect(function()
		Fighter.hand = player:GetAttribute("Hand") :: any or "fists"
		if Fighter.hand == "weapon" then -- also drawn by a move: no tip needed
			Tips.used("weapon")
		end
	end)
	Battle.onLift = function(slot)
		if slot == "block" then
			Fighter.block(false)
		end
	end
	Leaps.pay = function(cost)
		if player:GetAttribute("NoWait") == true then
			return true
		elseif not Battle.has(cost) then
			Battle.lacks("dash")
			return false
		end
		Battle.spend(cost)
		return true
	end
	Leaps.free = function()
		local root = fighter()
		return root ~= nil and not falling
	end
	UserInputService.InputEnded:Connect(function(input)
		if isAttack(input) then
			if held then
				Fighter.attack(false)
			end
		elseif BLOCK[input.KeyCode] then
			Fighter.block(false)
		end
	end)
	UserInputService.TouchStarted:Connect(touched)
	UserInputService.TouchMoved:Connect(slid)
	UserInputService.TouchEnded:Connect(lifted)
	UserInputService.WindowFocusReleased:Connect(letGo)
	RunService:BindToRenderStep("CloneArmyFight", Enum.RenderPriority.Input.Value + 1, step)
end

-- The menu of Roblox lies over the game: nothing stays held.
GuiService.MenuOpened:Connect(letGo)

return Fighter
