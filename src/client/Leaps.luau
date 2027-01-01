--!strict
-- How the player moves beyond walking: a second jump with a flip, a kick off a wall, a dash in the
-- air, rolls and soft knees on landing, skids, and leans into every turn. The body is the player's
-- own, so it answers at once; the others are only told which pose it takes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Ground = require(ReplicatedStorage.Shared.Ground)
local Powers = require(ReplicatedStorage.Shared.Powers)
local Wire = require(ReplicatedStorage.Shared.Wire)
local Body = require(script.Parent.Body)
local Eye = require(script.Parent.Eye)
local Impact = require(script.Parent.Impact)
local Sounds = require(script.Parent.Sounds)
local Vfx = require(script.Parent.Vfx)

local Leaps = {}
Leaps.free = function(): boolean -- whether the body is the player's to move
	return true
end
Leaps.onLand = function(_fell: number) end
Leaps.onFlip = function() end
Leaps.pay = function(_cost: number): boolean -- takes the energy, or says no
	return true
end

local WHITE = Color3.new(1, 1, 1)
local EDGE = 0.13 -- seconds after an edge in which a jump still counts
local EARLY = 0.16 -- a jump asked for this long before the ground is still made
local player = Players.LocalPlayer
local act = Wire.get("Act")

local wired: Humanoid? = nil
local grounded, leftAt = true, 0
local jumped = false -- left the ground by a jump, not over an edge
local second, kicked, dashed = false, false, false -- used up until the next landing
local peak = 0
local askedAt, heldAt = -9, -9
local pushId = 0
local fastAt, fastWay = 0, Vector3.zero

local function parts(): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local human = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return character, human, root
end

local function pose(character: Model, name: string, way: Vector3)
	Body.act(character, name, way)
	act:FireServer("Pose", name, way)
end

