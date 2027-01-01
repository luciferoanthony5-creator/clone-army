--!strict
-- What flies when a blow lands: sparks along the way of the blade, chips of what the enemy is made of,
-- a glowing cut on it, the ground's own dust, and the coins that come to the player afterwards.
-- Big fights land dozens of blows a second, so all of it lives on a budget; phones get half.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Ground = require(ReplicatedStorage.Shared.Ground)
local Sounds = require(script.Parent.Sounds)
local Units = require(script.Parent.Units)
local Vfx = require(script.Parent.Vfx)

local Impact = {}
local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.yAxis
local small = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local MOST = if small then 45 else 110 -- pieces at once
local pieces = 0

-- What each kind of enemy is made of: two colours of chips, how they shine, and the sound.
type Stuff = { colors: { Color3 }, neon: boolean?, ball: boolean?, sound: string? }
local STUFF: { [string]: Stuff } = {
	Raider = { colors = { rgb(196, 140, 84), rgb(236, 220, 190) } },
	Dark = { colors = { rgb(66, 66, 80), rgb(255, 190, 90) }, sound = "HitMetal" },
	Troll = { colors = { rgb(176, 226, 255), rgb(236, 250, 255) }, sound = "HitIce" },
	Golem = { colors = { rgb(58, 50, 54), rgb(255, 120, 30) }, sound = "HitStone" },
	["Old Kaboom"] = { colors = { rgb(70, 58, 56), rgb(255, 120, 30) }, sound = "HitStone" },
	["King Gloop"] = {
		colors = { rgb(110, 224, 96), rgb(60, 170, 70) },
		ball = true,
		sound = "HitSlime",
	},
	Bonejaw = { colors = { rgb(240, 230, 204), rgb(60, 60, 70) }, sound = "HitStone" },
}
local function stuffOf(info: any): Stuff
	local known = STUFF[info.beast or info.folk or ""]
	if known then
		return known
	end
	local mut = (Config.Mutations :: any)[info.mut or ""]
	return { colors = { if mut then mut.color else rgb(170, 222, 255), WHITE } }
end

-- One bit that flies, falls and is gone.
type Bit = { part: BasePart, speed: Vector3, turn: Vector3, till: number, floor: number }
local bits: { Bit } = {}
local function chip(
	at: Vector3,
	speed: Vector3,
	size: number,
	color: Color3,
	stuff: Stuff,
	life: number
)
	if #bits >= MOST then
		return
	end
	local part = Vfx.plain(
		"Part",
		Vector3.new(size, size * 0.8, size * 0.9),
		color,
		if stuff.neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	)
	if stuff.ball then
		part.Shape = Enum.PartType.Ball
	end
	part.CastShadow = false
	part.CFrame = CFrame.new(at) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
	part.Parent = Vfx.folder
	table.insert(bits, {
		part = part,
		speed = speed,
		turn = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 24,
		till = os.clock() + life,
		floor = Ground.at(at.X, at.Z) + size / 2,
	})
end

local function sparks(at: Vector3, way: Vector3, color: Color3, count: number, reach: number)
	for index = 1, count do
		if pieces >= MOST then
			return
		end
		pieces += 1
		local out = (way * 1.3 + Vector3.new(
			math.random() - 0.5,
			math.random() * 0.8 - 0.1,
			math.random() - 0.5
		) * 1.5).Unit
		local spark = Vfx.sliver(
			CFrame.lookAlong(at, out),
			Vector3.new(0.3, 0.3, 0.8),
			if index % 2 == 0 then color else WHITE,
			0.3
		)
		Vfx.tween(spark, 0.28, {
			CFrame = CFrame.lookAlong(at + out * reach * (0.6 + math.random() * 0.6), out),
			Size = Vector3.new(0.04, 0.04, 2.2),
		})
		task.delay(0.3, function()
			pieces -= 1
		end)
	end
end

-- The blow itself: a star of red and white spikes that snaps open toward the camera, then red swirls.
local RED, ROSE, GOLD = rgb(255, 44, 52), rgb(255, 214, 214), rgb(255, 206, 60)
local function take(count: number, seconds: number): boolean
	if pieces + count > MOST then
		return false
	end
	pieces += count
	task.delay(seconds, function()
		pieces -= count
	end)
	return true
