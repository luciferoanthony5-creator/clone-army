--!strict
-- The health bars of everyone but the player: small ones over the heads, a long one at the top of the
-- screen for a boss, in parts that break, and one for the player who is being fought.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Powers = require(game:GetService("ReplicatedStorage").Shared.Powers)
local Theme = require(script.Parent.Theme)

export type Bar = {
	gui: BillboardGui,
	back: Frame,
	fill: Frame,
	white: Frame,
	cracks: { Frame },
	part: number, -- what is left
	shown: number,
	trail: number,
	jolt: number,
	color: Color3,
	name: TextLabel?, -- only an enemy's
}

local Bars = {}
local new = Theme.new
local RED, GREEN = Color3.fromRGB(240, 60, 60), Color3.fromRGB(80, 220, 100)
local YELLOW, BLUE = Color3.fromRGB(255, 212, 60), Color3.fromRGB(96, 176, 255)
local live: { [Bar]: true } = {}

-- An enemy's goes from green over yellow to red.
local function tint(part: number): Color3
	return if part > 0.5
		then YELLOW:Lerp(GREEN, part * 2 - 1)
		else RED:Lerp(YELLOW, math.max(0, part) * 2)
end

-- `name`: an enemy's name and level, which stand over its bar. Clones have a blue bar without one.
function Bars.make(head: BasePart, up: number, name: string?): Bar
	local color = if name then GREEN else BLUE
	local gui = Instance.new("BillboardGui")
	gui.Size = if name then UDim2.fromOffset(150, 23) else UDim2.fromOffset(52, 9)
	gui.StudsOffsetWorldSpace = Vector3.new(0, up + (if name then 0.5 else 0), 0)
	gui.MaxDistance = if name then 75 else 120
	local label = if name
		then Theme.label(gui, name, 13, { Size = UDim2.new(1, 0, 0, 14), Visible = false })
		else nil
	local holder = new("Frame", gui, {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = if name then UDim2.fromOffset(58, 7) else UDim2.fromScale(1, 1),
	})
	local back = new("Frame", holder, {
		Size = UDim2.fromScale(1, 1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = Theme.Color.Outline,
	})
	Theme.round(back, 4)
	local function layer(shade: Color3): any
		local frame = new("Frame", back, {
			BackgroundColor3 = shade,
			Position = UDim2.fromOffset(1, 1),
			Size = UDim2.new(1, -2, 1, -2),
		})
		Theme.round(frame, 3)
		return frame
	end
	local white, fill = layer(Color3.fromRGB(255, 244, 214)), layer(color)
	local cracks = {}
	for index = 1, 3 do -- they show when little is left
		cracks[index] = new("Frame", back, {
			BackgroundColor3 = Theme.Color.Outline,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(index * 0.09, 0.5),
			Rotation = 25 - index * 20,
			Size = UDim2.new(0, 1.5, 1.1, 0),
			Visible = false,
		})
	end
	gui.Parent = head
	local bar: Bar = {
		gui = gui,
		back = back,
		fill = fill,
		white = white,
		cracks = cracks,
		part = 1,
		shown = 1,
		trail = 1,
		jolt = 0,
		color = color,
		name = label,
	}
	live[bar] = true
	return bar
end

function Bars.set(bar: Bar, part: number)
	if part < bar.part - 0.005 then
		bar.jolt = math.max(bar.jolt, math.clamp((bar.part - part) * 4, 0.35, 1))
	end
	bar.part = part
	for _, crack in bar.cracks do
		crack.Visible = part < 0.3
	end
end

-- Its owner is beaten: the pieces fly off.
function Bars.burst(bar: Bar, at: Vector3)
	live[bar] = nil
	if GuiService.ReducedMotionEnabled then
		return
	end
	local spot = Instance.new("Attachment")
	spot.WorldPosition = at
	spot.Parent = workspace.Terrain
	local gui = new("BillboardGui", spot, { Size = UDim2.fromOffset(140, 140), MaxDistance = 90 })
	local pieces = {}
	for index = 1, 6 do
		pieces[index] = new("Frame", gui, {
			BackgroundColor3 = if index % 2 == 0 then bar.color else Theme.Color.Outline,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(9, 7),
		})
	end
	local begun = os.clock()
	local link: RBXScriptConnection
	link = RunService.PreRender:Connect(function()
		local t = (os.clock() - begun) / 0.45
		if t >= 1 then
			link:Disconnect()
			spot:Destroy()
			return
		end
		for index, piece in pieces do
			local side = (index - 3.5) * 9
			piece.Position = UDim2.new(0.5, side * (1 + t * 2), 0.5, -46 * t + 90 * t * t)
			piece.Rotation = t * side * 14
			piece.BackgroundTransparency = t * t
		end
	end)
end

-- At the top of the screen -------------------------------------------------------------------

type Long = {
	frame: any,
	fill: any,
	white: any,
	name: any,
	face: any?,
	flash: any,
	shown: number,
	trail: number,
	part: number,
	jolt: number,
	till: number,
}
local boss: Long, rival: Long

local function long(
	holder: Instance,
	wide: number,
	pair: Theme.Pair,
	order: number,
	parts: number
): Long
	local frame = new("Frame", holder, {
		Name = "Long",
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Size = UDim2.fromOffset(wide, 42),
		Visible = false,
	})
	local name = Theme.label(frame, "", 18, { Size = UDim2.new(1, 0, 0, 20), ZIndex = 3 })
	local back = new("Frame", frame, {
		BackgroundColor3 = Theme.edge(pair[2]),
		Position = UDim2.fromOffset(0, 19),
		Size = UDim2.new(1, 0, 0, 20),
	})
	Theme.round(back, 7)
	local function layer(shade: Color3): any
		local made = new("Frame", back, {
			BackgroundColor3 = shade,
			Position = UDim2.fromOffset(3, 3),
			Size = UDim2.new(1, -6, 1, -6),
		})
		Theme.round(made, 5)
		return made
	end
	local empty = layer(pair[2]:Lerp(Theme.Color.Outline, 0.6))
	local white, fill = layer(Color3.fromRGB(255, 244, 214)), layer(Color3.new(1, 1, 1))
	empty.ZIndex, white.ZIndex, fill.ZIndex = 1, 1, 1
	Theme.gradient(fill, pair, 90)
	for index = 1, parts - 1 do -- the seams between its parts
		new("Frame", back, {
			BackgroundColor3 = Theme.edge(pair[2]),
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(index / parts, 0),
			Size = UDim2.new(0, 4, 1, 0),
			ZIndex = 2,
		})
	end
	local flash = layer(Color3.new(1, 1, 1))
	flash.BackgroundTransparency, flash.ZIndex = 1, 3
	return {
		frame = frame,
		fill = fill,
		white = white,
		name = name,
		flash = flash,
		shown = 1,
		trail = 1,
		part = 1,
		jolt = 0,
		till = 0,
	}
end

local function setLong(bar: Long, part: number)
	if part < bar.part - 0.001 then
		bar.jolt = math.max(bar.jolt, math.clamp((bar.part - part) * 9, 0.25, 1))
	elseif part > bar.part + 0.3 then -- someone new
		bar.shown, bar.trail = part, part
	end
	bar.part = part
end

function Bars.boss(name: string, part: number)
	boss.name.Text = string.upper(name)
	boss.till = os.clock() + 0.6
	setLong(boss, part)
end

-- A part of its bar is gone.
function Bars.broken()
	boss.jolt = 2
	boss.flash.BackgroundTransparency = 0
end

local face: any
local faceOf = 0
local function drawRival()
	local id = Players.LocalPlayer:GetAttribute("Rival") :: number?
	local other = id and Players:GetPlayerByUserId(id)
	local human = other and other.Character and other.Character:FindFirstChildOfClass("Humanoid")
	if not other or not human then
		return
	end
	rival.till = os.clock() + 0.2
	rival.name.Text = other.DisplayName
	setLong(rival, math.clamp(human.Health / math.max(human.MaxHealth, 1), 0, 1))
	if faceOf ~= other.UserId then
		faceOf = other.UserId
		face.Image = `rbxthumb://type=AvatarHeadShot&id={other.UserId}&w=48&h=48`
	end
end

local function fit(bar: any, part: number, inset: number)
	bar.Size = UDim2.new(math.clamp(part, 0, 1), -inset * 2 * part, 1, -inset * 2)
	bar.Visible = part > 0.004
end

-- In a crowd the names would lie on top of each other: the nearest ones win.
local namesAt = 0
local function sortNames()
	local camera, found = workspace.CurrentCamera, {}
	for bar in live do
		local head = bar.gui.Parent
		if bar.name and head and head:IsA("BasePart") and head:IsDescendantOf(workspace) then
			local spot, seen =
				camera:WorldToViewportPoint(head.Position + bar.gui.StudsOffsetWorldSpace)
			if seen and spot.Z < bar.gui.MaxDistance then
				table.insert(found, { name = bar.name, x = spot.X, y = spot.Y, far = spot.Z })
			end
		end
	end
	table.sort(found, function(a, b)
		return a.far < b.far
	end)
	for index, each in found do
		local free = true
		for before = 1, index - 1 do
			local other = found[before]
			if
				other.name.Visible
				and math.abs(other.x - each.x) < 112
				and math.abs(other.y - each.y) < 20
			then
				free = false
				break
			end
		end
		each.name.Visible = free
	end
end

local function step(dt: number)
	if os.clock() > namesAt then
		namesAt = os.clock() + 0.2
		sortNames()
	end
	local still = GuiService.ReducedMotionEnabled
	for bar in live do
		if not bar.gui.Parent or not bar.gui.Parent.Parent then
			if not bar.gui:IsDescendantOf(game) and bar.part <= 0 then
				live[bar] = nil
			end
			continue
		end
		if bar.shown == bar.part and bar.trail == bar.part and bar.jolt < 0.02 then
			continue -- at rest
		end
		bar.shown += (bar.part - bar.shown) * math.min(1, dt * 22)
		bar.shown = if math.abs(bar.shown - bar.part) < 0.003 then bar.part else bar.shown
		bar.trail = if bar.trail > bar.shown
			then math.max(bar.shown, bar.trail - dt * 0.55)
			else bar.shown
		bar.jolt *= math.max(0, 1 - dt * 9)
		fit(bar.fill, bar.shown, 1)
		fit(bar.white, bar.trail, 1)
		if bar.name then
			bar.color = tint(bar.shown)
		end
		bar.fill.BackgroundColor3 = bar.color:Lerp(Color3.new(1, 1, 1), math.min(1, bar.jolt))
		if not still then
			bar.back.Size = UDim2.fromScale(1 + bar.jolt * 0.12, 1 + bar.jolt * 0.7)
			bar.back.Rotation = math.sin(os.clock() * 60) * bar.jolt * 5
		end
	end
	drawRival()
	for _, bar in { boss, rival } do
		local on = os.clock() < bar.till
		bar.frame.Visible = on
		if not on then
			bar.part, bar.shown, bar.trail = 1, 1, 1
			continue
		end
		bar.shown += (bar.part - bar.shown) * math.min(1, dt * 18)
		bar.trail = if bar.trail > bar.shown
			then math.max(bar.shown, bar.trail - dt * 0.22)
			else bar.shown
		bar.jolt *= math.max(0, 1 - dt * 8)
		fit(bar.fill, bar.shown, 3)
		fit(bar.white, bar.trail, 3)
		bar.flash.BackgroundTransparency += (1 - bar.flash.BackgroundTransparency) * math.min(
			1,
			dt * 7
		)
		bar.name.Position =
			UDim2.fromOffset(if still then 0 else math.sin(os.clock() * 70) * bar.jolt * 4, 0)
		bar.frame.Rotation = if still then 0 else math.sin(os.clock() * 55) * bar.jolt * 0.9
	end
end

-- `holder`: the column at the top of the screen, under the goal.
function Bars.start(holder: Instance)
	boss = long(holder, 420, Theme.Pair.Red, 1, Powers.Broken.parts)
	rival = long(holder, 260, Theme.Pair.Violet, 2, 1)
	face = new("ImageLabel", rival.frame, {
		BackgroundColor3 = Theme.Pair.Violet[2],
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(0, -4, 0.5, 2),
		Size = UDim2.fromOffset(40, 40),
	})
	Theme.round(face, 10)
	Theme.outline(face, 3)
	RunService.PreRender:Connect(step)
end

return Bars
