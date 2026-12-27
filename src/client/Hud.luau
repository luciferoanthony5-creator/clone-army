--!strict
-- The screens: coins, the goal card, army orders, the army and sound windows, and messages.
-- Everything is drawn from the State the server sends; buttons only send requests.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Wire = require(ReplicatedStorage.Shared.Wire)
local Battle = require(script.Parent.Battle)
local PowerWindows = require(script.Parent.PowerWindows)
local Sounds = require(script.Parent.Sounds)
local TestMenu = require(script.Parent.TestMenu)
local Theme = require(script.Parent.Theme)

local Hud = {}
Hud.onAttack = function() end
Hud.onOrder = function(_order: string) end

local Color = Theme.Color
local new = Theme.new
local act = Wire.get("Act")
local gui: ScreenGui
local state: any = nil

local ICON = { Brawler = "brawler", Archer = "archer", Tank = "tank" }
local PAIR = {
	Normal = Theme.Pair.Cyan,
	Slimy = Theme.Pair.Green,
	Golden = Theme.Pair.Gold,
	Frozen = Theme.Pair.Ice,
	Lava = Theme.Pair.Red,
	Galaxy = Theme.Pair.Violet,
}

local coins, income, goal, carryBar, messages, list, fighting, working: any
local steps: { any } = {}
local orders: { [string]: any } = {}
local shown = 0
local armyWindow: Theme.Window
local soundWindow: Theme.Window
local showVolume: { [string]: (number) -> () } = {}

-- Text on the world, for messages and banners.
local function text(parent: Instance, value: string, props: any): any
	local made = new("TextLabel", parent, {
		Text = value,
		Font = Theme.Heavy,
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = true,
		BackgroundTransparency = 1,
	})
	for key, prop in props do
		made[key] = prop
	end
	Theme.outline(made, 2)
	return made
end

-- The army window ---------------------------------------------------------------------------

local rows: { [number]: (clone: any, order: number) -> () } = {}
local rowFrames: { [number]: any } = {}
local rowHeight = 64

local function makeRow(id: number)
	local back, front, tint = Theme.row(list, rowHeight)
	local _, image, tintTile = Theme.tile(front, "brawler", 44)
	local name = Theme.text(front, "", 18, {
		Position = UDim2.new(0, 66, 0.5, -20),
		Size = UDim2.new(1, -310, 0, 20),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local note = Theme.text(front, "", 13, {
		Font = Theme.Body,
		TextColor3 = Color.Muted,
		Position = UDim2.new(0, 66, 0.5, 3),
		Size = UDim2.new(1, -310, 0, 15),
	})
	-- a switch with two halves: fight or work
	local switch = new("Frame", front, {
		BackgroundColor3 = Color.Deep,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -128, 0.5, 0),
		Size = UDim2.fromOffset(108, 48),
	})
	Theme.round(switch, 10)
	local halves = {}
	for index, job in { "army", "work" } do
		local half = Theme.button(switch, Color.Chosen, {
			Name = job,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, (index - 1.5) * 52, 0.5, 0),
			Size = UDim2.fromOffset(50, 44),
		}, function()
			act:FireServer("Job", id, job)
		end)
		halves[job] = { half, Theme.icon(half, if job == "army" then "charge" else "work", 26) }
	end
	-- the first press asks, the second sells
	local armed = 0
	local price = Theme.text(nil, "", 15, { Size = UDim2.new(1, -8, 1, 0) })
	local sell
	local function ask(on: boolean)
		armed = if on then armed + 1 else 0
		sell.BackgroundColor3 = if on then Color.Danger else Color.Raised
		sell.Ask.Visible, price.Visible, sell.Icon.Visible = on, not on, not on
	end
	sell = Theme.button(front, Color.Raised, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -64, 0.5, 0),
		Size = UDim2.fromOffset(108, 44),
	}, function()
		if armed > 0 then
			act:FireServer("Sell", id)
			ask(false)
			return
		end
		ask(true)
		local mine = armed
		task.delay(3, function()
			if armed == mine and sell.Parent then
				ask(false)
			end
		end)
	end)
	price.TextXAlignment = Enum.TextXAlignment.Right
	price.Parent = sell
	Theme.icon(sell, "coins", 20, Color.Coin).Position = UDim2.new(0, 54, 0.5, 0)
	Theme.text(sell, "Sell", 15, {
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(0, 34, 1, 0),
	}).Name =
		"Word"
	Theme.text(sell, "Sure?", 16, {
		Name = "Ask",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color.Danger,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
	})
	sell.Ask:GetPropertyChangedSignal("Visible"):Connect(function()
		sell.Word.Visible = not sell.Ask.Visible
	end)

	rowFrames[id] = back
	rows[id] = function(clone, order)
		local mutation = (Config.Mutations :: any)[clone.mut]
		local pair = if clone.down then Theme.Pair.Grey else (PAIR :: any)[clone.mut]
		tint(pair)
		tintTile(pair)
		Theme.setIcon(image, (ICON :: any)[clone.kind])
		back.LayoutOrder = order
		name.Text = if clone.mut == "Normal" then clone.kind else `{clone.mut} {clone.kind}`
		name.TextColor3 = if clone.down or clone.mut == "Normal" then Color.Text else mutation.color
		note.Text = if clone.down then `Back in {clone.down}s` else `x{mutation.mult} strength`
		price.Text = tostring(clone.sell)
		for job, half in halves do
			local on = clone.job == job
			half[1].BackgroundTransparency = if on then 0 else 1
			half[2].ImageTransparency = if on then 0 else 0.5
		end
	end
