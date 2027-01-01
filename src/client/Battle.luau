--!strict
-- The battle screen, the owner's pick of 2026-12-31: level, health and energy as leaning bars in the
-- lower left, a task bar in the middle for what is at hand (shield, dash) and a list at the right with
-- the weapon and its moves. Dark red and gold, white icons. A move that is not ready goes dark and
-- counts down; the finishing move fills up in purple as the player fights.
-- Energy is counted here as the server counts it (Rules.energy), so a press never waits for an answer.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Powers = require(ReplicatedStorage.Shared.Powers)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Theme = require(script.Parent.Theme)

type Tile = {
	place: any, -- keeps the size and place
	button: any,
	scale: UIScale,
	icon: any,
	home: UDim2, -- where the icon rests
	cover: any, -- a slot: dark from the top down. A row: a UIGradient over the whole row
	words: any,
	name: string,
	noAt: number, -- when it last said no
	readyAt: number,
	wait: number,
	popAt: number,
	cost: number,
	row: boolean,
}

local Battle = {}
Battle.onPress = function(_slot: string) end
Battle.hand = function(): Powers.Hand -- Fighter says so
	return "fists"
end
Battle.onLift = function(_slot: string) end -- the finger leaves a button

local new = Theme.new
local WHITE = Color3.new(1, 1, 1)
local RED, GREEN = Color3.fromRGB(226, 62, 52), Color3.fromRGB(150, 255, 140)
local BLUE, PURPLE = Color3.fromRGB(70, 152, 255), Color3.fromRGB(176, 88, 245)
local STEEL, VIOLET = Color3.fromRGB(150, 190, 255), Color3.fromRGB(126, 52, 206)
local tiles: { [string]: Tile } = {}
local middle: any -- the task bar
local hands: any -- fists and weapon: in the task bar, or by themselves on a phone
local plates: { [string]: Theme.Plate } = {}
local list: any -- the moves
local weapon: any -- its name over them, how well it is handled, and the bar to the next level of that
local mastery: any
local learned: any
local masteryLevel, masteryPart = 1, 0
local bars: any
local health: any
local charge: any -- the energy bar
local level: any
local small = false -- a phone: no names in the list
local shownHealth, trail = 1, 1
local power, shownPower = 0, 0
local energy, energyAt, shownEnergy, lackAt = Powers.Energy.most, 0, 1, -9
local levelPart = 0

-- Shows only the first part of a bar.
local function cut(gradient: UIGradient, part: number)
	local at = math.clamp(part, 0.002, 0.997)
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, if part <= 0 then 1 else 0),
		NumberSequenceKeypoint.new(at, if part <= 0 then 1 else 0),
		NumberSequenceKeypoint.new(at + 0.001, if part >= 1 then 0 else 1),
		NumberSequenceKeypoint.new(1, if part >= 1 then 0 else 1),
	})
end

-- A press counts when it begins: a fight cannot wait for the thumb to lift.
local function pressable(slot: string, button: any)
	local function touches(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
	end
	button.InputBegan:Connect(function(input)
		if touches(input) then
			Battle.onPress(slot)
		end
	end)
	button.InputEnded:Connect(function(input)
		if touches(input) then
			Battle.onLift(slot)
		end
	end)
end

local function makeTile(slot: string, parent: any, order: number, row: boolean): Tile
	local place = new("Frame", parent, {
		Name = slot,
		BackgroundTransparency = 1,
		LayoutOrder = order,
	})
	local button = new("TextButton", place, {
		Name = "Press",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
	})
	pressable(slot, button)
	return {
		place = place,
		button = button,
		scale = new("UIScale", button, {}),
		icon = nil :: any,
		home = UDim2.fromScale(0.5, 0.5),
		cover = nil :: any,
		words = nil :: any,
		name = "",
		noAt = 0,
		readyAt = 0,
		wait = 1,
		popAt = 0,
		cost = 0,
		row = row,
	}
end

-- A square of the task bar.
local function makeSlot(parent: any, slot: string, icon: string, key: string?, order: number)
	local tile = makeTile(slot, parent, order, false)
	plates[slot] = Theme.plate(tile.button, Theme.Pair.Ink, 4, { Size = UDim2.fromScale(1, 1) })
	local face = plates[slot].face
	tile.cover = new("Frame", face, {
		BackgroundColor3 = Theme.Night,
		BackgroundTransparency = 0.3,
		Size = UDim2.fromScale(1, 0),
	})
	tile.icon = Theme.icon(tile.button, icon, 10)
	tile.icon.Size = UDim2.fromScale(0.66, 0.66)
	tile.words = Theme.label(tile.button, "", 24)
	if key then
		Theme.key(tile.button, key, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 1),
		})
	end
	tiles[slot] = tile
