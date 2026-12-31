--!strict
-- The battle buttons and the health bar above them, in the owner's pick, "Candy tiles" (2026-12-31):
-- chunky tiles with an outline in their own colour, a light rim, a thick lower lip and a white icon,
-- over a faint moving pattern and a sweep of light. Every attack has its own colours, pattern and way
-- of moving. The big gold one is the finishing move: it fills up as the player fights.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Powers = require(ReplicatedStorage.Shared.Powers)
local Theme = require(script.Parent.Theme)

type Tile = {
	slot: any,
	scale: UIScale,
	edge: any,
	lip: any,
	face: any,
	colors: UIGradient,
	pattern: any,
	bits: { any },
	sweep: any,
	icon: any,
	cover: any,
	count: any,
	kind: string, -- its pattern
	readyAt: number,
	wait: number,
	popAt: number,
	big: boolean,
}

local Battle = {}
Battle.onPress = function(_slot: string) end

local new = Theme.new
local GOLD = { Color3.fromRGB(255, 226, 50), Color3.fromRGB(245, 138, 0) }
local LINE, LIP, CORNER = 4, 7, 20
local tiles: { [string]: Tile } = {}
local holder: any
local health: any
local shownHealth, trail = 1, 1
local power, shownPower = 0, 0
local MIDDLE, ICON = 0.46, 0.62 -- the icon: how far down its middle is, and its size