end

local cards: { [string]: any } = {}

-- Rows stay and change in place, so a press is never lost to the update each second.
local function drawArmy()
	if not state or not armyWindow.shown() then
		return
	end
	local army, work, here = 0, 0, {}
	for index, clone in state.clones do
		here[clone.id] = true
		if clone.job == "army" then
			army += 1
		else
			work += 1
		end
		if not rows[clone.id] then
			makeRow(clone.id)
		end
		rows[clone.id](clone, (if clone.job == "army" then 0 else 1000) + index)
	end
	for id, frame in rowFrames do
		if not here[id] then
			frame:Destroy()
			rowFrames[id], rows[id] = nil, nil
		end
	end
	fighting.Text = `Fighting <font color="#FFD23E">{army}/{state.army}</font>`
	working.Text = `Working <font color="#FFD23E">{work}/{state.work}</font>`
	-- yellow marks the best clone the player can buy right now
	local best = ""
	for kind, price in state.prices do
		local info = (Config.Kinds :: any)[kind]
		if
			price >= 0
			and state.coins >= price
			and (best == "" or info.order > (Config.Kinds :: any)[best].order)
		then
			best = kind
		end
	end
	for kind, card in cards do
		local price = state.prices[kind]
		local locked = price < 0
		local ink = if kind == best then Color.Ink else Color.Text
		local faint = locked or state.coins < price
		card.button.BackgroundColor3 = if kind == best then Color.Accent else Color.Row
		card.tint(if locked then Theme.Pair.Grey else Theme.Pair.Cyan)
		card.name.TextColor3 = if faint then Color.Muted else ink
		card.price.TextColor3 = if faint
			then Color.Muted
			elseif kind == best then ink
			else Color.Coin
		card.icon.ImageColor3 = card.price.TextColor3
		Theme.setIcon(card.icon, if locked then "locked" else "coins")
		card.price.Text = if locked
			then `Beat level {(Config.Kinds :: any)[kind].unlock}`
			else tostring(price)
	end
end

