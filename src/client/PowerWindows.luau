--!strict
-- Two windows: "Moves", where a player picks a fighting style and a finishing move, and "Loot
-- boxes", where finishing moves come from. Boxes cost coins only and show their odds.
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
local moves: Theme.Window
local boxes: Theme.Window
local state: any = nil
local spinning: { { image: any, kind: string } } = {} -- patterns that move while a window is open

local function middle(parent: Instance, value: string, size: number, props: any): any
	local made = Theme.text(parent, value, size, { TextXAlignment = Enum.TextXAlignment.Center })
	for key, prop in props do
		made[key] = prop
	end
	return made
end

-- A tile in the colours and pattern of its rarity.
local function rarityTile(parent: Instance, props: any): (any, any, any)
	local face = new("CanvasGroup", parent, { BackgroundColor3 = WHITE })
	for key, value in props do
		face[key] = value
	end
	Theme.round(face, 12)
	local colors = Theme.backdrop(face, Theme.Pair.Grey, 90)
	local pattern = Theme.pattern(face, "dots", 0.75)
	local entry = { image = pattern, kind = "dots" }
	table.insert(spinning, entry)
	return face,
		function(rarity: string, grey: boolean?)
			local info = Powers.Rarity[rarity]
			colors.Color = ColorSequence.new(info.colors[1], info.colors[2])
			face.GroupColor3 = if grey then Color3.fromRGB(112, 114, 128) else WHITE
			entry.kind = info.pattern
			pattern.Position, pattern.Rotation = UDim2.fromScale(0.5, 0.5), 0
			Theme.setPattern(pattern, info.pattern)
		end,
		entry
end

-- Moves ---------------------------------------------------------------------------------------

local styleCards: { [string]: any } = {}
local ultCards: { [string]: any } = {}

local function chosenEdge(on: any): any
	return new("UIStroke", on, {
		Color = Color.Accent,
		Thickness = 4,
		Enabled = false,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		BorderStrokePosition = Enum.BorderStrokePosition.Inner,
	})
end

local function makeMoves()
	moves = Theme.window("Moves", "slashes", "Moves", Theme.Pair.Red, 660, 452, "StyleSword")
	local body = moves.body
	Theme.text(body, "Fighting style", 16, {})
	for name, style in Powers.Styles do
		local card = Theme.button(body, Color.Row, {
			Name = "Style" .. name,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new((style.order - 0.5) / 3, 0, 0, 24),
			Size = UDim2.new(1 / 3, -8, 0.29, 0),
		}, function()
			act:FireServer("Style", name)
		end)
		local tile, image, tint = Theme.tile(card, style.icon, 48)
		tile.Position = UDim2.new(0, 10, 0.5, 0)
		tint({ style.glow, style.glow:Lerp(Color3.new(), 0.35) })
		styleCards[name] = {
			card = card,
			edge = chosenEdge(card),
			tile = tile,
			image = image,
			name = Theme.text(card, style.name, 17, {
				Position = UDim2.new(0, 68, 0.5, -28),
				Size = UDim2.new(1, -72, 0, 20),
			}),
			line = Theme.text(card, style.line, 13, {
				Font = Theme.Body,
				TextColor3 = Color.Muted,
				TextWrapped = true,
				TextYAlignment = Enum.TextYAlignment.Top,
				Position = UDim2.new(0, 68, 0.5, -6),
				Size = UDim2.new(1, -74, 0, 32),
			}),
		}
	end
	Theme.text(body, "Finishing move", 16, { Position = UDim2.new(0, 0, 0.29, 36) })
	local grid = new("Frame", body, {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 0, 0.29, 60),
		Size = UDim2.new(1, 0, 0.71, -60),
	})
	for name, ult in Powers.Ults do
		local column, row = (ult.order - 1) % 4, (ult.order - 1) // 4
		local card = Theme.button(grid, Color.Row, {
			Name = "Ult" .. name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale((column + 0.5) / 4, (row + 0.5) / 2),
			Size = UDim2.new(1 / 4, -8, 1 / 2, -6),
		}, function()
			act:FireServer("PickUlt", name)
		end)
		local _, tint = rarityTile(card, { Size = UDim2.fromScale(1, 1) })
		local icon = Theme.icon(card, ult.icon, 46)
		icon.Position = UDim2.fromScale(0.5, 0.38)
		local label = middle(
			card,
			ult.name,
			15,
			{ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -20) }
		)
		Theme.outline(label, 1.5)
		local note = middle(
			card,
			"",
			12,
			{ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -5) }
		)
		Theme.outline(note, 1.2)
		Theme.onScreen(function(_, compact) -- on a phone the picture stands beside the words
			icon.Position = if compact then UDim2.new(0, 22, 0.5, 0) else UDim2.fromScale(0.5, 0.38)
			icon.Size = UDim2.fromOffset(if compact then 30 else 46, if compact then 30 else 46)
			for line, each in { label, note } do
				each.AnchorPoint = Vector2.new(0, if compact then 0 else 1)
				each.Position = if compact
					then UDim2.new(0, 42, 0.5, if line == 1 then -16 else 1)
					else UDim2.new(0, 0, 1, if line == 1 then -20 else -5)
				each.Size =
					UDim2.new(1, if compact then -42 else 0, 0, if line == 1 then 17 else 13)
				each.TextXAlignment = if compact
					then Enum.TextXAlignment.Left
					else Enum.TextXAlignment.Center
			end
			label.TextSize = if compact then 13 else 15
			note.TextSize = if compact then 11 else 12
		end)
		ultCards[name] =
			{ edge = chosenEdge(card), icon = icon, note = note, tint = tint, was = "" }
	end