end

-- A line of the list; `tall` is its height.
local function makeRow(slot: string, key: string?, order: number, tall: number)
	local tile = makeTile(slot, list, order, true)
	tile.place.Size = UDim2.new(1, 0, 0, tall)
	Theme.leaning(tile.button, tall)
	local cover = Theme.slant(tile.button, if slot == "ult" then PURPLE else Theme.Night, tall, 4)
	cover.ImageTransparency = if slot == "ult" then 0 else 0.3
	tile.cover = new("UIGradient", cover, {})
	-- every finishing move has the crown: some of their own pictures are those of plain moves as well
	tile.icon = Theme.icon(tile.button, if slot == "ult" then "crown" else "slash", tall * 0.72)
	tile.home = UDim2.new(0, tall * 0.5 + 15, 0.5, 0)
	tile.icon.Position = tile.home
	tile.words = Theme.label(tile.button, "", if small then 15 else 17, {
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(tall + 20, 0),
		Size = UDim2.new(1, -tall - 30, 1, 0),
	})
	if key then
		Theme.key(tile.button, key, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -22, 0.5, 0),
		})
	end
	tiles[slot] = tile
end

local styleOn, armed = "", false
-- `has`: whether the player has a weapon. Without one there is no weapon to draw, no move and no finishing move.
function Battle.set(style: string, ult: string, has: boolean)
	styleOn = style
	if has and not armed then -- the first one: all of it pops up
		for _, slot in { "weapon", "one", "two", "ult" } do
			tiles[slot].popAt = os.clock()
		end
	end
	armed = has
	weapon.Visible = has and not small
	for _, slot in { "one", "two", "ult" } do
		tiles[slot].place.Visible = has
	end
	local info = Powers.Styles[style]
	weapon.Text = info.weapon
	for index, slot in { "one", "two" } do
		local move = Powers.Moves[info.moves[index]]
		tiles[slot].name = move.name
		Theme.setIcon(tiles[slot].icon, move.icon)
	end
	tiles.dash.cost = Powers.Dash.energy
	tiles.ult.name = Powers.Ults[ult].name
end

-- Lights what is in the hands; nothing is lit when they are empty.
local held: string? = nil
function Battle.hold(hand: Powers.Hand)
	local only = styleOn == "Giant" and armed -- its fists are its weapon
	tiles.weapon.place.Visible = armed and not only
	local lit = if only and hand == "weapon" then "fists" else hand
	if lit ~= held then
		held = lit
		for _, slot in { "fists", "weapon" } do
			plates[slot].tint(if slot == lit then Theme.Pair.Lit else Theme.Pair.Ink)
			if slot == lit then
				tiles[slot].popAt = os.clock()
			end
		end
	end
end

function Battle.setPower(value: number)
	if value >= 100 and power < 100 or value > power + 5 then -- full, or a big piece: it jumps
		tiles.ult.popAt = os.clock()
	end
	power = value
end

-- How far the player is on the way to the next level, 0 to 1.
function Battle.setLevel(part: number)
	levelPart = part
end

-- How well the weapon is handled, and how far to the next level of that, 0 to 1.
function Battle.setMastery(now: number, part: number)
	masteryLevel, masteryPart = now, part
	mastery.Text = `Mastery {now}`
	for index, slot in { "one", "two" } do
		tiles[slot].cost = Battle.cost(slot)
		if slot == "two" then
			local move = Powers.Moves[Powers.Styles[styleOn].moves[index]]
			Theme.setIcon(tiles[slot].icon, if Battle.locked(slot) then "locked" else move.icon)
		end
	end
end

-- Whether the move still has to be learned.
function Battle.locked(slot: string): boolean
	return slot == "two" and masteryLevel < Powers.Mastery.second
end

function Battle.cost(slot: string): number
	local share = if masteryLevel >= Powers.Mastery.cheap then Powers.Mastery.share else 1
	return math.floor(Powers.Energy.moves[if slot == "one" then 1 else 2] * share + 0.5)
end

function Battle.full(): boolean
	return power >= 100
end

function Battle.waiting(slot: string): boolean
	return os.clock() < tiles[slot].readyAt