local function makeArmyWindow()
	armyWindow = Theme.window("Army", "army", "Your army", Theme.Pair.Cyan, 640, 440, "BuyBrawler")
	local body = armyWindow.body
	fighting = Theme.text(body, "", 16, { RichText = true })
	working = Theme.text(body, "", 16, { RichText = true, Position = UDim2.fromOffset(136, 0) })
	list = new("ScrollingFrame", body, {
		Position = UDim2.fromOffset(0, 26),
		Size = UDim2.new(1, 0, 1, -98),
		BackgroundTransparency = 1,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 5,
	})
	new("UIListLayout", list, {
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
	Theme.onScreen(function(_, compact)
		rowHeight = if compact then 54 else 64
		for _, frame in rowFrames do
			frame.Size = UDim2.new(1, -10, 0, rowHeight)
		end
	end)
	for kind, info in Config.Kinds :: any do
		local card = Theme.button(body, Color.Row, {
			Name = "Buy" .. kind,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale((info.order - 0.5) / 3, 1),
			Size = UDim2.new(1 / 3, -8, 0, 62),
		}, function()
			act:FireServer("Clone", kind)
		end)
		local _, _, tint = Theme.tile(card, (ICON :: any)[kind], 44)
		cards[kind] = {
			button = card,
			tint = tint,
			name = Theme.text(card, kind, 17, { Position = UDim2.new(0, 64, 0.5, -19) }),
			icon = Theme.icon(card, "coins", 18),
			price = Theme.text(card, "", 15, {
				Position = UDim2.new(0, 86, 0.5, 2),
				Size = UDim2.new(1, -88, 0, 17),
			}),
		}
		cards[kind].icon.Position = UDim2.new(0, 73, 0.5, 11)
	end
end

-- The sound window --------------------------------------------------------------------------

-- A slider is heard while it moves and saved when it is let go.
local function volumeSlider(name: string, label: string, top: number)
	local box = new("Frame", soundWindow.body, {
		BackgroundColor3 = Color.Row,
		Position = UDim2.fromOffset(0, top),
		Size = UDim2.new(1, 0, 0, 88),
	})
	Theme.round(box, 10)
	Theme.text(box, label, 16, { Position = UDim2.fromOffset(12, 9) })
	local percent = Theme.text(box, "", 16, {
		Position = UDim2.fromOffset(0, 9),
		Size = UDim2.new(1, -12, 0, 18),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	-- the area is much taller than the track, so a thumb can grab it
	local area = new("TextButton", box, {
		Name = name .. "Slider",
		Text = "",
		AutoButtonColor = false,
		Selectable = false, -- a gamepad uses the - and + buttons
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(78, 34),
		Size = UDim2.new(1, -156, 0, 44),
	})
	local track = new("Frame", area, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.new(1, 0, 0, 12),
		BackgroundColor3 = Color.Deep,
	})
	Theme.round(track, 6)
	local fill = new("Frame", track, { BackgroundColor3 = Color3.new(1, 1, 1) })
	Theme.round(fill, 6)
	Theme.gradient(fill, Theme.Pair.Violet, 0)
	local knob = new("Frame", track, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(28, 28),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 2,
	})
	Theme.round(knob, 14)

	local volume = 1
	local function show(value: number)
		volume = math.clamp(math.round(value * 20) / 20, 0, 1)
		fill.Size = UDim2.fromScale(volume, 1)
		knob.Position = UDim2.fromScale(volume, 0.5)
		percent.Text = `{math.round(volume * 100)}%`
		Sounds.setVolume(name, volume)
	end
	local function save()
		act:FireServer("Volume", name, volume)
		if name == "Effects" then
			Sounds.play("Coins") -- so the new loudness can be judged
		end
	end
	showVolume[name] = show
	show(1)
	for _, step in { { "-", -0.1, 0, 34 }, { "+", 0.1, 1, -34 } } :: { any } do
		local press = Theme.button(box, Color.Raised, {
			Name = name .. step[1],
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(step[3], step[4], 0, 56),
			Size = UDim2.fromOffset(44, 44),
		}, function()
			show(volume + step[2])
			save()
		end)
		Theme.text(press, step[1], 24, {
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
		})
	end

	local dragging: InputObject? = nil
	local function drag(input: InputObject)
		show((input.Position.X - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1))
	end
	area.InputBegan:Connect(function(input)
		if
			not dragging
			and (
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			)
		then
			dragging = input
			drag(input)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if
			dragging
			and (
				input == dragging
				or dragging.UserInputType == Enum.UserInputType.MouseButton1
					and input.UserInputType == Enum.UserInputType.MouseMovement
			)
		then
			drag(input)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if
			dragging
			and input.UserInputType == dragging.UserInputType
			and (input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1)
		then
			dragging = nil
			save()
		end
	end)
end

local function makeSoundWindow()
	soundWindow = Theme.window("Sound", "speaker", "Sound", Theme.Pair.Violet, 440, 256, "Music-")
	volumeSlider("Music", "Music", 0)
	volumeSlider("Effects", "Sound effects", 96)
	-- the icons' licence asks for this
	Theme.text(soundWindow.body, "Icons: lorc, delapouite, game-icons.net, CC BY 3.0", 11, {
		Font = Theme.Body,
		TextColor3 = Color.Muted,
		Position = UDim2.fromOffset(0, 191),
	})
end

-- Messages ----------------------------------------------------------------------------------

function Hud.say(value: string, color: Color3?, seconds: number?)
	shown += 1
	local label = text(messages, value, {
		Size = UDim2.new(1, 0, 0, 30),
		TextColor3 = color or Color3.new(1, 1, 1),
		LayoutOrder = shown,
	})
	local all = {}
	for _, each in messages:GetChildren() do
		if each:IsA("TextLabel") then
			table.insert(all, each)
		end
	end
	if #all > 3 then
		all[1]:Destroy()
	end
	task.delay(seconds or 2.5, function()
		if label.Parent then
			local fade = TweenService:Create(label, TweenInfo.new(0.4), { TextTransparency = 1 })
			local stroke = label:FindFirstChildOfClass("UIStroke")
			if stroke then
				TweenService:Create(stroke, TweenInfo.new(0.4), { Transparency = 1 }):Play()
			end
			fade.Completed:Once(function()
				label:Destroy()
			end)
			fade:Play()
		end
	end)
end

function Hud.banner(title: string, line: string, color: Color3)
	local holder = new("Frame", gui, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.33),
		Size = UDim2.fromScale(0.6, 0.17),
		BackgroundTransparency = 1,
	})
	new("UISizeConstraint", holder, { MaxSize = Vector2.new(720, 170) })
	local scale = new("UIScale", holder, { Scale = 0.2 })
	text(holder, title, { Size = UDim2.fromScale(1, 0.62), TextColor3 = color })
	text(holder, line, { Size = UDim2.fromScale(1, 0.32), Position = UDim2.fromScale(0, 0.66) })
	TweenService:Create(
		scale,
		TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1 }
	):Play()
	task.delay(2.6, function()
		local out = TweenService:Create(scale, TweenInfo.new(0.2), { Scale = 0 })
		out.Completed:Once(function()
			holder:Destroy()
		end)
		out:Play()
	end)