end

local function drawMoves()
	for name, card in styleCards do
		local style = Powers.Styles[name]
		local open = Rules.hasStyle(state, name)
		card.edge.Enabled = state.style == name
		card.name.TextColor3 = if open then Color.Text else Color.Muted
		card.line.Text = if open then style.line else `Beat a level {style.unlock} camp`
		Theme.setIcon(card.image, if open then style.icon else "locked")
		card.tile.BackgroundTransparency = if open then 0 else 0.7
	end
	for name, card in ultCards do
		local ult = Powers.Ults[name]
		local open, on = Rules.hasUlt(state, name), state.ult == name
		card.edge.Enabled = on
		local now = `{open}`
		if card.was ~= now then
			card.was = now
			card.tint(ult.rarity, not open)
			Theme.setIcon(card.icon, if open then ult.icon else "locked")
		end
		card.note.Text = if on
			then "In use"
			elseif open then ult.rarity
			elseif ult.style then `{Powers.Styles[ult.style].name} style`
			else "In loot boxes"
	end
end

-- Loot boxes ------------------------------------------------------------------------------------

local openButton: any
local sureLine: any
local ticks: { [string]: any } = {}
local reveal: any
local queue: { any } = {}
local busy = false

local function makeBoxes()
	boxes = Theme.window("Boxes", "box", "Loot boxes", Theme.Pair.Gold, 640, 400, "OpenBox")
	local body = boxes.body
	local left =
		new("CanvasGroup", body, { BackgroundColor3 = WHITE, Size = UDim2.new(0.42, -8, 1, -64) })
	Theme.round(left, 14)
	Theme.backdrop(left, { Color3.fromRGB(255, 120, 190), Color3.fromRGB(122, 60, 235) }, 70)
	table.insert(spinning, { image = Theme.pattern(left, "burst", 0.8), kind = "burst" })
	local gift = Theme.icon(left, "box", 130)
	gift.Position = UDim2.fromScale(0.5, 0.45)
	RunService.PreRender:Connect(function()
		if boxes.shown() then
			gift.Rotation = math.sin(os.clock() * 5) * 6 * math.max(0, math.sin(os.clock() * 1.3))
		end
	end)
	local line = middle(
		left,
		"A new finishing move!",
		16,
		{ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -12) }
	)
	Theme.outline(line, 1.5)
	openButton = Theme.button(body, Color.Accent, {
		Name = "OpenBox",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.21, -4, 1, -28),
		Size = UDim2.new(0.42, -8, 0, 54),
	}, function()
		if not busy then
			act:FireServer("Box")
		end
	end)
	middle(
		openButton,
		"Open",
		21,
		{ Name = "Word", Position = UDim2.new(0, -40, 0.5, -11), TextColor3 = Color.Ink }
	)
	Theme.icon(openButton, "coins", 24, Color.Ink).Position = UDim2.new(0.5, 24, 0.5, 0)
	Theme.text(openButton, tostring(Powers.Box.price), 21, {
		Name = "Price",
		Position = UDim2.new(0.5, 42, 0.5, -11),
		Size = UDim2.fromOffset(70, 22),
		TextColor3 = Color.Ink,
	})
	local right = new("Frame", body, {
		BackgroundTransparency = 1,
		Position = UDim2.new(0.42, 8, 0, 0),
		Size = UDim2.new(0.58, -8, 1, 0),
	})
	local odds = Rules.boxOdds()
	for index, each in odds do
		local ult = Powers.Ults[each.name]
		local row = new("Frame", right, {
			BackgroundColor3 = Color.Row,
			Position = UDim2.new(0, 0, (index - 1) / #odds, -46 * (index - 1) / #odds),
			Size = UDim2.new(1, 0, 1 / #odds, -46 / #odds - 6),
		})
		Theme.round(row, 10)
		local tile, tint = rarityTile(row, { Size = UDim2.new(0, 62, 1, 0) })
		tint(ult.rarity)
		Theme.icon(tile, ult.icon, 32)
		local name = Theme.text(
			row,
			ult.name,
			17,
			{ Position = UDim2.new(0, 74, 0.5, -19), Size = UDim2.new(1, -150, 0, 19) }
		)
		local note = Theme.text(row, ult.rarity, 13, {
			Font = Theme.Body,
			TextColor3 = Color.Muted,
			Position = UDim2.new(0, 74, 0.5, 2),
			Size = UDim2.new(1, -150, 0, 15),
		})
		ticks[each.name] = note
		Theme.onScreen(function(_, compact) -- a phone has room for one line a row
			row.Size = UDim2.new(1, 0, 1 / #odds, -46 / #odds - (if compact then 3 else 6))
			name.Position = UDim2.new(0, 74, 0.5, if compact then -9 else -19)
			name.TextSize = if compact then 14 else 17
			name.Size = UDim2.new(1, -150, 0, if compact then 18 else 19)
			note.Position = if compact
				then UDim2.new(1, -140, 0.5, -7)
				else UDim2.new(0, 74, 0.5, 2)
			note.Size = if compact then UDim2.fromOffset(80, 15) else UDim2.new(1, -150, 0, 15)
			note.TextSize = if compact then 12 else 13
		end)
		Theme.text(row, `{math.floor(each.chance * 10 + 0.5) / 10}%`, 19, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, 0),
			Size = UDim2.fromOffset(80, 20),
			TextXAlignment = Enum.TextXAlignment.Right,
		})
	end
	sureLine = Theme.text(right, "", 13, {
		Font = Theme.Body,
		TextColor3 = Color.Muted,
		TextWrapped = true,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 2, 1, 0),
		Size = UDim2.new(1, -4, 0, 34),
	})

	-- the opening plays over the whole window
	reveal = new("TextButton", boxes.panel, {
		Name = "Reveal",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color.Panel,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		ZIndex = 6,
	})
	Theme.round(reveal, 12)