end

local function energyNow(): number
	return Rules.energy(energy, os.clock() - energyAt)
end

function Battle.has(cost: number): boolean
	return energyNow() >= cost
end

function Battle.spend(cost: number)
	energy, energyAt = math.max(0, energyNow() - cost), os.clock()
end

-- Not ready yet: it shakes its head.
function Battle.refuse(slot: string)
	tiles[slot].noAt = os.clock()
end

-- Too little energy: the energy bar shakes and flashes as well.
function Battle.lacks(slot: string)
	Battle.refuse(slot)
	lackAt = os.clock()
end

-- Gold stars fly out of a pressed button.
local function stars(tile: Tile)
	for index = 1, 6 do
		local angle = index * math.pi / 3
		local bit = Theme.icon(tile.place, "star", 16, if index % 2 == 0 then WHITE else Theme.Gold)
		bit.ZIndex = 5
		bit.Position = tile.home
		TweenService:Create(bit, TweenInfo.new(0.45, Enum.EasingStyle.Quad), {
			Position = tile.home + UDim2.fromOffset(math.cos(angle) * 58, math.sin(angle) * 58),
			Rotation = 200,
			Size = UDim2.fromOffset(4, 4),
			ImageTransparency = 0.6,
		}):Play()
		task.delay(0.45, bit.Destroy, bit)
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

-- The bars --------------------------------------------------------------------------------

-- Returns its frame, and the gradients that cut off the filling and the white that trails behind it.
local function makeBar(name: string, color: Color3, tall: number): any
	local frame = new("Frame", bars, { Name = name, BackgroundTransparency = 1 })
	Theme.leaning(frame, tall)
	local white = Theme.slant(frame, Color3.fromRGB(255, 244, 214), tall, 4)
	local fill = Theme.slant(frame, color, tall, 4)
	local words = Theme.label(frame, "", if small then 12 else 15, { ZIndex = 4 })
	return {
		frame = frame,
		image = fill,
		white = new("UIGradient", white, {}),
		fill = new("UIGradient", fill, {}),
		words = words,
	}
end

local makeAlarm: (Instance) -> ()
local function makeBars(gui: Instance)
	local tall = if small then 20 else 27
	level = makeBar("Level", PURPLE, if small then 13 else 14)
	level.words.Visible = false
	cut(level.white, 0)
	health = makeBar("Health", RED, tall)
	charge = makeBar("Energy", BLUE, tall)
	cut(charge.white, 0)
	local y = 0
	for index, bar in { level, health, charge } do
		local high = if index == 1 then (if small then 13 else 14) else tall
		bar.frame.Position = UDim2.fromOffset(0, y)
		bar.frame.Size = UDim2.fromOffset(if small then 190 else 306, high)
		y += high + (if small then 5 else 8)
	end
	bars.Size = UDim2.fromOffset(if small then 190 else 306, y)
	-- what is left of the guard: only there while it matters
	health.guard = new("Frame", health.frame, {
		BackgroundColor3 = Theme.Night,
		Position = UDim2.new(0, 12, 1, -5),
		Size = UDim2.new(1, -24, 0, 7),
		Visible = false,
		ZIndex = 5,
	})
	health.guardFill = new("Frame", health.guard, {
		BackgroundColor3 = STEEL,
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
	})
	health.jolt, health.flash, health.heal, health.last = 0, 0, 0, 1
	makeAlarm(gui)
end

-- The edges of the screen glow red when little health is left, and flash on the side a blow came from.
local alarm: { [string]: any } = {}
local alarmLevel: { [string]: number } = { Left = 0, Right = 0, Top = 0, Bottom = 0 }
makeAlarm = function(gui: Instance)
	local screen = new("ScreenGui", gui.Parent, {
		Name = "Alarm",
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		DisplayOrder = -4,
	})
	for side, place in
		{
			Left = { UDim2.fromScale(0, 0), UDim2.fromScale(0.16, 1), 0 },
			Right = { UDim2.fromScale(0.84, 0), UDim2.fromScale(0.16, 1), 180 },
			Top = { UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.2), 90 },
			Bottom = { UDim2.fromScale(0, 0.8), UDim2.fromScale(1, 0.2), 270 },
		}
	do
		local edge = new("Frame", screen, {
			BackgroundColor3 = Color3.fromRGB(230, 24, 40),
			BackgroundTransparency = 1,
			Position = place[1],
			Size = place[2],
		})
		new("UIGradient", edge, {
			Rotation = place[3],
			Transparency = NumberSequence.new(0, 1),
		})
		alarm[side] = edge
	end