end

function Hud.pop(value: string, at: Vector3, color: Color3)
	local spot = Instance.new("Attachment")
	spot.WorldPosition = at + Vector3.new((math.random() - 0.5) * 2, 0, (math.random() - 0.5) * 2)
	spot.Parent = workspace.Terrain
	local board = new(
		"BillboardGui",
		spot,
		{ Size = UDim2.fromScale(4, 1.5), AlwaysOnTop = true, MaxDistance = 120 }
	)
	text(board, value, { Size = UDim2.fromScale(1, 1), TextColor3 = color })
	TweenService:Create(
		board,
		TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ StudsOffsetWorldSpace = Vector3.new(0, 4, 0) }
	):Play()
	task.delay(0.75, spot.Destroy, spot)
end

function Hud.update(now: any)
	local before = state
	state = now
	coins.Text = tostring(now.coins)
	income.Text = `+{now.income}/s`
	goal.Text = now.goalText
	carryBar.Visible = now.carrying
	for level, step in steps do
		step.BackgroundColor3 = if level <= now.best then Color.Accent else Color.Empty
	end
	for name, order in orders do
		local on = name == now.order
		order.BackgroundColor3 = if on then Color.Accent else Color.Panel
		order.Icon.ImageColor3 = if on then Color.Ink else Color.Text
		order.Word.TextColor3 = order.Icon.ImageColor3
		if order:FindFirstChild("Key") then
			order.Key.TextColor3 = if on then Color.Ink else Color.Muted
		end
	end
	if not before then -- the saved volumes; from here on the sliders lead
		for name, value in now.volume do
			showVolume[name](value)
		end
	end
	if before and now.coins > before.coins + 5 then
		coins.TextColor3 = Color.Coin
		TweenService:Create(coins, TweenInfo.new(0.5), { TextColor3 = Color.Text }):Play()
	end
	Battle.set(now.style, now.ult)
	Battle.show(not now.carrying)
	PowerWindows.update(now)
	drawArmy()
end