local function makeTile(slot: string, key: string?): Tile
	local big = slot == "ult"
	local place = new("Frame", holder, { Name = slot, BackgroundTransparency = 1 })
	local button = new("TextButton", place, {
		Name = "Press",
		Text = "",
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
	})
	Theme.round(button, CORNER)
	local scale = new("UIScale", button, {})
	local lip = new("Frame", button, {
		Position = UDim2.fromOffset(LINE, LINE),
		Size = UDim2.new(1, -LINE * 2, 1, -LINE * 2),
	})
	Theme.round(lip, CORNER - LINE)
	-- a CanvasGroup cuts everything inside it to the round corners, turned pictures too
	local face = new("CanvasGroup", button, {
		BackgroundColor3 = Color3.new(1, 1, 1),
		Position = UDim2.fromOffset(LINE, LINE),
		Size = UDim2.new(1, -LINE * 2, 1, -LINE * 2 - LIP),
	})
	Theme.round(face, CORNER - LINE)
	local colors = Theme.backdrop(face, GOLD, 90)
	local pattern = Theme.pattern(face, "burst", 0.8)
	local bits = {}
	for index = 1, 3 do
		bits[index] = Theme.icon(face, "coins", 13)
		bits[index].ImageTransparency = 0.7
	end
	local sweep = new("Frame", face, {
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.6,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Rotation = 20,
		Size = UDim2.fromScale(0.22, 2),
	})
	local cover = new("Frame", face, {
		BackgroundColor3 = if big then Color3.fromRGB(74, 44, 150) else Color3.fromRGB(8, 10, 18),
		BackgroundTransparency = if big then 0.12 else 0.34,
		Size = UDim2.fromScale(1, 0),
	})
	local rim = new("Frame", face, { -- the light rim, over everything but the icon
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
	})
	Theme.round(rim, CORNER - LINE)
	new("UIStroke", rim, {
		Color = Color3.new(1, 1, 1),
		Transparency = 0.5,
		Thickness = 3,
		BorderStrokePosition = Enum.BorderStrokePosition.Inner,
	})
	local icon = Theme.icon(button, "coins", 10, Color3.new(1, 1, 1))
	icon.Position = UDim2.fromScale(0.5, MIDDLE)
	icon.Size = UDim2.fromScale(ICON, ICON)
	local count = Theme.text(button, "", if big then 24 else 26, {
		Size = UDim2.fromScale(1, MIDDLE * 2),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	Theme.outline(count, 2.5)
	local cap: any = nil
	if key then
		cap = Theme.text(button, key, 13, { -- on the lip, half over the edge
			Name = "Key",
			BackgroundTransparency = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 1, -4),
			Size = UDim2.fromOffset(if #key > 1 then 42 else 24, 22),
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		Theme.round(cap, 7)
	end
	-- on the press, not the release: a fight cannot wait for the thumb to lift
	button.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			Battle.onPress(slot)
		end
	end)
	return {
		slot = place,
		scale = scale,
		edge = { button, cap },
		lip = lip,
		face = face,
		colors = colors,
		pattern = pattern,
		bits = bits,
		sweep = sweep,
		icon = icon,
		cover = cover,
		count = count,
		kind = "burst",
		readyAt = 0,
		wait = 1,
		popAt = 0,
		big = big,
	}
end

local function paint(slot: string, icon: string, colors: { Color3 }, kind: string)
	local tile = tiles[slot]
	tile.kind = kind
	tile.colors.Color = ColorSequence.new(colors[1], colors[2])
	tile.lip.BackgroundColor3 = colors[2]:Lerp(Theme.Color.Outline, 0.38)
	for _, each in tile.edge do
		each.BackgroundColor3 = Theme.edge(colors[2])
	end
	Theme.setPattern(tile.pattern, kind)
	Theme.setIcon(tile.icon, icon)
	for _, bit in tile.bits do
		Theme.setIcon(bit, icon)
	end
end

function Battle.set(style: string, ult: string)
	local info = Powers.Styles[style]
	for index, slot in { "one", "two" } do
		local move = Powers.Moves[info.moves[index]]
		paint(slot, move.icon, move.colors, move.pattern)
	end
	paint("dash", Powers.Dash.icon, Powers.Dash.colors, Powers.Dash.pattern)
	paint("ult", Powers.Ults[ult].icon, GOLD, "burst")
end

function Battle.setPower(value: number)
	if value >= 100 and power < 100 then
		tiles.ult.popAt = os.clock()
	end
	if value > power + 5 then -- a big piece: the button jumps
		tiles.ult.popAt = os.clock()
	end
	power = value
end

function Battle.full(): boolean
	return power >= 100
end

function Battle.waiting(slot: string): boolean
	return os.clock() < tiles[slot].readyAt
end

-- Stars fly out of a pressed button.
local function stars(tile: Tile)
	local color = tile.colors.Color.Keypoints[1].Value
	for index = 1, 8 do
		local angle = index * math.pi / 4
		local bit =
			Theme.icon(tile.slot, "star", 20, if index % 2 == 0 then Color3.new(1, 1, 1) else color)
		bit.ZIndex = 5
		local goal = {
			Position = UDim2.new(0.5, math.cos(angle) * 78, 0.5, math.sin(angle) * 78),
			Rotation = 200,
			Size = UDim2.fromOffset(4, 4),
			ImageTransparency = 0.6,
		}
		TweenService:Create(bit, TweenInfo.new(0.5, Enum.EasingStyle.Quad), goal):Play()
		task.delay(0.5, bit.Destroy, bit)
	end
end

-- A press that worked: stars, a squash, and the wait begins.
function Battle.used(slot: string, wait: number)
	local tile = tiles[slot]
	tile.readyAt, tile.wait, tile.popAt = os.clock() + wait, math.max(wait, 0.01), os.clock()
	if not GuiService.ReducedMotionEnabled then
		stars(tile)
	end
end

-- Each button's icon moves in its own way.
local MOTION: { [string]: (any, number) -> () } = {
	one = function(icon, now) -- swings
		icon.Rotation = math.sin(now * 4) * 17
	end,
	two = function(icon, now) -- shakes
		icon.Rotation = math.sin(now * 7) * 11
		icon.Size = UDim2.fromScale(ICON, ICON + math.sin(now * 7) * 0.05)
	end,
	dash = function(icon, now) -- zips
		local t = now % 1.1 / 1.1
		local x = if t < 0.6
			then 0
			elseif t < 0.75 then -0.09 * (t - 0.6) / 0.15
			else 0.12 * (1 - t) / 0.25
		icon.Position = UDim2.fromScale(0.5 + x, MIDDLE)
	end,
	ult = function(icon, now) -- hops
		local hop = math.max(0, math.sin(now * 5.5))
		icon.Position = UDim2.fromScale(0.5, MIDDLE - hop * 0.08)
		icon.Rotation = -hop * 9
	end,
}

-- The health bar --------------------------------------------------------------------------

local HEALTHY = { Color3.fromRGB(72, 240, 52), Color3.fromRGB(22, 184, 40) }
local HURT = { Color3.fromRGB(255, 122, 92), Color3.fromRGB(222, 38, 48) }

-- A layer of the bar, as wide as the bar itself; `cut` shows only the first part of it, so a nearly
-- empty bar keeps its round corner.
local function layer(on: Instance, colors: ColorSequence): UIGradient
	local frame = new("Frame", on, {
		BackgroundColor3 = Color3.new(1, 1, 1),
		Position = UDim2.fromOffset(3, 3),
		Size = UDim2.new(1, -6, 1, -6),
	})
	Theme.round(frame, 6)
	return new("UIGradient", frame, { Color = colors })
end

local function cut(gradient: UIGradient, part: number)
	local at = math.clamp(part, 0.002, 0.997)
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, if part <= 0 then 1 else 0),
		NumberSequenceKeypoint.new(at, if part <= 0 then 1 else 0),
		NumberSequenceKeypoint.new(at + 0.001, if part >= 1 then 0 else 1),
		NumberSequenceKeypoint.new(1, if part >= 1 then 0 else 1),
	})
