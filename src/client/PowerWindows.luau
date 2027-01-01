--!strict
-- The "Class" window: a hero card for each player class, and a medal for every finishing move.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Journey = require(ReplicatedStorage.Shared.Journey)
local Powers = require(ReplicatedStorage.Shared.Powers)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Wire = require(ReplicatedStorage.Shared.Wire)
local ShopWindow = require(script.Parent.ShopWindow)
local Theme = require(script.Parent.Theme)

local PowerWindows = {}

local Color = Theme.Color
local new = Theme.new
local act = Wire.get("Act")
local WHITE = Color3.new(1, 1, 1)
local MID = Vector2.new(0.5, 0.5)
local moves: Theme.Window
local state: any = nil
local spinning: { { image: any, kind: string } } = {} -- patterns that move while a window is open

-- A moving pattern, cut to the corners of what it lies on.
local function patterned(
	parent: Instance,
	pair: Theme.Pair,
	kind: string,
	see: number,
	radius: UDim
): any
	local group = new("CanvasGroup", parent, {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 0,
	})
	new("UICorner", group, { CornerRadius = radius })
	local colors = Theme.backdrop(group, pair, 90)
	local entry = { image = Theme.pattern(group, kind, see), kind = kind }
	table.insert(spinning, entry)
	return {
		group = group,
		set = function(now: Theme.Pair, pattern: string)
			colors.Color = ColorSequence.new(now[1], now[2])
			entry.kind = pattern
			entry.image.Position, entry.image.Rotation = UDim2.fromScale(0.5, 0.5), 0
			Theme.setPattern(entry.image, pattern)
		end,
	}
end

-- A round medal in the colours and pattern of a rarity.
local function medal(parent: Instance, ult: any): any
	local frame =
		new("Frame", parent, { BackgroundColor3 = Color.Outline, Size = UDim2.fromScale(1, 1) })
	local half = UDim.new(0.5, 0)
	new("UICorner", frame, { CornerRadius = half })
	local rarity = Powers.Rarity[ult.rarity]
	local rim = new("Frame", frame, { -- the raised edge of the medal
		AnchorPoint = MID,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -6, 1, -6),
	})
	new("UICorner", rim, { CornerRadius = half })
	local inner = new("Frame", rim, {
		AnchorPoint = MID,
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.86, 0.86),
	})
	local art = patterned(inner, rarity.colors, rarity.pattern, 0.72, half)
	local icon = Theme.icon(inner, ult.icon, 10)
	icon.Size = UDim2.fromScale(0.66, 0.66)
	local shine = new("Frame", inner, { -- light on the glass
		AnchorPoint = MID,
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.45,
		Position = UDim2.fromScale(0.27, 0.2),
		Rotation = -38,
		Size = UDim2.fromScale(0.26, 0.11),
	})
	new("UICorner", shine, { CornerRadius = half })
	return {
		frame = frame,
		icon = icon,
		show = function(open: boolean)
			art.set(if open then rarity.colors else Theme.Pair.Grey, rarity.pattern)
			rim.BackgroundColor3 = if open
				then rarity.colors[1]:Lerp(WHITE, 0.45)
				else Color3.fromRGB(176, 180, 196)
			icon.ImageTransparency = if open then 0 else 0.35
		end,
	}
end

-- Moves ---------------------------------------------------------------------------------------

local styleCards: { [string]: any } = {}
local ultCards: { [string]: any } = {}

