--!strict
-- Steering the own boat: stick or keys at the helm. The boat keeps off land and docks by itself.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)

local player = Players.LocalPlayer
local SIZE = Config.Boat
local HIGH = Config.Sea.water + SIZE.deck - 0.5

local Boat = {}

-- The helm the player sits at, if they do.
function Boat.seat(): VehicleSeat?
	local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local seat = human and human.SeatPart
	return if seat and seat:IsA("VehicleSeat") then seat else nil
end

local steering: VehicleSeat? = nil
local speed, angle = 0, 0
local ZOOM = 40 -- far enough back to see the whole boat and the way ahead
local usual = player.CameraMinZoomDistance

-- At the helm the camera goes behind the boat; the player may turn it from there.
local function look(deck: BasePart?)
	player.CameraMinZoomDistance = if deck then ZOOM else usual
	local camera = workspace.CurrentCamera
	if deck and camera then
		local at = deck.Position + Vector3.new(0, 6, 0)
		local back = (deck.CFrame * CFrame.new(0, 22, ZOOM)).Position
		camera.CFrame = CFrame.lookAt(back, at)
	end
end

RunService.PreSimulation:Connect(function(dt)
	local seat = Boat.seat()
	local deck = seat and (seat.Parent :: Model).PrimaryPart
	if not seat or not deck then
		if steering then
			look(nil)
		end
		steering = nil
		return
	end
	local push = deck:FindFirstChild("Push") :: LinearVelocity
	local turn = deck:FindFirstChild("Turn") :: AlignOrientation
	if steering ~= seat then
		steering, speed = seat, 0
		local ahead = deck.CFrame.LookVector
		angle = math.atan2(-ahead.X, -ahead.Z)
		look(deck)
	end
	local want = seat.ThrottleFloat * (if seat.ThrottleFloat < 0 then SIZE.back else SIZE.speed)
	speed += math.clamp(want - speed, -36 * dt, 24 * dt)
	local at = deck.Position
	local here = Rules.boatRoom(at.X, at.Z, angle)
	local turned = angle
		- seat.SteerFloat * SIZE.turn * dt * math.clamp(math.abs(speed) / 14, 0.45, 1)
	local room = Rules.boatRoom(at.X, at.Z, turned)
	if room > 0 or room >= here then
		angle = turned
	end
	local way = Vector3.new(-math.sin(angle), 0, -math.cos(angle))
	local next_ = at + way * speed * 0.15
	room = Rules.boatRoom(next_.X, next_.Z, angle)
	if room < 0 and room < here then -- a boat that is too close already may only move away
		speed = 0
	end
	push.VectorVelocity = way * speed
		+ Vector3.new(0, (HIGH + math.sin(os.clock() * 1.6) * 0.12 - at.Y) * 6, 0)
	turn.CFrame = CFrame.Angles(0, angle, 0)
		* CFrame.Angles(0, 0, -seat.SteerFloat * math.min(1, speed / SIZE.speed) * 0.07)
end)

return Boat