end
local function spikes(at: Vector3, reach: number, swirls: number, color: Color3)
	local count = if small then 6 else 9
	if not take(count + 1, 0.3) then
		return
	end
	local face = CFrame.lookAt(at, workspace.CurrentCamera.CFrame.Position)
	local core = Vfx.ball(at, reach * 0.16, WHITE, 0.16, 0.1)
	Vfx.tween(core, 0.15, { Size = Vector3.one * reach * 0.6, Transparency = 1, Color = color })
	local begin = math.random() * 6
	for index = 1, count do
		local angle = begin + (index + math.random() * 0.5) / count * math.pi * 2
		local out = face:VectorToWorldSpace(
			Vector3.new(math.cos(angle), math.sin(angle), -0.05 - math.random() * 0.15).Unit
		)
		local long = reach * (if index % 3 == 0 then 1.05 else 0.5 + math.random() * 0.3)
		local thick = reach * 0.11
		local spike = Vfx.sliver(
			CFrame.lookAlong(at, out),
			Vector3.one * 0.3,
			if index % 2 == 0 then ROSE else color,
			0.3
		)
		Vfx.tween(spike, 0.07, {
			Size = Vector3.new(thick, thick, long),
			CFrame = CFrame.lookAlong(at + out * long * 0.5, out),
		})
		task.delay(0.09, Vfx.tween, spike, 0.2, {
			Size = Vector3.new(0.03, 0.03, long * 0.7),
			CFrame = CFrame.lookAlong(at + out * long * 0.9, out),
		})
	end
	for _ = 1, swirls do
		if take(7, 0.45) then
			task.delay(0.1, Vfx.swirl, at, reach * 0.5, color, 0.3, 7)
		end
	end
end

-- hit: as the server sends it, `at` where, `way` the way the blade goes, `strong` next to a plain hit.
-- place: the how manieth of those hit at once; only the first ones get the whole show.
function Impact.hit(
	hit: any,
	at: Vector3,
	way: Vector3,
	color: Color3,
	strong: number,
	place: number
)
	local view = hit.id and Units.views[hit.id]
	local info = if view then view.info else {}
	local stuff = stuffOf(info)
	local size = (info.scale or 1) * (if hit.big then 1.8 else 1)
	local eye = workspace.CurrentCamera.CFrame.Position
	spikes(
		at + (eye - at).Unit * 1.6 * size, -- before the body, not inside it
		math.min(math.clamp(3.2 + strong, 3.8, 6) * size, if hit.big then 9 else 6.5),
		if place > 2 then 0 elseif small or place == 2 then 1 else 2,
		if hit.crit then GOLD else RED
	)
	sparks(at, way, color, math.floor(math.clamp(1 + strong * 1.5, 2, 7)), 4 + strong * 1.6)
	if stuff.sound then
		Sounds.play(stuff.sound, at, 0.07)
	end
	if not GuiService.ReducedMotionEnabled then
		for index = 1, math.floor(math.clamp(2 + strong * 1.5, 3, 8)) do
			local out = way * (6 + math.random() * 10)
				+ Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 14
				+ UP * (10 + math.random() * 12)
			chip(
				at,
				out,
				0.25 + math.random() * 0.35 * math.min(strong, 2),
				stuff.colors[index % 2 + 1],
				stuff,
				0.7
			)
		end
	end
	-- a glowing cut that stays on it for a moment
	if hit.id and view and pieces < MOST then
		local lean = (math.random() - 0.5) * 2.4
		local mark = Vfx.sliver(CFrame.new(at), Vector3.new(0.22, 0.22, 3 * size), color, 0.42)
		local lift = at.Y - Ground.at(view.x, view.z)
		local back = -way * 1.1 * size
		Vfx.during(0.4, function(share)
			if not mark.Parent then
				return
			end
			local spot = Ground.point(view.x, view.z, lift) + back
			local side = way:Cross(UP)
			mark.CFrame = CFrame.lookAlong(spot, (side + UP * lean).Unit)
			mark.Size = Vector3.new(0.22, 0.22, 3 * size) * (1 - share * share)
		end)
	end
	if hit.crit then
		for turn = 0, 1 do
			local face = CFrame.lookAt(at, eye) * CFrame.Angles(0, 0, 0.6 + turn * math.pi / 2)
			local ray = Vfx.sliver(
				face * CFrame.Angles(math.pi / 2, 0, 0),
				Vector3.one * 0.3,
				rgb(255, 214, 60),
				0.3
			)
			Vfx.tween(ray, 0.08, { Size = Vector3.new(0.5, 0.5, 9) })
			task.delay(0.1, Vfx.tween, ray, 0.18, { Size = Vector3.new(0.04, 0.04, 10) })
		end
		Sounds.play("Crit", at, 0.1)
	end
	if hit.wall then
		Impact.ground(at - UP * 2, 5, 8)
		Vfx.hoop(at, way, 4, WHITE, 0.3)
		Sounds.play("Crash", at, 0.1)
	elseif hit.crash then
		Sounds.play("Crash", at, 0.1)
	end
end

