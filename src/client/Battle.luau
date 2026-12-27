--!strict
-- The battle buttons, in the owner's pick, the "VIP" look: a bright tile with a moving pattern, tiny
-- icons falling behind and a sweep of light. Every attack has its own colours, pattern and way of
-- moving. The big gold one is the finishing move: it fills up as the player fights.
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Powers = require(ReplicatedStorage.Shared.Powers)
local Theme = require(script.Parent.Theme)

type Tile = {
	slot: any,
	scale: UIScale,
	face: any,
	colors: UIGradient,
	pattern: any,
	hatch: any,
	bits: { any },
	sweep: any,
	icon: any,
	name: any,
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
local BLACK = Color3.fromRGB(6, 8, 14)
local tiles: { [string]: Tile } = {}
local holder: any
local power, shownPower = 0, 0

local function makeTile(slot: string, key: string?): Tile
	local big = slot == "ult"
	local place = new("Frame", holder, { Name = slot, BackgroundTransparency = 1 })
	local button = new("TextButton", place, {
		Name = "Press",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = BLACK,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
	})
	Theme.round(button, 20)
	local scale = new("UIScale", button, {})
	-- a CanvasGroup cuts everything inside it to the round corners, turned pictures too
	local face = new("CanvasGroup", button, {
		BackgroundColor3 = Color3.new(1, 1, 1),
		Position = UDim2.fromOffset(5, 5),
		Size = UDim2.new(1, -10, 1, -10),
	})
	Theme.round(face, 15)
	local colors = Theme.backdrop(face, GOLD, 90)
	local pattern = Theme.pattern(face, "burst", 0.72)
	local hatch = Theme.pattern(face, "hatch", 0.86)
	local bits = {}
	for index = 1, 3 do
		bits[index] = Theme.icon(face, "coins", 13)
		bits[index].ImageTransparency = 0.45
	end
	new("Frame", face, { -- a dark lip at the bottom
		BackgroundColor3 = Color3.new(),
		BackgroundTransparency = 0.76,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 7),
	})
	new("Frame", face, {
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.45,
		Size = UDim2.new(1, 0, 0, 3),
	})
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
	local icon = Theme.icon(button, "coins", 10)
	icon.Position = UDim2.fromScale(0.5, 0.41)
	icon.Size = UDim2.fromScale(0.52, 0.52)
	local name = Theme.text(button, "", 14, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -7),
		Size = UDim2.new(1, 16, 0, 16),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	Theme.outline(name, 2)
	local count = Theme.text(button, "", if big then 24 else 26, {
		Size = UDim2.fromScale(1, 0.82),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	Theme.outline(count, 2.5)
	if key then
		local cap = Theme.text(button, key, 13, {
			Name = "Key",
			BackgroundTransparency = 0,
			BackgroundColor3 = BLACK,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -6, 0, 4),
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
		face = face,
		colors = colors,
		pattern = pattern,
		hatch = hatch,
		bits = bits,
		sweep = sweep,
		icon = icon,
		name = name,
		cover = cover,
		count = count,
		kind = "burst",
		readyAt = 0,
		wait = 1,
		popAt = 0,
		big = big,
	}
end

local function paint(slot: string, icon: string, name: string, colors: { Color3 }, kind: string)
	local tile = tiles[slot]
	tile.kind = kind
	tile.name.Text = name
	tile.colors.Color = ColorSequence.new(colors[1], colors[2])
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
		paint(slot, move.icon, move.name, move.colors, move.pattern)
	end
	paint("dash", Powers.Dash.icon, Powers.Dash.name, Powers.Dash.colors, Powers.Dash.pattern)
	paint("ult", Powers.Ults[ult].icon, Powers.Ults[ult].name, GOLD, "burst")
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
		icon.Size = UDim2.fromScale(0.52, 0.52 + math.sin(now * 7) * 0.05)
	end,
	dash = function(icon, now) -- zips
		local t = now % 1.1 / 1.1
		local x = if t < 0.6
			then 0
			elseif t < 0.75 then -0.09 * (t - 0.6) / 0.15
			else 0.12 * (1 - t) / 0.25
		icon.Position = UDim2.fromScale(0.5 + x, 0.41)
	end,
	ult = function(icon, now) -- hops
		local hop = math.max(0, math.sin(now * 5.5))
		icon.Position = UDim2.fromScale(0.5, 0.41 - hop * 0.08)
		icon.Rotation = -hop * 9
	end,
}

local function animate()
	local now = os.clock()
	local still = GuiService.ReducedMotionEnabled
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

function Battle.show(on: boolean)
	holder.Visible = on
end

-- `touch`: round the thumb's Hit button; otherwise a row at the bottom with its keys.
function Battle.start(gui: Instance, touch: boolean)
	holder = new("Frame", gui, {
		Name = "Battle",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(410, 112),
		AnchorPoint = Vector2.new(0.5, 1),
	})
	for slot, key in { one = "Q", two = "E", dash = "Shift", ult = "R" } do
		tiles[slot] = makeTile(slot, if touch then nil else key)
	end
	local function place(slot: string, size: number, right: number, bottom: number)
		local frame = tiles[slot].slot
		frame.AnchorPoint = Vector2.new(1, 1)
		frame.Size = UDim2.fromOffset(size, size)
		frame.Position = UDim2.new(1, -right, 1, -bottom)
		tiles[slot].name.TextSize = if size < 70 then 11 elseif size < 90 then 14 else 17
		tiles[slot].count.TextSize = if size < 70 then 20 else 28
	end
	if not touch then
		Theme.fits(holder)
	end
	Theme.onScreen(function(_, compact)
		if touch then
			-- the jump button is in the corner, the Hit button to its left (see Hud)
			holder.Size = UDim2.fromScale(1, 1)
			holder.Position = UDim2.fromScale(0.5, 1)
			if compact then
				place("one", 62, 200, 16)
				place("two", 62, 190, 90)
				place("dash", 62, 274, 16)
				place("ult", 80, 16, 108)
			else
				place("one", 86, 312, 92)
				place("two", 86, 292, 194)
				place("dash", 86, 412, 92)
				place("ult", 112, 60, 216)
			end
		else
			holder.Position = UDim2.new(0.5, 0, 1, -16)
			place("one", 82, 328, 0)
			place("two", 82, 230, 0)
			place("dash", 82, 132, 0)
			place("ult", 108, 4, 0)
		end
	end)
	RunService.PreRender:Connect(animate)
end

return Battle