local function ring(on: any, radius: number): any
	local stroke = new("UIStroke", on, {
		Color = Color.Accent,
		Thickness = 5,
		Enabled = false,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
	on:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0, radius)
	return stroke
end

local function makeMoves()
	moves = Theme.window("Moves", "Your class", Theme.Pair.Red, 760, 460, "StyleSword")
	local body = moves.body
	local cards = new("Frame", body, { BackgroundTransparency = 1 })
	local medals = new("Frame", body, {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
	})
	for name, style in Powers.Styles do
		local pair = { style.glow:Lerp(WHITE, 0.12), style.glow:Lerp(Color.Outline, 0.36) }
		local card, plate = Theme.candy(cards, pair, 24, {
			Name = "Style" .. name,
			AnchorPoint = MID,
		}, function()
			if Rules.hasStyle(state, name) then
				act:FireServer("Style", name)
			else
				ShopWindow.open(name)
			end
		end)
		local art = patterned(plate.face, pair, "burst", 0.86, UDim.new(0, 21))
		local icon = Theme.icon(plate.face, style.icon, 88)
		local title = Theme.label(plate.face, style.name, 24, {})
		-- 24 outside, 3 of outline and a gap of 8 leave 13 for the strip inside
		local strip = new(
			"Frame",
			plate.face,
			{ BackgroundColor3 = Color.Outline, BackgroundTransparency = 0.55 }
		)
		Theme.round(strip, 13)
		local line = Theme.text(strip, style.line, 14, {
			Font = Theme.Body,
			AnchorPoint = MID,
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -14, 1, 0),
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		styleCards[name] = {
			card = card,
			plate = plate,
			art = art,
			pair = pair,
			icon = icon,
			line = line,
			edge = ring(card, 24),
		}
		Theme.onScreen(function(_, compact)
			card.Position = UDim2.fromScale((style.order - 0.5) / 5, 0.5)
			card.Size = UDim2.new(1 / 5, -10, 1, -14)
			if compact then
				icon.Position, icon.Size = UDim2.new(0.5, 0, 0, 28), UDim2.fromOffset(42, 42)
				title.Position, title.Size, title.TextSize =
					UDim2.new(0, 0, 1, -66), UDim2.new(1, 0, 0, 22), 15
				strip.Position, strip.Size = UDim2.new(0, 6, 1, -42), UDim2.new(1, -12, 0, 36)
				line.TextSize = 11
			else
				icon.Position, icon.Size = UDim2.fromScale(0.5, 0.29), UDim2.fromOffset(88, 88)
				title.Position, title.Size, title.TextSize =
					UDim2.new(0, 0, 1, -98), UDim2.new(1, 0, 0, 28), 21
				strip.Position, strip.Size = UDim2.new(0, 8, 1, -64), UDim2.new(1, -16, 0, 56)
				line.TextSize = 14
			end
		end)
	end
	local heading = Theme.label(medals, "Finishing move", 20, { Size = UDim2.new(1, 0, 0, 22) })
	for name, ult in Powers.Ults do
		local button = Theme.button(medals, Color.Outline, {
			Name = "Ult" .. name,
			AnchorPoint = MID,
			BackgroundTransparency = 1,
		}, function()
			act:FireServer("PickUlt", name)
		end)
		local made = medal(button, ult)
		local lock = Theme.icon(button, "locked", 30)
		lock.Position, lock.ZIndex = UDim2.fromScale(0.82, 0.84), 3
		local label = Theme.label(medals, ult.name, 14, { AnchorPoint = Vector2.new(0.5, 0) })
		local note = Theme.label(medals, "", 12, { AnchorPoint = Vector2.new(0.5, 0) })
		ultCards[name] =
			{ edge = ring(button, 999), medal = made, lock = lock, note = note, was = "" }
		Theme.onScreen(function(_, compact)
			local size = if compact then 52 else 70
			local x = (ult.order - 0.5) / 6
			local top = if compact then 22 else 34
			button.Size = UDim2.fromOffset(size, size)
			button.Position = UDim2.new(x, 0, 0, top + size / 2)
			lock.Size = UDim2.fromOffset(size * 0.42, size * 0.42)
			label.Position = UDim2.new(x, 0, 0, top + size + 5)
			label.Size = UDim2.new(1 / 6, 0, 0, 15)
			label.TextSize = if compact then 11 else 13
			note.Position = UDim2.new(x, 0, 0, top + size + (if compact then 19 else 22))
			note.Size = UDim2.new(1 / 6, 0, 0, 13)
			note.TextSize = if compact then 10 else 12
		end)
	end
	Theme.onScreen(function(_, compact)
		local low = if compact then 110 else 146
		medals.Size = UDim2.new(1, 0, 0, low)
		cards.Size = UDim2.new(1, 0, 1, -low - (if compact then 2 else 10))
		heading.TextSize = if compact then 15 else 20
		heading.Position = UDim2.fromOffset(0, if compact then -4 else 0)
	end)
end

local function drawMoves()
	for name, card in styleCards do
		local style = Powers.Styles[name]
		local open, on = Rules.hasStyle(state, name), state.style == name
		on = on and open
		card.edge.Enabled = on
		card.art.set(if open then card.pair else Theme.Pair.Slate, "burst")
		card.plate.tint(if open then card.pair else Theme.Pair.Slate)
		card.line.Text = if on
			then "You use this one"
			elseif open then style.line
			elseif Rules.inShop(state, name) then `In the shop: {style.price} coins`
			else `Beat level {Journey.levelOf("class", name)}`
		Theme.setIcon(card.icon, if open then style.icon else "locked")
	end
	for name, card in ultCards do
		local ult = Powers.Ults[name]
		local open = Rules.hasUlt(state, name)
		local on = open and state.ult == name
		card.edge.Enabled = on
		card.lock.Visible = not open
		if card.was ~= tostring(open) then
			card.was = tostring(open)
			card.medal.show(open)
		end
		card.note.TextColor3 = if on
			then Color.Accent
			elseif open then Powers.Rarity[ult.rarity].colors[1]
			else Color.Muted
		card.note.Text = if on
			then "In use"
			elseif open then ult.rarity
			elseif ult.style then Powers.Styles[ult.style].name
			else `Beat level {Journey.levelOf("ult", name)}`
	end
end

function PowerWindows.toggleMoves()
	moves.toggle()
	PowerWindows.update(state)
end

function PowerWindows.update(now: any)
	state = now
	if state and moves.shown() then
		drawMoves()
	end
end

function PowerWindows.start()
	makeMoves()
	RunService.PreRender:Connect(function()
		if not moves.shown() then
			return
		end
		local now = os.clock()
		for index = #spinning, 1, -1 do
			local each = spinning[index]
			if not each.image:IsDescendantOf(game) then
				table.remove(spinning, index)
			elseif each.kind == "burst" then
				each.image.Rotation = now * 24 % 360
			elseif each.kind == "stripes" then
				each.image.Position = UDim2.fromScale(0.5 + (now * 0.2 % 1) * 0.275, 0.5)
			elseif each.kind == "dots" then
				each.image.Position = UDim2.fromScale(0.5, 0.5 - (now * 0.2 % 1) * 0.4813)
			end
		end
	end)
end

return PowerWindows