local function wayOf(human: Humanoid, root: BasePart): Vector3
	local way = human.MoveDirection * Vector3.new(1, 0, 1)
	return if way.Magnitude > 0.1
		then way.Unit
		else (root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
end

-- Pushes the player over the ground for a moment. A new push takes the place of the old one.
-- level: no falling meanwhile. ending: the speed it slows down to on the way.
function Leaps.push(
	root: BasePart,
	way: Vector3,
	speed: number,
	seconds: number,
	level: boolean?,
	ending: number?
)
	pushId += 1
	local id, till = pushId, os.clock() + seconds
	local link: RBXScriptConnection
	link = RunService.PreSimulation:Connect(function()
		local now = root.AssemblyLinearVelocity
		if id ~= pushId or root.Anchored or not root.Parent then
			link:Disconnect()
		elseif os.clock() > till then
			link:Disconnect()
			root.AssemblyLinearVelocity = way * 20 + Vector3.new(0, math.min(0, now.Y), 0)
		else
			local share = 1 - (till - os.clock()) / seconds
			local fast = speed + ((ending or speed) - speed) * share * share
			root.AssemblyLinearVelocity = way * fast + Vector3.new(0, if level then 0 else now.Y, 0)
		end
	end)
end

function Leaps.stop()
	pushId += 1
end

-- Floats like a guard in the air does, so a row of hits up there stays together.
local floatId = 0
function Leaps.float(root: BasePart, speed: number, seconds: number)
	floatId += 1
	local id, begun = floatId, os.clock()
	local link: RBXScriptConnection
	link = RunService.PreSimulation:Connect(function()
		local t = os.clock() - begun
		if id ~= floatId or t > seconds or root.Anchored or not root.Parent then
			link:Disconnect()
			return
		end
		local now = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity =
			Vector3.new(now.X * 0.8, speed - Powers.Air.gravity * t, now.Z * 0.8)
	end)
end

function Leaps.drop()
	floatId += 1
end

-- How high the feet are over the ground.
function Leaps.height(root: BasePart): number
	local size = if root.Parent then (root.Parent :: Model):GetScale() else 1
	return math.max(0, root.Position.Y - Ground.at(root.Position.X, root.Position.Z) - 3 * size)
end

function Leaps.airborne(): boolean
	return not grounded
end

-- Whether a dash may start now: on the ground always, in the air once.
function Leaps.mayDash(): boolean
	if grounded then
		return true
	elseif dashed then
		return false
	end
	dashed = true
	return true
end

-- Something built, close by and upright, to kick off. Not the mountains: they are there to be walked round.
local solid = RaycastParams.new()
solid.FilterType = Enum.RaycastFilterType.Include
solid.RespectCanCollide = true
local function wallNear(root: BasePart): Vector3?
	solid.FilterDescendantsInstances = { workspace:FindFirstChild("Map") :: Instance }
	for index = 0, 7 do
		local way = CFrame.Angles(0, index * math.pi / 4, 0) * root.CFrame.LookVector
		local hit = workspace:Raycast(root.Position, way * Vector3.new(1, 0, 1) * 3.4, solid)
		if hit and math.abs(hit.Normal.Y) < 0.35 then
			return (hit.Normal * Vector3.new(1, 0, 1)).Unit
		end
	end
	return nil
end

local function jump()
	local now = os.clock()
	local again = now - heldAt < 0.1 -- the key is still down
	heldAt = now
	local character, human, root = parts()
	if again or not character or not human or not root or not Leaps.free() then
		return
	end
	askedAt = now
	local since = now - fastAt
	if grounded or human.SeatPart then
		if since < 0.3 and not human.SeatPart then -- out of a dash: farther
			Leaps.push(root, fastWay, 62, 0.38)
			Sounds.play("Jump", nil, 0.1, 1.15)
		end
		return
	end
	local flat = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	if not jumped and now - leftAt < EDGE then -- just over the edge: the first jump, after all
		jumped = true
		root.AssemblyLinearVelocity = flat + Vector3.new(0, human.JumpPower, 0)
		return
	elseif now - leftAt < 0.12 then
		return -- the jump that has just begun
	end
	local wall = if kicked then nil else wallNear(root)
	if wall then
		kicked, dashed = true, false
		Leaps.drop()
		root.AssemblyLinearVelocity = Vector3.new(0, Powers.Air.jump * 1.1, 0)
		Leaps.push(root, wall, Powers.Air.kick, 0.24)
		root.CFrame = CFrame.lookAlong(root.Position, wall)
		pose(character, "Kick", wall)
		Vfx.hoop(root.Position - wall * 1.5, wall, 4, WHITE, 0.3)
		Sounds.play("Jump", nil, 0.1, 0.9)
	elseif not second and Leaps.pay(Powers.Air.energy) then
		second, jumped = true, true
		Leaps.onFlip()
		Leaps.drop()
		Leaps.stop()
		root.AssemblyLinearVelocity = flat + Vector3.new(0, Powers.Air.jump, 0)
		pose(character, "Flip", wayOf(human, root))
		Vfx.rings(root.Position)
		Sounds.play("Jump", nil, 0.1, 1.25)
	end
	peak = math.max(peak, root.Position.Y)
end

local function land(character: Model, human: Humanoid, root: BasePart)
	local fell = peak - root.Position.Y
	second, kicked, dashed, jumped = false, false, false, false
	Leaps.drop()
	Leaps.onLand(fell)
	local foot = root.Position - Vector3.yAxis * 2.8
	if os.clock() - askedAt < EARLY and os.clock() - askedAt > 0.02 then
		task.defer(function() -- asked for just before the ground
			human.Jump = true
		end)
		return
	end
	if fell < 4 or Body.doing(character) then
		return
	end
	local moving = human.MoveDirection.Magnitude > 0.1
	if fell > 17 and moving then
		pose(character, "Roll", human.MoveDirection)
		Leaps.push(root, human.MoveDirection.Unit, 40, 0.35)
	elseif not moving or fell > 9 then
		pose(character, "Land", root.CFrame.LookVector)
	end
	if fell > 17 then -- from high up: a ring runs out over the ground
		Vfx.hoop(foot + Vector3.yAxis * 0.4, Vector3.yAxis, math.min(fell * 0.35, 12), WHITE, 0.35)
	end
	Impact.ground(foot, 2 + math.min(fell, 30) * 0.12, math.floor(math.clamp(fell * 0.6, 4, 14)))
	Sounds.play("Land", nil, 0.1, math.clamp(1.3 - fell * 0.015, 0.8, 1.3))
	Eye.shake(math.clamp(fell * 0.012, 0, 0.5))
end

local function wire(human: Humanoid)
	wired = human
	grounded, peak = true, 0
	human.StateChanged:Connect(function(_, state)
		local character, now, root = parts()
		if now ~= human or not character or not root then
			return
		end
		if state == Enum.HumanoidStateType.Jumping then
			jumped = true
		elseif state == Enum.HumanoidStateType.Freefall then
			if grounded then
				grounded, leftAt, peak = false, os.clock(), root.Position.Y
			end
		elseif
			not grounded
			and (
				state == Enum.HumanoidStateType.Landed
				or state == Enum.HumanoidStateType.Running
				or state == Enum.HumanoidStateType.Swimming
				or state == Enum.HumanoidStateType.Seated
			)
		then
			grounded = true
			if state == Enum.HumanoidStateType.Swimming and peak - root.Position.Y > 5 then
				Vfx.hoop(root.Position, Vector3.yAxis, 7, Color3.fromRGB(190, 236, 255), 0.4)
				Vfx.rise(
					{ hot = WHITE, glow = Color3.fromRGB(120, 206, 255) },
					root.Position,
					4,
					10,
					0.15
				)
				Sounds.play("Splash", nil, 0.2)
			end
			if
				state == Enum.HumanoidStateType.Swimming
				or state == Enum.HumanoidStateType.Seated
			then
				second, kicked, dashed, jumped = false, false, false, false
			else
				land(character, human, root)
			end
		end
	end)
end

-- A dash has begun: a jump out of it goes farther.
function Leaps.fast(way: Vector3)
	fastAt, fastWay = os.clock(), way
end

local lastWay, skidAt, stepAt = Vector3.zero, 0, 0
local function step(dt: number)
	local character, human, root = parts()
	if human and human ~= wired then
		wire(human)
	end
	local eye = workspace.CurrentCamera.CFrame.Position
	for _, each in Players:GetPlayers() do
		local body = each.Character
		local at = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
		if body and at and (at.Position - eye).Magnitude < 120 then
			local legs = body:FindFirstChildOfClass("Humanoid")
			local state = legs and legs:GetState()
			Body.flow(
				body,
				at,
				dt,
				each:GetAttribute("Hand") == "fists"
					and not each:GetAttribute("Carrying")
					and state ~= Enum.HumanoidStateType.Swimming
					and state ~= Enum.HumanoidStateType.Seated
			)
		end
	end
	if not character or not human or not root then
		return
	end
	if not grounded then
		peak = math.max(peak, root.Position.Y)
	end
	-- running one way and suddenly another, or not at all: the heels dig in
	local way, speed = human.MoveDirection, root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	local sharp = lastWay.Magnitude > 0.5
		and speed.Magnitude > 24
		and (way.Magnitude < 0.1 or way.Unit:Dot(lastWay.Unit) < -0.4)
	if
		sharp
		and grounded
		and Leaps.free()
		and os.clock() - skidAt > 0.6
		and not Body.doing(character)
	then
		skidAt = os.clock()
		pose(character, "Skid", lastWay)
		Impact.ground(root.Position + lastWay * 2, 2, 6)
	end
	-- the open run kicks up a little of the ground
	if
		grounded
		and human.WalkSpeed > 28
		and speed.Magnitude > 26
		and os.clock() - stepAt > 0.24
	then
		stepAt = os.clock()
		Impact.ground(root.Position - speed.Unit * 1.5, 0.8, 2)
	end
	lastWay = lastWay:Lerp(way, math.min(1, dt * 14))
end

function Leaps.start()
	UserInputService.JumpRequest:Connect(jump)
	RunService.PreSimulation:Connect(step)
end

return Leaps