end

local function drawBoxes()
	local price = Powers.Box.price
	local can = state.coins >= price
	openButton.BackgroundColor3 = if can then Color.Accent else Color.Raised
	for _, each in { openButton.Word, openButton.Price } do
		each.TextColor3 = if can then Color.Ink else Color.Muted
	end
	openButton.Icon.ImageColor3 = openButton.Word.TextColor3
	local left = 0
	for name, note in ticks do
		local have = state.ults[name]
		left += if have then 0 else 1
		note.Text = if have then "You have it" else Powers.Ults[name].rarity
		note.TextColor3 = if have then Color.Good else Color.Muted
	end
	sureLine.Text = if left == 0
		then `You have them all! Each box gives {Powers.Box.back} coins back.`
		elseif state.sure <= 1 then "The next box holds a new one for sure!"
		else `A new one for sure within {state.sure} boxes. One you have gives {Powers.Box.back} coins back.`
end

local function bounce(on: any, from: number, seconds: number)
	local scale = on:FindFirstChildOfClass("UIScale") or new("UIScale", on, {})
	scale.Scale = from
	TweenService:Create(scale, TweenInfo.new(seconds, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

local function confetti(colors: { Color3 })
	for index = 1, 26 do
		local angle, far = math.random() * 6.3, 120 + math.random() * 200
		local bit = new("Frame", reveal, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = if index % 3 == 0 then WHITE else colors[index % 2 + 1],
			Position = UDim2.fromScale(0.5, 0.42),
			Rotation = math.random(0, 180),
			Size = UDim2.fromOffset(12, 7),
			ZIndex = 1,
		})
		TweenService:Create(bit, TweenInfo.new(0.9, Enum.EasingStyle.Quart), {
			Position = UDim2.new(0.5, math.cos(angle) * far, 0.42, math.sin(angle) * far * 0.8),
			Rotation = math.random(200, 600),
			BackgroundTransparency = 1,
		}):Play()
	end
end

local function playNext()
	local found = table.remove(queue, 1)
	if not found then
		busy = false
		reveal.Visible = false
		return
	end
	busy = true
	reveal:ClearAllChildren()
	Theme.round(reveal, 12)
	reveal.Visible = true
	local ult = Powers.Ults[found.ult]
	local rarity = Powers.Rarity[ult.rarity]
	-- the box shakes harder and harder
	local gift = Theme.icon(reveal, "box", 150, Color3.fromRGB(255, 210, 62))
	gift.Position = UDim2.fromScale(0.5, 0.45)
	bounce(gift, 0.3, 0.25)
	for beat = 1, 9 do
		task.wait(0.11)
		gift.Rotation = (if beat % 2 == 0 then 1 else -1) * beat * 2.4
		gift.ImageColor3 = Color3.fromRGB(255, 210, 62):Lerp(rarity.colors[1], beat / 9)
		if beat % 3 == 1 then
			Sounds.play("Click")
		end
	end
	gift:Destroy()
	Sounds.play("Opened")
	confetti(rarity.colors)
	-- on a phone the words and buttons stand beside the card, not under it
	local phone = workspace.CurrentCamera.ViewportSize.Y < 500
	local function line(y: number): UDim2
		return if phone then UDim2.new(0.44, 0, 0.5, y - 172) else UDim2.new(0, 0, 0.36, y)
	end
	local card, tint = rarityTile(reveal, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = if phone then UDim2.fromScale(0.24, 0.5) else UDim2.fromScale(0.5, 0.36),
		Size = UDim2.fromOffset(190, 150),
		ZIndex = 2,
	})
	tint(ult.rarity)
	Theme.icon(card, ult.icon, 96)
	bounce(card, 0.1, 0.4)
	local name = middle(
		reveal,
		ult.name,
		30,
		{ AnchorPoint = Vector2.new(0, 0.5), Position = line(100), ZIndex = 2 }
	)
	bounce(name, 0.4, 0.4)
	local got = middle(
		reveal,
		if found.new then `NEW!  {ult.rarity}` else `You had it: +{found.back} coins`,
		18,
		{
			Position = line(120),
			TextColor3 = if found.new then rarity.colors[1] else Color.Coin,
			ZIndex = 2,
		}
	)
	local about = middle(reveal, ult.line, 14, {
		Font = Theme.Body,
		TextColor3 = Color.Muted,
		Position = line(144),
		ZIndex = 2,
	})
	if phone then
		for _, each in { name, got, about } do
			each.Size = UDim2.new(0.56, 0, 0, each.Size.Y.Offset)
		end
	end
	local function choice(word: string, color: Color3, ink: Color3, x: number, run: () -> ())
		local button = Theme.button(reveal, color, {
			Name = word,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = if phone then UDim2.new(0.72, x, 0.5, 66) else UDim2.new(0.5, x, 1, -18),
			Size = UDim2.fromOffset(150, 48),
			ZIndex = 3,
		}, run)
		middle(button, word, 19, { Size = UDim2.fromScale(1, 1), TextColor3 = ink })
	end
	choice("Use it", Color.Accent, Color.Ink, -82, function()
		act:FireServer("PickUlt", found.ult)
		playNext()
	end)
	choice(if #queue > 0 then `Next ({#queue})` else "OK", Color.Raised, Color.Text, 82, playNext)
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