-- What lies on the ground flies up: grass, snow, sand or ash, in the ground's own colour.
function Impact.ground(at: Vector3, reach: number, count: number)
	local color = Vfx.soil(at)
	local foot = Ground.point(at.X, at.Z, 0.4)
	for index = 1, if small then count // 2 else count do
		local angle = index / count * math.pi * 2 + math.random() * 0.5
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		chip(
			foot + out * reach * 0.25,
			out * reach * (1.4 + math.random()) + UP * (12 + math.random() * 12),
			0.25 + math.random() * 0.35,
			color:Lerp(if index % 3 == 0 then WHITE else Color3.new(), 0.18),
			{ colors = {} },
			0.8
		)
	end
end

-- The blade meets the ground: a short scratch of light and sparks.
function Impact.scratch(at: Vector3, way: Vector3, color: Color3)
	local foot = Ground.point(at.X, at.Z, 0.25)
	local line = Vfx.bar(foot - way * 1.6, foot + way * 1.6, 0.25, color, 0.5)
	Vfx.tween(line, 0.48, { Size = line.Size * Vector3.new(0.05, 0.5, 1) })
	sparks(foot, (way + UP).Unit, rgb(255, 190, 90), 5, 4)
end

-- Small stars go round the head of someone who cannot fight for a moment.
function Impact.dizzy(id: number, seconds: number)
	local stars = {}
	for index = 1, 3 do
		stars[index] = Vfx.sliver(CFrame.new(), Vector3.one * 0.1, rgb(255, 224, 92), seconds)
	end
	Vfx.during(seconds, function(share)
		local view = Units.views[id]
		for index, star in stars do
			if not view then
				star.Transparency = 1
				continue
			end
			local size = view.info.scale or 1
			local angle = index / 3 * math.pi * 2 + share * seconds * 6
			local high = Units.heightOf(view) + (if view.beast then 14 else 6.2 * size)
			local out = Vector3.new(math.cos(angle), 0.2 * math.sin(angle * 2), math.sin(angle))
			star.CFrame = CFrame.new(
				Ground.point(view.x, view.z, high) + out * size * (if view.beast then 5 else 1.5)
			) * CFrame.Angles(0, angle * 2, 0)
			star.Size = Vector3.new(0.75, 0.75, 0.25) * size * math.min(1, (1 - share) * 6)
		end
	end)
end

-- Coins pop out, hang for a moment and fly to the player.
type Coin = { part: BasePart, at: Vector3, speed: Vector3, born: number }
local coins: { Coin } = {}
function Impact.coins(at: Vector3, count: number)
	for index = 1, math.min(count, 14 - #coins) do
		local part = Vfx.plain("Part", Vector3.new(0.16, 0.9, 0.9), rgb(255, 206, 40))
		part.Shape = Enum.PartType.Cylinder
		part.CastShadow = false
		part.Parent = Vfx.folder
		local angle = index * 2.4
		table.insert(coins, {
			part = part,
			at = at,
			speed = Vector3.new(math.cos(angle) * 9, 20 + math.random() * 8, math.sin(angle) * 9),
			born = os.clock() + index * 0.02,
		})
	end
end

function Impact.start()
	RunService.PreRender:Connect(function(dt)
		local now = os.clock()
		for index = #bits, 1, -1 do
			local bit = bits[index]
			if now > bit.till then
				bit.part:Destroy()
				bits[index] = bits[#bits]
				bits[#bits] = nil
				continue
			end
			bit.speed -= UP * 60 * dt
			local spot = bit.part.Position + bit.speed * dt
			if spot.Y < bit.floor and bit.speed.Y < 0 then -- one bounce, then it lies there
				spot = Vector3.new(spot.X, bit.floor, spot.Z)
				bit.speed *= Vector3.new(0.5, -0.35, 0.5)
				bit.turn *= 0.4
			end
			local turn = bit.turn * dt
			bit.part.CFrame = CFrame.new(spot)
				* bit.part.CFrame.Rotation
				* CFrame.Angles(turn.X, turn.Y, turn.Z)
			local left = bit.till - now
			if left < 0.2 then
				bit.part.Transparency = 1 - left / 0.2
			end
		end
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		for index = #coins, 1, -1 do
			local coin = coins[index]
			local age = now - coin.born
			if not root or age > 2 then
				coin.part:Destroy()
				table.remove(coins, index)
				continue
			end
			if age < 0.4 then
				coin.speed -= UP * 60 * dt
			else -- faster and faster toward the player
				local to = root.Position - coin.at
				if to.Magnitude < 2.2 then
					coin.part:Destroy()
					table.remove(coins, index)
					Sounds.play("Coins", nil, 0.09, 1 + (index % 4) * 0.06)
					continue
				end
				coin.speed = to.Unit * (20 + (age - 0.4) * 150)
			end
			coin.at += coin.speed * dt
			coin.part.CFrame = CFrame.new(coin.at) * CFrame.Angles(0, now * 9 + index, 0)
		end
	end)
end

return Impact
