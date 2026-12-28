--!strict
-- Two windows. "Moves": three hero cards for the fighting styles, and a medal for every finishing
-- move. "Loot boxes": a gift with everything that can be inside floating over it, each with its
-- odds. Boxes cost coins only.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Powers = require(ReplicatedStorage.Shared.Powers)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Wire = require(ReplicatedStorage.Shared.Wire)
local Sounds = require(script.Parent.Sounds)
local Theme = require(script.Parent.Theme)

local PowerWindows = {}

local Color = Theme.Color
local new = Theme.new
local act = Wire.get("Act")
local WHITE = Color3.new(1, 1, 1)
local MID = Vector2.new(0.5, 0.5)
local moves: Theme.Window
local boxes: Theme.Window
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
	moves = Theme.window("Moves", "Moves", Theme.Pair.Red, 680, 460, "StyleSword")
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
			act:FireServer("Style", name)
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
			card.Position = UDim2.fromScale((style.order - 0.5) / 3, 0.5)
			card.Size = UDim2.new(1 / 3, -14, 1, -14)
			if compact then
				icon.Position, icon.Size = UDim2.new(0, 34, 0.32, 0), UDim2.fromOffset(46, 46)
				title.Position, title.Size, title.TextSize =
					UDim2.fromOffset(58, 0), UDim2.new(1, -62, 0.64, 0), 17
				strip.Position, strip.Size = UDim2.new(0, 8, 1, -42), UDim2.new(1, -16, 0, 34)
				line.TextSize = 12
			else
				icon.Position, icon.Size = UDim2.fromScale(0.5, 0.29), UDim2.fromOffset(88, 88)
				title.Position, title.Size, title.TextSize =
					UDim2.new(0, 0, 1, -84), UDim2.new(1, 0, 0, 28), 24
				strip.Position, strip.Size = UDim2.new(0, 8, 1, -48), UDim2.new(1, -16, 0, 40)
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
			local x = (ult.order - 0.5) / 8
			local top = if compact then 22 else 34
			button.Size = UDim2.fromOffset(size, size)
			button.Position = UDim2.new(x, 0, 0, top + size / 2)
			lock.Size = UDim2.fromOffset(size * 0.42, size * 0.42)
			label.Position = UDim2.new(x, 0, 0, top + size + 5)
			label.Size = UDim2.new(1 / 8, 0, 0, 15)
			label.TextSize = if compact then 11 else 13
			note.Position = UDim2.new(x, 0, 0, top + size + (if compact then 19 else 22))
			note.Size = UDim2.new(1 / 8, 0, 0, 13)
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
		card.edge.Enabled = on
		card.art.set(if open then card.pair else Theme.Pair.Slate, "burst")
		card.plate.tint(if open then card.pair else Theme.Pair.Slate)
		card.line.Text = if on
			then "You use this one"
			elseif open then style.line
			else `Beat a level {style.unlock} camp`
		Theme.setIcon(card.icon, if open then style.icon else "locked")
	end
	for name, card in ultCards do
		local ult = Powers.Ults[name]
		local open, on = Rules.hasUlt(state, name), state.ult == name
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
			else "Loot box"
	end
end

-- Loot boxes ------------------------------------------------------------------------------------

local openPlate: Theme.Plate
local sureLine: any
local stage: any -- the shelf view: prizes and the gift
local prizes: { [string]: any } = {}
local reveal: any
local queue: { any } = {}
local busy = false