local function makeScreen(touch: boolean)
	local purse = Theme.panel(gui, { Name = "Purse" })
	Theme.fits(purse)
	local coin = Theme.icon(purse, "coins", 36, Color.Coin)
	coins = Theme.text(purse, "0", 28, {})
	income = Theme.text(purse, "", 15, { TextColor3 = Color.Good })

	local rail = new("Frame", gui, {
		Name = "Rail",
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.XY,
	})
	Theme.fits(rail)
	local railList = new("UIListLayout", rail, {
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
	local army, armySlot = Theme.hudButton(rail, "army", "Army", 1, function()
		Hud.toggle()
	end)
	Theme.edge(army, Theme.Pair.Cyan)
	local slots = { armySlot }
	for order, each in
		{
			{ "slashes", "Moves", PowerWindows.toggleMoves, Theme.Pair.Red },
			{ "box", "Boxes", PowerWindows.toggleBoxes, Theme.Pair.Gold },
			{ "speaker", "Sound", Hud.toggleSound, Theme.Pair.Violet },
			{ "flask", "Test", TestMenu.toggle, Theme.Pair.Green },
		} :: { any }
	do
		if each[2] == "Test" and not Config.isTest() then
			continue
		end
		local made, slot = Theme.hudButton(rail, each[1], each[2], order + 1, each[3])
		Theme.edge(made, each[4])
		table.insert(slots, slot)
	end

	-- the goal, with the messages under it
	local top = new("Frame", gui, {
		Name = "Top",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(420, 190),
	})
	Theme.fits(top)
	new("UIListLayout", top, {
		Padding = UDim.new(0, 6),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
	local card = Theme.panel(top, {})
	local small = Theme.text(card, "Next goal", 12, {
		Font = Theme.Body,
		TextColor3 = Color.Muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 9),
	})
	goal = Theme.text(card, "", 18, {
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local bar = new("Frame", card, {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 18, 1, -10),
		Size = UDim2.new(1, -32, 0, 7),
	})
	for level = 1, #Config.Camps do -- one piece for each camp level beaten
		local count = #Config.Camps
		steps[level] = new("Frame", bar, {
			Position = UDim2.fromScale((level - 1) / count, 0),
			Size = UDim2.new(1 / count, -4, 1, 0),
			BackgroundColor3 = Color.Empty,
		})
		Theme.round(steps[level], 4)
	end
	messages = new("Frame", top, {
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 100),
		BackgroundTransparency = 1,
	})
	new("UIListLayout", messages, { SortOrder = Enum.SortOrder.LayoutOrder })

	-- orders: bottom left on a computer; on a touch screen under the other buttons at the left,
	-- because the right thumb has the battle buttons
	local bottom = new("Frame", gui, {
		Name = "Orders",
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.XY,
		AnchorPoint = if touch then Vector2.zero else Vector2.new(0, 1),
	})
	Theme.fits(bottom)
	new("UIListLayout", bottom, {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
	for index, order in
		{ { "follow", "Follow" }, { "charge", "Charge!" }, { "retreat", "Retreat" } }
	do
		local made = Theme.hudButton(bottom, order[1], order[2], index, function()
			Hud.onOrder(order[1])
		end)
		orders[order[1]] = made
		if not touch then
			Theme.text(made, tostring(index), 11, {
				Name = "Key",
				Font = Theme.Body,
				TextColor3 = Color.Muted,
				Position = UDim2.fromOffset(0, 5),
				Size = UDim2.new(1, -8, 0, 12),
				TextXAlignment = Enum.TextXAlignment.Right,
			})
		end
	end
	local hit: any = nil
	if touch then
		hit = Theme.new("TextButton", gui, {
			Name = "Hit",
			Text = "",
			AnchorPoint = Vector2.new(1, 1),
			BackgroundColor3 = Color.Danger,
		})
		new("UICorner", hit, { CornerRadius = UDim.new(0.5, 0) })
		new("UIStroke", hit, {
			Color = Color3.new(1, 1, 1),
			Thickness = 3,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		})
		Theme.icon(hit, "brawler", 40)
		hit.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				Hud.onAttack()
			end
		end)
	end

	carryBar = Theme.panel(gui, {
		Name = "Carry",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(300, 56),
		Visible = false,
	})
	Theme.fits(carryBar)
	Theme.text(carryBar, "Hands full!", 17, { Position = UDim2.fromOffset(14, 10) })
	Theme.text(carryBar, "Your clones cover you", 12, {
		Font = Theme.Body,
		TextColor3 = Color.Muted,
		Position = UDim2.fromOffset(14, 32),
	})
	local drop = Theme.button(carryBar, Color.Raised, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -50, 0.5, 0),
		Size = UDim2.fromOffset(84, 44),
	}, function()
		act:FireServer("Drop")
	end)
	Theme.text(drop, "Drop", 16, {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
	})

	-- the panels are as wide as what they say
	local tall = 72
	local function fitText()
		local widest = math.max(Theme.width(coins), Theme.width(income))
		purse.Size = UDim2.fromOffset(74 + widest, tall)
		card.Size = UDim2.fromOffset(math.max(220, Theme.width(goal) + 36), tall)
	end
	for _, label in { coins, income, goal } do
		label:GetPropertyChangedSignal("Text"):Connect(fitText)
	end

	Theme.onScreen(function(scale, compact)
		tall = if compact then 56 else 72
		local edge = if compact then 8 else 16
		purse.Position = UDim2.fromOffset(16, edge)
		coin.Position = UDim2.new(0, 30, 0.5, 0)
		coins.Position = UDim2.fromOffset(58, if compact then 5 else 10)
		coins.TextSize = if compact then 23 else 28
		income.Position = UDim2.fromOffset(58, if compact then 32 else 42)
		railList.FillDirection = if compact
			then Enum.FillDirection.Horizontal
			else Enum.FillDirection.Vertical
		for _, slot in slots do
			slot.Size = UDim2.fromOffset(if compact then 50 else 64, if compact then 50 else 64)
		end
		top.Position = UDim2.new(0.5, 0, 0, edge)
		small.Visible = not compact
		goal.Position = UDim2.fromOffset(0, if compact then 11 else 27)
		goal.TextSize = if compact then 16 else 18
		fitText()
		for _, order in orders do
			order.Parent.Size = if compact
				then UDim2.fromOffset(56, 50)
				else UDim2.fromOffset(92, 68)
		end
		if not touch then
			bottom.Position = UDim2.new(0, 16, 1, -16)
		end
		carryBar.Position = if touch
			then UDim2.new(0.5, if compact then -20 else 0, 1, -12) -- clear of the hit button
			else UDim2.new(0.5, 0, 1, -16 - 76 * scale)
		if hit then
			hit.Size = if compact then UDim2.fromOffset(76, 76) else UDim2.fromOffset(100, 100)
			hit.Position = if compact
				then UDim2.new(1, -112, 1, -20)
				else UDim2.new(1, -196, 1, -100)
		end
	end)
	-- everything at the left stacks up under the coins
	local function placeRail()
		local at, size = purse.AbsolutePosition - gui.AbsolutePosition, purse.AbsoluteSize
		local gap = if railList.FillDirection == Enum.FillDirection.Horizontal then 6 else 8
		rail.Position = UDim2.fromOffset(at.X, at.Y + size.Y + gap)
		if touch then
			bottom.Position = UDim2.fromOffset(at.X, at.Y + size.Y + gap * 2 + rail.AbsoluteSize.Y)
		end
	end
	for _, each in { purse, rail } do
		each:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeRail)
	end
	purse:GetPropertyChangedSignal("AbsolutePosition"):Connect(placeRail)
	railList:GetPropertyChangedSignal("FillDirection"):Connect(placeRail)
	placeRail()
	Battle.start(gui, touch)
end

-- During a finishing move only its name is on the screen.
function Hud.film(on: boolean)
	gui.Enabled = not on
end

function Hud.shout(words: string, color: Color3)
	local screen = new("ScreenGui", Players.LocalPlayer:WaitForChild("PlayerGui"), {
		Name = "Shout",
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		DisplayOrder = 20,
	})
	for _, y in { 0, 1 } do -- film bars
		local bar = new("Frame", screen, {
			BackgroundColor3 = Color3.new(),
			AnchorPoint = Vector2.new(0, y),
			Position = UDim2.fromScale(0, y),
			Size = UDim2.fromScale(1, 0),
		})
		TweenService:Create(bar, TweenInfo.new(0.25), { Size = UDim2.fromScale(1, 0.09) }):Play()
	end
	local label = text(screen, words, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.89),
		Size = UDim2.fromScale(0.8, 0.17),
		TextColor3 = color,
	})
	local stroke = label:FindFirstChildOfClass("UIStroke")
	stroke.Thickness = 5
	local scale = new("UIScale", label, { Scale = 2.6 })
	TweenService:Create(scale, TweenInfo.new(0.32, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(2.75, screen.Destroy, screen)
end

function Hud.start()
	gui = new("ScreenGui", Players.LocalPlayer:WaitForChild("PlayerGui"), {
		Name = "Hud",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	makeScreen(UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled)
	makeArmyWindow()
	makeSoundWindow()
	PowerWindows.start()
	if Config.isTest() then
		TestMenu.start()
	end
end

function Hud.toggleSound()
	soundWindow.toggle()
end

function Hud.toggle()
	armyWindow.toggle()
	drawArmy()
end

return Hud