end

local function makeHealth(gui: Instance)
	local frame = new("Frame", gui, { Name = "Health", AnchorPoint = Vector2.new(1, 1) })
	Theme.round(frame, 9)
	local back = new("Frame", frame, {
		Position = UDim2.fromOffset(3, 3),
		Size = UDim2.new(1, -6, 1, -6),
	})
	Theme.round(back, 6)
	local white = layer(frame, ColorSequence.new(Color3.fromRGB(255, 244, 214)))
	local fill = layer(frame, ColorSequence.new(HEALTHY[1]))
	-- the lower half is a shade darker, as on the picture
	local shade = new("Frame", (fill :: any).Parent, {
		BackgroundColor3 = Color3.new(),
		BackgroundTransparency = 0.84,
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromScale(1, 0.5),
	})
	Theme.round(shade, 6)
	local heart = Theme.icon(frame, "heart", 22, Color3.new(1, 1, 1))
	heart.Position = UDim2.new(0, 17, 0.5, 0)
	health =
		{ frame = frame, back = back, white = white, fill = fill, heart = heart, hurt = nil :: any }
end

local function drawHealth(now: number, still: boolean)
	local character = Players.LocalPlayer.Character
	local human = character and character:FindFirstChildOfClass("Humanoid")
	local part = if human then math.clamp(human.Health / math.max(human.MaxHealth, 1), 0, 1) else 0
	shownHealth += (part - shownHealth) * 0.35
	if math.abs(part - shownHealth) < 0.002 then
		shownHealth = part
	end
	-- what was just lost stays white for a moment
	trail = if trail > shownHealth then math.max(shownHealth, trail - 0.008) else shownHealth
	cut(health.fill, shownHealth)
	cut(health.white, trail)
	local hurt = part < 0.3
	if hurt ~= health.hurt then
		health.hurt = hurt
		local colors = if hurt then HURT else HEALTHY
		health.fill.Color = ColorSequence.new(colors[1])
		health.frame.BackgroundColor3 = Theme.edge(colors[2])
		health.back.BackgroundColor3 = colors[2]:Lerp(Theme.Color.Outline, 0.55)
	end
	local beat = if hurt and not still then math.max(0, math.sin(now * 9)) * 6 else 0
	health.heart.Size = UDim2.fromOffset(22 + beat, 22 + beat)
end