-- A gift: a box with a ribbon round it, and a lid with a bow. `lid` can fly off.
local function gift(parent: Instance, wide: number, tall: number): (any, any)
	local PINK, GOLD =
		{ Color3.fromRGB(255, 122, 190), Color3.fromRGB(196, 58, 214) }, Theme.Pair.Gold
	local whole = new("Frame", parent, {
		Name = "Gift",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(wide, tall),
	})
	local cap = math.floor(tall * 0.27)
	local base = Theme.plate(whole, PINK, 16, {
		Position = UDim2.fromOffset(wide * 0.05, cap - 8),
		Size = UDim2.new(0.9, 0, 1, 8 - cap),
	})
	patterned(base.face, PINK, "stripes", 0.82, UDim.new(0, 13))
	new("Frame", base.face, { -- the ribbon round the box
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = GOLD[1],
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromScale(0.13, 1),
	})
	local lid = new(
		"Frame",
		whole,
		{ BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, cap), ZIndex = 2 }
	)
	local top = Theme.plate(
		lid,
		{ PINK[1]:Lerp(WHITE, 0.2), PINK[1] },
		12,
		{ Size = UDim2.fromScale(1, 1) }
	)
	new("Frame", top.face, {
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = GOLD[1],
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromScale(0.13, 1),
	})
	local bow = Theme.shape(lid, "bow", tall * 0.5)
	bow.Position, bow.ZIndex = UDim2.new(0.5, 0, 0, -tall * 0.12), 3
	return whole, lid
end

local function makeBoxes()
	boxes = Theme.window("Boxes", "Loot boxes", Theme.Pair.Gold, 680, 460, "OpenBox")
	stage = new(
		"Frame",
		boxes.body,
		{ Name = "Stage", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }
	)
	local glow = Theme.shape(stage, "glow", 10, Color3.fromRGB(255, 236, 150))
	glow.ZIndex = 0
	local compactNow = workspace.CurrentCamera.ViewportSize.Y < 500
	local tall = if compactNow then 100 else 178
	local wide = if compactNow then 184 else 330
	local whole = gift(stage, wide, tall)
	whole.Position = UDim2.new(0.5, 0, 1, if compactNow then -30 else -40)
	glow.Position = UDim2.new(0.5, 0, 1, -tall)
	glow.Size = UDim2.fromOffset(wide * 2.2, wide * 1.7)
	-- the price is the label on the gift
	local _, made = Theme.candy(whole, Theme.Pair.Gold, 999, {
		Name = "OpenBox",
		AnchorPoint = MID,
		Position = UDim2.fromScale(0.5, 0.66),
		Size = UDim2.fromOffset(if compactNow then 150 else 190, if compactNow then 46 else 58),
		ZIndex = 5,
	}, function()
		if not busy then
			act:FireServer("Box")
		end
	end)
	openPlate = made
	Theme.label(openPlate.face, "Open", if compactNow then 19 else 23, {
		AnchorPoint = MID,
		Position = UDim2.new(0.5, if compactNow then -38 else -46, 0.5, 0),
	})
	Theme.shape(openPlate.face, "coin", if compactNow then 26 else 32).Position =
		UDim2.new(0.5, 10, 0.5, 0)
	Theme.label(openPlate.face, tostring(Powers.Box.price), if compactNow then 19 else 23, {
		AnchorPoint = MID,
		Position = UDim2.new(0.5, if compactNow then 46 else 54, 0.5, 0),
	})

	local odds = Rules.boxOdds()
	for index, each in odds do
		local ult = Powers.Ults[each.name]
		local size = if compactNow then 66 else 112
		local side = (index - (#odds + 1) / 2) / ((#odds - 1) / 2) -- -1 at the left, 1 at the right
		-- they stand on an arc over the gift
		local x = 0.5 + side * 0.41
		local y = if compactNow then 36 + side * side * 88 else 50 + side * side * 130
		local holder = new("Frame", stage, {
			Name = each.name,
			AnchorPoint = MID,
			BackgroundTransparency = 1,
			Position = UDim2.new(x, 0, 0, y),
			Size = UDim2.fromOffset(size, size),
		})
		medal(holder, ult).show(true)
		local tag = Theme.plate(holder, { WHITE, Color3.fromRGB(226, 232, 246) }, 999, {
			AnchorPoint = MID,
			Position = UDim2.new(0.5, 0, 1, -2),
			Size = UDim2.fromOffset(if compactNow then 60 else 80, if compactNow then 25 else 32),
			ZIndex = 3,
		})
		Theme.text(
			tag.face,
			`{math.floor(each.chance * 10 + 0.5) / 10}%`,
			if compactNow then 13 else 16,
			{
				Size = UDim2.fromScale(1, 1),
				TextColor3 = Color.Outline,
				TextXAlignment = Enum.TextXAlignment.Center,
			}
		)
		local label = Theme.label(holder, ult.name, if compactNow then 13 else 17, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 1, if compactNow then 11 else 15),
			Size = UDim2.new(1, 60, 0, 18),
		})
		local star = Theme.shape(holder, "star", size * 0.42, Color.Accent) -- it is yours
		star.Position, star.ZIndex = UDim2.fromScale(0.88, 0.14), 3
		prizes[each.name] = { holder = holder, star = star, label = label, y = y, x = x }
	end
	local sure = Theme.plate(stage, Theme.Pair.Blue, 999, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromOffset(if compactNow then 400 else 460, if compactNow then 28 else 34),
	})
	sureLine = Theme.label(sure.face, "", if compactNow then 12 else 14)
	RunService.PreRender:Connect(function()
		if not boxes.shown() or GuiService.ReducedMotionEnabled then
			return
		end
		local now = os.clock()
		whole.Rotation = math.sin(now * 9) * 2.4 * math.max(0, math.sin(now * 1.6)) ^ 2
		glow.ImageTransparency = 0.45 + math.sin(now * 2) * 0.12
		for _, prize in prizes do
			prize.holder.Position =
				UDim2.new(prize.x, 0, 0, prize.y + math.sin(now * 2 + prize.x * 9) * 4)
		end
	end)

	-- the opening takes the place of the shelf
	reveal = new("Frame", boxes.panel, {
		Name = "Reveal",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		ZIndex = 6,
	})