end

-- left: of the guard, 0 to 1, after a blow against it. It fills up again as on the server.
local guardLeft, guardAt, guardUp = 1, 0, false
function Battle.guard(left: number)
	guardLeft, guardAt = left, os.clock()
end

function Battle.blocking(on: boolean)
	guardUp = on
end

local lastDraw = os.clock()
local function drawGuard(now: number, dt: number)
	if not guardUp then
		guardLeft = math.min(1, guardLeft + Powers.Guard.refill * dt)
	end
	health.guard.Visible = guardUp or guardLeft < 0.99
	health.guardFill.Size = UDim2.new(guardLeft, -4 * guardLeft, 1, -4)
	local hit = math.max(0, 1 - (now - guardAt) / 0.2)
	health.guardFill.BackgroundColor3 = (if guardLeft < 0.3 then RED else STEEL):Lerp(
		Color3.new(1, 1, 1),
		hit
	)
end

-- share: of the full health. way: the way the blow went, for the side it came from.
function Battle.hurt(share: number, way: Vector3?)
	health.jolt = math.max(health.jolt, math.clamp(share * 5, 0.35, 1.4))
	health.flash = 1
	if way then
		local own = workspace.CurrentCamera.CFrame:VectorToObjectSpace(-way)
		local side = if math.abs(own.X) > math.abs(own.Z)
			then (if own.X < 0 then "Left" else "Right")
			else (if own.Z < 0 then "Top" else "Bottom")
		alarmLevel[side] = math.clamp(0.35 + share * 2, 0, 0.8)
	end
	if GuiService.ReducedMotionEnabled then
		return
	end
	-- the lost piece breaks off the bar and falls
	local wide = health.frame.Size.X.Offset
	local part = math.clamp(health.last, 0, 1)
	local piece = new("Frame", health.frame, {
		BackgroundColor3 = Color3.fromRGB(255, 244, 214),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(math.max(part - share / 2, 0.03), 0.5),
		Size = UDim2.new(0, math.clamp(share * wide, 6, 90), 0.7, 0),
		ZIndex = 5,
	})
	Theme.round(piece, 2)
	TweenService
		:Create(piece, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = piece.Position + UDim2.fromOffset(math.random(-14, 14), 70),
			Rotation = math.random(-70, 70),
			BackgroundTransparency = 1,
		})
		:Play()
	task.delay(0.5, piece.Destroy, piece)
end

local function healed(amount: number)
	for index = 1, 3 do
		local plus =
			Theme.text(health.frame, if index == 2 then `+{math.ceil(amount)}` else "+", 18, {
				TextColor3 = Color3.fromRGB(150, 255, 140),
				Size = UDim2.fromOffset(50, 20),
				Position = UDim2.fromScale(0.15 + index * 0.2, -0.2),
				ZIndex = 5,
			})
		Theme.outline(plus, 2)
		TweenService:Create(plus, TweenInfo.new(0.7), {
			Position = plus.Position + UDim2.fromOffset(0, -34),
			TextTransparency = 1,
		}):Play()
		task.delay(0.7, plus.Destroy, plus)
	end
end

local function drawHealth(now: number, still: boolean)
	local character = Players.LocalPlayer.Character
	local human = character and character:FindFirstChildOfClass("Humanoid")
	local part = if human then math.clamp(human.Health / math.max(human.MaxHealth, 1), 0, 1) else 0
	if human and part > health.last + 0.02 and health.last > 0 then -- more than the slow healing
		healed((part - health.last) * human.MaxHealth)
		health.heal = 1
	end
	health.last = part
	health.words.Text = if human
		then `{math.ceil(human.Health)} / {math.floor(human.MaxHealth)}`
		else ""
	health.jolt *= 0.86
	health.flash *= 0.84
	health.heal *= 0.93
	health.frame.Rotation = if still then 0 else math.sin(now * 58) * health.jolt * 1.6
	shownHealth += (part - shownHealth) * 0.35
	if math.abs(part - shownHealth) < 0.002 then
		shownHealth = part
	end
	-- what was just lost stays white for a moment
	trail = if trail > shownHealth then math.max(shownHealth, trail - 0.008) else shownHealth
	cut(health.fill, shownHealth)
	cut(health.white, trail)
	local low = part < 0.3
	local beat = if low and not still then math.max(0, math.sin(now * 9)) * 0.45 else 0
	health.image.ImageColor3 = RED:Lerp(GREEN, if still then 0 else health.heal * 0.8)
		:Lerp(WHITE, math.min(math.max(health.flash, beat), 1))
	local pulse = if low and part > 0
		then (0.3 - part) * 1.5 * (if still then 0.7 else 0.6 + 0.4 * math.max(0, math.sin(now * 7)))
		else 0
	for side, edge in alarm do
		alarmLevel[side] *= 0.93
		edge.BackgroundTransparency = 1 - math.min(math.max(alarmLevel[side], pulse), 0.85)
	end