local function animate()
	local now = os.clock()
	local still = GuiService.ReducedMotionEnabled
	drawHealth(now, still)
	shownPower += (power - shownPower) * 0.2
	local order = 0
	for slot, tile in tiles do
		order += 1
		local left = tile.readyAt - now
		local ready = left <= 0
		if tile.big then
			ready = power >= 100
			tile.cover.Size = UDim2.fromScale(1, math.clamp(1 - shownPower / 100, 0, 1))
			tile.count.Text = if ready then "" else `{math.floor(power)}%`
		else
			tile.cover.Size = UDim2.fromScale(1, math.clamp(left / tile.wait, 0, 1))
			tile.count.Text = if left > 0.95 then tostring(math.ceil(left)) else ""
			if ready and tile.readyAt > 0 then -- back again: a little bounce
				tile.readyAt, tile.popAt = 0, now
			end
		end
		tile.icon.ImageTransparency = if ready then 0 else 0.55
		tile.face.GroupColor3 = if ready or tile.big
			then Color3.new(1, 1, 1)
			else Color3.fromRGB(150, 150, 165)
		local since = now - tile.popAt
		local pop = if since < 0.4
			then math.sin(since / 0.4 * math.pi * 2) * (0.4 - since) * -0.5
			else 0
		local pulse = if ready and not still then math.sin(now * 3.4 + order * 1.6) * 0.028 else 0
		tile.scale.Scale = 1 + pop + pulse * (if tile.big then 1.8 else 1)
		if still or not ready then
			tile.sweep.Visible = false
			continue
		end
		if tile.kind == "burst" then
			tile.pattern.Rotation = now * 40 % 360
		elseif tile.kind == "stripes" then
			tile.pattern.Position = UDim2.fromScale(0.5 + (now * 0.35 % 1) * 0.275, 0.5)
		else
			tile.pattern.Position = UDim2.fromScale(0.5, 0.5 - (now * 0.4 % 1) * 0.4813)
		end
		for index, bit in tile.bits do
			local t = (now * 0.42 + index / 3) % 1
			bit.Position = UDim2.fromScale(0.16 + (index - 1) * 0.34, -0.15 + t * 1.3)
			bit.Rotation = t * 200 + index * 60
		end
		tile.sweep.Visible = true
		tile.sweep.Position =
			UDim2.fromScale(-0.6 + math.min(1, (now * 0.36 + order * 0.2) % 1 * 2.2) * 2.3, 0.5)
		MOTION[slot](tile.icon, now)
	end
end

-- `alive`: the health bar also shows while the hands are full and the buttons are gone.
function Battle.show(on: boolean, alive: boolean)
	holder.Visible = on
	health.frame.Visible = alive
end

-- `touch`: round the thumb's Hit button; otherwise a row at the bottom with its keys.
function Battle.start(gui: Instance, touch: boolean)
	holder = new("Frame", gui, {
		Name = "Battle",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(410, 118),
		AnchorPoint = Vector2.new(0.5, 1),
	})
	makeHealth(gui)
	for slot, key in { one = "Q", two = "E", dash = "Shift", ult = "R" } do
		tiles[slot] = makeTile(slot, if touch then nil else key)
	end
	local function place(slot: string, size: number, right: number, bottom: number)
		local frame = tiles[slot].slot
		frame.AnchorPoint = Vector2.new(1, 1)
		frame.Size = UDim2.fromOffset(size, size)
		frame.Position = UDim2.new(1, -right, 1, -bottom)
		tiles[slot].count.TextSize = if size < 70 then 20 else 28
	end
	if not touch then
		Theme.fits(holder)
		Theme.fits(health.frame)
	end
	-- as wide as the buttons it lies over
	local function bar(wide: number, tall: number, right: UDim, bottom: number)
		health.frame.Size = UDim2.fromOffset(wide, tall)
		health.frame.Position = UDim2.new(right, UDim.new(1, -bottom))
	end
	Theme.onScreen(function(scale, compact)
		if touch then
			-- the jump button is in the corner, the Hit button to its left (see Hud)
			holder.Size = UDim2.fromScale(1, 1)
			holder.Position = UDim2.fromScale(0.5, 1)
			if compact then
				place("one", 62, 200, 16)
				place("two", 62, 190, 90)
				place("dash", 62, 274, 16)
				place("ult", 80, 16, 108)
				bar(236, 24, UDim.new(1, -16), 198)
			else
				place("one", 86, 312, 92)
				place("two", 86, 292, 194)
				place("dash", 86, 412, 92)
				place("ult", 112, 60, 216)
				bar(318, 28, UDim.new(1, -60), 338)
			end
		else
			holder.Position = UDim2.new(0.5, 0, 1, -16)
			place("one", 82, 324, 0)
			place("two", 82, 226, 0)
			place("dash", 82, 128, 0)
			place("ult", 114, 2, 0)
			-- 77: from the middle of the row to the right side of the dash
			bar(278, 26, UDim.new(0.5, 77 * scale), 16 + 90 * scale)
		end
	end)
	RunService.PreRender:Connect(animate)
end

return Battle