end

local function drawBoxes()
	openPlate.tint(if state.coins >= Powers.Box.price then Theme.Pair.Gold else Theme.Pair.Slate)
	local left = 0
	for name, prize in prizes do
		local have = state.ults[name] == true
		left += if have then 0 else 1
		prize.star.Visible = have
		prize.label.TextColor3 = if have then Color.Accent else WHITE
	end
	sureLine.Text = if left == 0
		then `You have them all! Each box gives {Powers.Box.back} coins back`
		elseif state.sure <= 1 then "The next box holds a new one for sure!"
		else `A new one for sure within {state.sure} boxes`
end

local function bounce(on: any, from: number, seconds: number)
	local scale = on:FindFirstChildOfClass("UIScale") or new("UIScale", on, {})
	scale.Scale = from
	TweenService:Create(scale, TweenInfo.new(seconds, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

local function confetti(colors: { Color3 }, middle: UDim2)
	for index = 1, 26 do
		local angle, far = math.random() * 6.3, 120 + math.random() * 200
		local bit = new("Frame", reveal, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = if index % 3 == 0 then WHITE else colors[index % 2 + 1],
			Position = middle,
			Rotation = math.random(0, 180),
			Size = UDim2.fromOffset(12, 7),
			ZIndex = 1,
		})
		TweenService:Create(bit, TweenInfo.new(0.9, Enum.EasingStyle.Quart), {
			Position = middle
				+ UDim2.fromOffset(math.cos(angle) * far, math.sin(angle) * far * 0.8),
			Rotation = math.random(200, 600),
			BackgroundTransparency = 1,
		}):Play()
	end
end

local function playNext()
	local found = table.remove(queue, 1)
	reveal:ClearAllChildren()
	busy = found ~= nil
	reveal.Visible, stage.Visible = busy, not busy
	if not found then
		return
	end
	local ult = Powers.Ults[found.ult]
	local rarity = Powers.Rarity[ult.rarity]
	local phone = workspace.CurrentCamera.ViewportSize.Y < 500
	local middle = UDim2.fromScale(if phone then 0.27 else 0.5, if phone then 0.56 else 0.42)
	-- the gift shakes harder and harder, then its lid flies off
	local whole, lid = gift(reveal, 230, 170)
	whole.AnchorPoint, whole.Position = MID, UDim2.fromScale(0.5, 0.55)
	bounce(whole, 0.3, 0.25)
	for beat = 1, 9 do
		task.wait(0.11)
		whole.Rotation = (if beat % 2 == 0 then 1 else -1) * beat * 1.6
		if beat % 3 == 1 then
			Sounds.play("BoxShake")
		end
	end
	Sounds.play(if rarity.order > 2 then "BoxRare" else "BoxOpen")
	TweenService
		:Create(lid, TweenInfo.new(0.25), { Position = UDim2.fromOffset(60, -260), Rotation = 70 })
		:Play()
	task.wait(0.16)
	whole:Destroy()

	-- rays in the colour of the rarity turn behind the medal
	local rays = Theme.pattern(reveal, "burst", 0.35)
	rays.SizeConstraint = Enum.SizeConstraint.RelativeXY
	rays.Size, rays.Position, rays.ImageColor3 =
		UDim2.fromOffset(430, 430), middle, rarity.colors[1]
	new("UICorner", rays, { CornerRadius = UDim.new(0.5, 0) })
	table.insert(spinning, { image = rays, kind = "burst" })
	local glow = Theme.shape(reveal, "glow", 380, rarity.colors[1]:Lerp(WHITE, 0.5))
	glow.Position = middle
	confetti(rarity.colors, middle)
	local size = if phone then 150 else 176
	local holder = new("Frame", reveal, {
		AnchorPoint = MID,
		BackgroundTransparency = 1,
		Position = middle,
		Size = UDim2.fromOffset(size, size),
		ZIndex = 2,
	})
	medal(holder, ult).show(true)
	bounce(holder, 0.1, 0.4)

	-- on a phone the words and buttons stand beside the medal, not under it
	local x = if phone then 0.74 else 0.5
	local function at(tall: number): UDim2
		return if phone then UDim2.new(x, 0, 0.56, tall - 72) else UDim2.new(x, 0, 0.42, 122 + tall)
	end
	local ribbon = Theme.ribbon(reveal, ult.name, rarity.colors, if phone then 44 else 52)
	ribbon.AnchorPoint, ribbon.Position, ribbon.ZIndex = MID, at(0), 3
	bounce(ribbon, 0.4, 0.4)
	local words = if found.new then `NEW!  {ult.rarity}` else `You had it: +{found.back} coins`
	for line, each in { words, ult.line } do
		Theme.label(reveal, each, if line == 1 then 20 else 15, {
			AnchorPoint = MID,
			Position = at(if line == 1 then 44 else 67),
			Size = UDim2.new(0.5, 0, 0, 22),
			TextColor3 = if line == 2 then WHITE elseif found.new then Color.Good else Color.Coin,
			ZIndex = 3,
		})
	end
	local function choice(word: string, pair: Theme.Pair, side: number, run: () -> ())
		local _, plate = Theme.candy(reveal, pair, 999, {
			Name = word,
			AnchorPoint = MID,
			Position = at(112) + UDim2.fromOffset(side * 76, 0),
			Size = UDim2.fromOffset(142, 52),
			ZIndex = 3,
		}, run)
		Theme.label(plate.face, word, 20)
	end
	choice("Use it", Theme.Pair.Green, -1, function()
		act:FireServer("PickUlt", found.ult)
		playNext()
	end)
	choice(if #queue > 0 then `Next ({#queue})` else "OK", Theme.Pair.Blue, 1, playNext)
end

-- A box was opened: `found` as Rules.openBox gives it.
function PowerWindows.opened(found: any)
	table.insert(queue, found)
	if not busy then
		boxes.toggle(true)
		busy = true
		task.spawn(playNext)
	end
end

function PowerWindows.toggleMoves()
	moves.toggle()
	PowerWindows.update(state)
end

function PowerWindows.toggleBoxes()
	boxes.toggle()
	PowerWindows.update(state)
end

function PowerWindows.update(now: any)
	state = now
	if state and moves.shown() then
		drawMoves()
	end
	if state and boxes.shown() then
		drawBoxes()
	end
end

function PowerWindows.start()
	makeMoves()
	makeBoxes()
	RunService.PreRender:Connect(function()
		if not moves.shown() and not boxes.shown() then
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