end

local function drawEnergy(now: number, still: boolean)
	local left = energyNow()
	shownEnergy += (left / Powers.Energy.most - shownEnergy) * 0.3
	cut(charge.fill, shownEnergy)
	charge.words.Text = `{math.floor(left)} / {Powers.Energy.most}`
	local no = math.max(0, 1 - (now - lackAt) / 0.4)
	charge.image.ImageColor3 = BLUE:Lerp(WHITE, no)
	charge.words.TextColor3 = Theme.Color.Text:Lerp(RED, no)
	charge.frame.Rotation = if still then 0 else math.sin(now * 55) * no * 1.4
	cut(level.fill, levelPart)
end

local function drawTile(slot: string, tile: Tile, now: number, still: boolean)
	local left = tile.readyAt - now
	local ready = left <= 0
	if slot == "ult" then
		ready = power >= 100
		cut(tile.cover, shownPower / 100)
		tile.words.Text = if small
			then (if ready then "" else `{math.floor(power)}%`)
			elseif ready then tile.name
			else `{tile.name} {math.floor(power)}%`
		tile.cover.Parent.ImageColor3 =
			VIOLET:Lerp(PURPLE, if ready and not still then 0.5 + 0.5 * math.sin(now * 5) else 0.4)
	else
		if ready and tile.readyAt > 0 then -- back again: a little bounce
			if tile.wait > 1 then
				tile.popAt = now
			end
			tile.readyAt = 0
		end
		local count = if left > 0.05 and tile.wait > 1 then `{math.ceil(left)}s` else ""
		if tile.row then
			cut(tile.cover, math.clamp(left / tile.wait, 0, 1))
			tile.words.Text = if small
				then count
				elseif count ~= "" then `{tile.name} {count}`
				else tile.name
		else
			tile.cover.Size = UDim2.fromScale(1, math.clamp(left / tile.wait, 0, 1))
			tile.words.Text = count
		end
		if Battle.locked(slot) then
			ready = false
			tile.words.Text = if small then "" else `Mastery {Powers.Mastery.second}`
		end
		ready = ready and energyNow() >= tile.cost
	end
	tile.icon.ImageTransparency = if ready or slot == "ult" then 0 else 0.55
	tile.words.TextTransparency = if ready or slot == "ult" or not tile.row then 0 else 0.35
	local since = now - tile.popAt
	local pop = if since < 0.4
		then math.sin(since / 0.4 * math.pi * 2) * (0.4 - since) * -0.35
		else 0
	tile.scale.Scale = 1 + pop
	local no = math.max(0, 1 - (now - tile.noAt) / 0.28)
	tile.button.Position = UDim2.new(0.5, math.sin(now * 55) * no * 6, 0.5, 0)
	-- the finishing move cannot wait to be used: its icon hops
	local hop = if slot == "ult"
			and ready
			and not still
		then math.max(0, math.sin(now * 5.5))
		else 0
	tile.icon.Position = tile.home - UDim2.fromScale(0, hop * 0.08)
	tile.icon.Rotation = -hop * 9
end

local function animate()
	local now = os.clock()
	Battle.hold(Battle.hand())
	local still = GuiService.ReducedMotionEnabled
	drawGuard(now, now - lastDraw)
	lastDraw = now
	drawHealth(now, still)
	drawEnergy(now, still)
	shownPower += (power - shownPower) * 0.2
	learned.Size = UDim2.fromScale(masteryPart, 1)
	for slot, tile in tiles do
		drawTile(slot, tile, now, still)
	end
end

-- `alive`: the bars also show while the hands are full and the buttons are gone.
function Battle.show(on: boolean, alive: boolean)
	middle.Visible, list.Visible, hands.Visible = on, on, on
	bars.Visible = alive
end

-- `touch`: round the jump button; otherwise along the bottom with their keys. `under`: the level, the
-- menu button and the coins; the bars come right below them.
function Battle.start(gui: Instance, touch: boolean, under: any)
	small = touch and workspace.CurrentCamera.ViewportSize.Y < 500
	middle = new("Frame", gui, { Name = "TaskBar", BackgroundTransparency = 1 })
	list = new("Frame", gui, { Name = "Moves", BackgroundTransparency = 1 })
	bars = new("Frame", under, { Name = "Bars", BackgroundTransparency = 1 })
	bars.Position = UDim2.new(0, 2, 1, if small then 4 else 8)
	makeBars(gui)
	local function keyOf(key: string): string?
		return if touch then nil else key
	end
	hands = if touch
		then new("Frame", gui, { Name = "Hands", BackgroundTransparency = 1 })
		else middle
	makeSlot(hands, "fists", "fist", keyOf("1"), 1)
	makeSlot(hands, "weapon", "weapon", keyOf("2"), 2)
	makeSlot(middle, "block", "tank", keyOf("C"), 3)
	makeSlot(middle, "dash", Powers.Dash.icon, keyOf("Shift"), 4)
	local tall = if small then 44 else 48
	new("UIListLayout", list, {
		Padding = UDim.new(0, if small then 5 else 7),
		SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
	})
	weapon = Theme.label(list, "", 21, {
		TextColor3 = Theme.Cream,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, 0, 0, 30),
		TextYAlignment = Enum.TextYAlignment.Top,
		Visible = not small,
	})
	mastery = Theme.label(weapon, "Mastery 1", 15, {
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.fromOffset(0, 2),
		Size = UDim2.new(1, -4, 0, 22),
	})
	local groove = new("Frame", weapon, {
		BackgroundColor3 = Theme.Night,
		Position = UDim2.new(0, 0, 1, -5),
		Size = UDim2.new(1, -4, 0, 5),
	})
	learned = new("Frame", groove, { BackgroundColor3 = Theme.Gold, Size = UDim2.fromScale(0, 1) })
	for index, each in { { "one", "Q" }, { "two", "E" }, { "ult", "R" } } do
		makeRow(each[1], keyOf(each[2]), index, tall)
	end
	local wide = if small then 112 else 268
	list.Size = UDim2.fromOffset(wide, tall * 3 + (if small then 10 else 51))
	list.AnchorPoint = Vector2.new(1, 1)
	local side = if small then 56 else 70
	local flow = new("UIListLayout", middle, {
		Padding = UDim.new(0, if small then 8 else 12),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		FillDirection = if small and touch
			then Enum.FillDirection.Vertical
			else Enum.FillDirection.Horizontal,
	})
	for _, slot in { "fists", "weapon", "block", "dash" } do
		tiles[slot].place.Size = UDim2.fromOffset(side, side)
	end
	local gap = flow.Padding.Offset
	local long = if touch then side * 2 + gap else side * 4 + gap * 3
	if touch then
		new("UIListLayout", hands, {
			Padding = UDim.new(0, gap),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			FillDirection = Enum.FillDirection.Horizontal,
		})
		hands.Size = UDim2.fromOffset(long, side)
		hands.AnchorPoint = Vector2.new(0.5, 1)
		hands.Position = UDim2.new(0.5, 0, 1, -12)
		Theme.fits(hands)
	end
	middle.Size = if small and touch
		then UDim2.fromOffset(side, long)
		else UDim2.fromOffset(long, side)
	Theme.fits(middle)
	Theme.fits(list)
	Theme.onScreen(function(scale)
		if touch and small then -- Roblox's jump button: 70 wide, 25 from the right, 20 from the foot
			list.Position = UDim2.new(1, -16, 1, -100)
			middle.AnchorPoint = Vector2.new(1, 1)
			middle.Position = UDim2.new(1, -140, 1, -14)
		elseif touch then -- on a tablet 120 wide, 50 from the right, 90 from the foot
			list.Position = UDim2.new(1, -24, 1, -228)
			middle.AnchorPoint = Vector2.new(1, 1)
			middle.Position = UDim2.new(1, -196, 1, -100)
		else
			list.Position = UDim2.new(1, -22, 1, -20)
			middle.AnchorPoint = Vector2.new(0.5, 1)
			middle.Position = UDim2.new(0.5, 0, 1, -26 * scale)
		end
	end)
	RunService.PreRender:Connect(animate)
end

return Battle
