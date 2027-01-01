--!strict
-- The screens: coins, the goal card, army orders, the army and sound windows, and messages.
-- Everything is drawn from the State the server sends; buttons only send requests.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Journey = require(ReplicatedStorage.Shared.Journey)
local Wire = require(ReplicatedStorage.Shared.Wire)
local Bars = require(script.Parent.Bars)
local Battle = require(script.Parent.Battle)
local Eye = require(script.Parent.Eye)
local Streak = require(script.Parent.Streak)
local PathWindow = require(script.Parent.PathWindow)
local PowerWindows = require(script.Parent.PowerWindows)
local Sounds = require(script.Parent.Sounds)
local TestMenu = require(script.Parent.TestMenu)
local Theme = require(script.Parent.Theme)

local Hud = {}
Hud.onAttack = function(_down: boolean) end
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

local coins, income, goal, carryBar, messages: any
local showGoal: () -> () = nil :: any
local pressArmy, pressJob: any -- "Press here!" signs for making a strong worker a fighter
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
-- Every clone is a badge in the colours of its mutation, standing with the fighters or the workers.
-- Empty places show as holes. The chosen badge has its card at the right.

-- A small gold sign that bobs beside a button, for the guide.
local function pressSign(on: Instance, words: string): any
	local sign = Theme.plate(on, Theme.Pair.Gold, 999, { ZIndex = 6, Visible = false })
	local label = Theme.label(sign.face, words, 16)
	sign.frame.Size = UDim2.fromOffset(Theme.width(label) + 26, 32)
	local scale = new("UIScale", sign.frame, { Scale = 0.94 })
	TweenService:Create(
		scale,
		TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Scale = 1.1 }
	):Play()
	return sign.frame
end

local badges: { [number]: any } = {}
local chosen: number? = nil
local shelves: { [string]: any } = {}
local clonecard: any = nil
local buys: { [string]: any } = {}
local armed = false -- the first press on Sell asks, the second sells
local drawArmy: () -> ()

local function dash(button: any, pair: Theme.Pair): any
	return new("UIStroke", button, {
		Color = pair[1],
		Thickness = 5,
		Enabled = false,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

local function makeBadge(id: number): any
	local slot = new("Frame", nil, { BackgroundTransparency = 1 })
	local button, plate = Theme.candy(slot, Theme.Pair.Cyan, 16, {
		Name = "Clone",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
	}, function()
		chosen, armed = id, false
		drawArmy()
	end)
	local icon = Theme.icon(plate.face, "brawler", 10)
	icon.Size = UDim2.fromScale(0.7, 0.7)
	return {
		slot = slot,
		plate = plate,
		icon = icon,
		edge = dash(button, { Color3.new(1, 1, 1) }),
		wait = Theme.label(plate.face, "", 17),
	}
end

local function nameOf(clone: any): string
	return if clone.mut == "Normal" then clone.kind else `{clone.mut} {clone.kind}`
end

local function drawCard(clone: any)
	clonecard.plate.frame.Visible = clone ~= nil
	if not clone then
		return
	end
	local pair = (PAIR :: any)[clone.mut]
	clonecard.plate.tint({ pair[1]:Lerp(Color.Outline, 0.12), pair[2]:Lerp(Color.Outline, 0.35) })
	clonecard.disc.tint(pair)
	Theme.setIcon(clonecard.icon, (ICON :: any)[clone.kind])
	clonecard.name.Text = nameOf(clone)
	clonecard.note.Text = if clone.down
		then `Back in {clone.down}s`
		else `x{(Config.Mutations :: any)[clone.mut].mult} strength`
	local fights = clone.job == "army"
	pressJob.Visible = clone.id == state.hint
	if pressJob.Visible then
		clonecard.note.Text = if fights then "Workers earn coins!" else "Stronger than a fighter!"
	end
	Theme.setIcon(clonecard.jobIcon, if fights then "work" else "charge")
	clonecard.job.Text = if fights then "Go work" else "Go fight"
	clonecard.jobPlate.tint(if fights then Theme.Pair.Blue else Theme.Pair.Red)
	clonecard.sell.Text = if armed then "Sure?" else `Sell  {clone.sell}`
	clonecard.sellPlate.tint(if armed then Theme.Pair.Red else Theme.Pair.Gold)
end

-- Badges stay and change in place, so a press is never lost to the update each second.
drawArmy = function()
	if not state or not armyWindow.shown() then
		return
	end
	local count, here, picked = { army = 0, work = 0 }, {}, nil
	for index, clone in state.clones do
		here[clone.id] = true
		count[clone.job] += 1
		local badge = badges[clone.id] or makeBadge(clone.id)
		badges[clone.id] = badge
		badge.slot.LayoutOrder = index
		badge.slot.Parent = shelves[clone.job].grid
		badge.plate.tint(if clone.down then Theme.Pair.Slate else (PAIR :: any)[clone.mut])
		Theme.setIcon(badge.icon, (ICON :: any)[clone.kind])
		badge.icon.ImageTransparency = if clone.down then 0.6 else 0
		badge.wait.Text = if clone.down then `{clone.down}s` else ""
		if clone.id == chosen then
			picked = clone
		end
	end
	for id, badge in badges do
		if not here[id] then
			badge.slot:Destroy()
			badges[id] = nil
		end
	end
	if not picked then
		picked, armed = state.clones[1], false
		chosen = picked and picked.id
	end
	for id, badge in badges do
		badge.edge.Enabled = id == chosen
	end
	drawCard(picked)
	for job, shelf in shelves do
		shelf.title.Text = `{shelf.word}  {count[job]}/{state[job]}`
		for index = #shelf.holes + 1, 40 do -- holes for the places still empty
			local hole = new("Frame", shelf.grid, {
				BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = 0.86,
				LayoutOrder = 1000 + index,
			})
			Theme.round(hole, 16)
			shelf.holes[index] = hole
		end
		for index, hole in shelf.holes do
			hole.Visible = index <= state[job] - count[job]
		end
	end
	-- gold marks the best clone the player can buy right now
	local best = ""
	for kind, price in state.prices do
		local order = (Config.Kinds :: any)[kind].order
		if
			price >= 0
			and state.coins >= price
			and (best == "" or order > (Config.Kinds :: any)[best].order)
		then
			best = kind
		end
	end
	for kind, buy in buys do
		local price = state.prices[kind]
		local locked = price < 0
		buy.plate.tint(
			if locked or state.coins < price
				then Theme.Pair.Slate
				elseif kind == best then Theme.Pair.Gold
				else Theme.Pair.Cyan
		)
		buy.coin.Visible = not locked
		Theme.setIcon(buy.icon, if locked then "locked" else (ICON :: any)[kind])
		buy.price.Text = if locked
			then `Beat level {Journey.levelOf("clone", kind)}`
			else tostring(price)
		buy.price.Position = UDim2.new(0, if locked then buy.left else buy.left + 22, 0.5, 1)
	end
end

local function makeArmyWindow()
	armyWindow = Theme.window("Army", "Your army", Theme.Pair.Cyan, 700, 480, "BuyBrawler")
	local body = armyWindow.body
	local list = new("ScrollingFrame", body, {
		BackgroundTransparency = 1,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 6,
	})
	new("UIListLayout", list, { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder })
	new("UIPadding", list, { -- room for the ring round a chosen badge
		PaddingLeft = UDim.new(0, 6),
		PaddingTop = UDim.new(0, 2),
		PaddingBottom = UDim.new(0, 8),
	})
	for order, each in
		{
			{ "army", "Fighting", "charge", Theme.Pair.Red },
			{ "work", "Working", "work", Theme.Pair.Blue },
		} :: { any }
	do
		local sign = Theme.plate(
			list,
			each[4],
			999,
			{ Size = UDim2.fromOffset(196, 36), LayoutOrder = order * 2 - 1 }
		)
		Theme.icon(sign.face, each[3], 22).Position = UDim2.new(0, 22, 0.5, 0)
		local title = Theme.label(sign.face, "", 17, {
			Position = UDim2.fromOffset(38, 0),
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		local grid = new("Frame", list, {
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = order * 2,
			Size = UDim2.new(1, -12, 0, 0),
		})
		local cells = new("UIGridLayout", grid, {
			CellPadding = UDim2.fromOffset(9, 9),
			SortOrder = Enum.SortOrder.LayoutOrder,
		})
		Theme.onScreen(function(_, compact)
			cells.CellSize =
				UDim2.fromOffset(if compact then 48 else 60, if compact then 48 else 60)
		end)
		shelves[each[1]] = { grid = grid, title = title, word = each[2], holes = {} }
	end

	-- the card of the chosen clone
	local card = Theme.plate(
		body,
		Theme.Pair.Cyan,
		24,
		{ AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0) }
	)
	local disc =
		Theme.plate(card.face, Theme.Pair.Cyan, 999, { AnchorPoint = Vector2.new(0.5, 0.5) })
	local job, jobPlate = Theme.candy(
		card.face,
		Theme.Pair.Blue,
		13,
		{ Name = "Job", AnchorPoint = Vector2.new(0.5, 1) },
		function()
			local clone = badges[chosen :: number] and chosen
			for _, each in state.clones do
				if each.id == clone then
					act:FireServer("Job", clone, if each.job == "army" then "work" else "army")
				end
			end
		end
	)
	local sell, sellPlate = Theme.candy(
		card.face,
		Theme.Pair.Gold,
		13,
		{ Name = "Sell", AnchorPoint = Vector2.new(0.5, 1) },
		function()
			if armed then
				armed = false
				act:FireServer("Sell", chosen)
			else
				armed = true
				local mine = chosen
				task.delay(3, function()
					if armed and mine == chosen then
						armed = false
						drawArmy()
					end
				end)
			end
			drawArmy()
		end
	)
	pressJob = pressSign(job, "Press here!")
	pressJob.AnchorPoint, pressJob.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 0, -4)
	local jobIcon = Theme.icon(jobPlate.face, "work", 24)
	jobIcon.Position = UDim2.new(0, 24, 0.5, 0)
	clonecard = {
		plate = card,
		disc = disc,
		icon = Theme.icon(disc.face, "brawler", 10),
		name = Theme.label(card.face, "", 18, { TextWrapped = true }),
		note = Theme.label(card.face, "", 14),
		jobIcon = jobIcon,
		job = Theme.label(jobPlate.face, "", 17, { Position = UDim2.fromOffset(16, 0) }),
		jobPlate = jobPlate,
		sell = Theme.label(sellPlate.face, "", 17),
		sellPlate = sellPlate,
	}
	clonecard.icon.Size = UDim2.fromScale(0.68, 0.68)
	Theme.onScreen(function(_, compact)
		local wide, low = if compact then 156 else 190, if compact then 58 else 72
		list.Size = UDim2.new(1, -wide - 14, 1, -low - 6)
		card.frame.Size = UDim2.new(0, wide, 1, if compact then 0 else -low - 14)
		local size = if compact then 72 else 104
		disc.frame.Size = UDim2.fromOffset(size, size)
		disc.frame.Position = UDim2.new(0.5, 0, 0, size / 2 + (if compact then 10 else 18))
		clonecard.name.Position = UDim2.fromOffset(4, size + (if compact then 12 else 26))
		clonecard.name.Size = UDim2.new(1, -8, 0, 22)
		clonecard.name.TextSize = if compact then 16 else 19
		clonecard.note.Position = UDim2.fromOffset(0, size + (if compact then 34 else 50))
		clonecard.note.Size = UDim2.new(1, 0, 0, 16)
		-- 24 outside, 3 of outline and a gap of 8 leave 13 for the buttons inside
		for index, press in { sell, job } do
			press.Size = UDim2.new(1, -16, 0, 48)
			press.Position = UDim2.new(0.5, 0, 1, -8 - (index - 1) * 54)
		end
	end)

	-- new clones: one pill for each kind, its head in a round window like the clone tube's
	for kind, info in Config.Kinds :: any do
		local press, plate = Theme.candy(body, Theme.Pair.Cyan, 999, {
			Name = "Buy" .. kind,
			AnchorPoint = Vector2.new(0.5, 1),
		}, function()
			act:FireServer("Clone", kind)
		end)
		local head = new("Frame", plate.face, {
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = Color.Outline,
			BackgroundTransparency = 0.6,
			Position = UDim2.new(0, 6, 0.5, 0),
		})
		new("UICorner", head, { CornerRadius = UDim.new(0.5, 0) })
		local icon = Theme.icon(head, (ICON :: any)[kind], 10)
		icon.Size = UDim2.fromScale(0.74, 0.74)
		local name =
			Theme.label(plate.face, kind, 18, { TextXAlignment = Enum.TextXAlignment.Left })
		local price = Theme.label(plate.face, "", 16, { TextXAlignment = Enum.TextXAlignment.Left })
		local coin = Theme.shape(plate.face, "coin", 20)
		buys[kind] = { plate = plate, icon = icon, price = price, coin = coin, left = 58 }
		Theme.onScreen(function(_, compact)
			local tall, wide = if compact then 52 else 66, if compact then 156 else 0
			local size = tall - 22
			local left = size + 14
			buys[kind].left = left
			press.Position = UDim2.new(
				(info.order - 0.5) / 3,
				-(wide + (if compact then 14 else 0)) * (info.order - 0.5) / 3,
				1,
				0
			)
			press.Size = UDim2.new(1 / 3, -10 - (if compact then (wide + 14) / 3 else 0), 0, tall)
			head.Size = UDim2.fromOffset(size, size)
			name.Position, name.Size = UDim2.new(0, left, 0.5, -20), UDim2.new(1, -left, 0, 20)
			name.TextSize = if compact then 15 else 19
			price.Size = UDim2.new(1, -left - 20, 0, 18)
			price.Position = UDim2.new(0, left + 22, 0.5, 1)
			price.TextSize = if compact then 13 else 16
			coin.Position = UDim2.new(0, left + 9, 0.5, 10)
		end)
	end
end

-- The sound window --------------------------------------------------------------------------

-- A slider is heard while it moves and saved when it is let go.
local function volumeSlider(
	name: string,
	label: string,
	icon: string,
	pair: Theme.Pair,
	top: number
)
	local box = new("Frame", soundWindow.body, {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, top),
		Size = UDim2.new(1, 0, 0, 88),
	})
	Theme.label(box, label, 20, { Size = UDim2.new(1, 0, 0, 24) })
	-- a fat pill that fills up; the percentage is written on the knob
	local pill = Theme.plate(box, Theme.Pair.Slate, 999, {
		Position = UDim2.fromOffset(58, 30),
		Size = UDim2.new(1, -116, 0, 50),
	})
	local area = new("TextButton", pill.face, {
		Name = name .. "Slider",
		Text = "",
		AutoButtonColor = false,
		Selectable = false, -- a gamepad uses the - and + buttons
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 3,
	})
	-- the knob's middle travels between the round ends
	local track = new("Frame", pill.face, {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(20, 0),
		Size = UDim2.new(1, -40, 1, 0),
	})
	local fill = new("Frame", track, {
		BackgroundColor3 = Color3.new(1, 1, 1),
		Position = UDim2.fromOffset(-20, 0),
	})
	new("UICorner", fill, { CornerRadius = UDim.new(0.5, 0) })
	Theme.gradient(fill, pair, 90)
	local knob = Theme.plate(track, { Color3.new(1, 1, 1), Color3.fromRGB(214, 222, 240) }, 999, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(60, 60),
		ZIndex = 2,
	}).frame
	Theme.icon(knob.Face, icon, 22, pair[2]).Position = UDim2.fromScale(0.5, 0.34)
	local percent = Theme.text(knob.Face, "", 13, {
		TextColor3 = Color.Outline,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromScale(0, 0.58),
	})

	local volume = 1
	local function show(value: number)
		volume = math.clamp(math.round(value * 20) / 20, 0, 1)
		fill.Size = UDim2.new(volume, 40, 1, 0)
		knob.Position = UDim2.fromScale(volume, 0.5)
		percent.Text = `{math.round(volume * 100)}%`
		if name == "Shake" then
			Eye.scale = volume
		else
			Sounds.setVolume(name, volume)
		end
	end
	local function save()
		act:FireServer("Volume", name, volume)
		if name == "Effects" then
			Sounds.play("Coins") -- so the new loudness can be judged
		elseif name == "Shake" then
			Eye.shake(0.8)
		end
	end
	showVolume[name] = show
	show(1)
	for _, step in { { "-", -0.1, 0, 26 }, { "+", 0.1, 1, -26 } } :: { any } do
		local _, press = Theme.candy(box, pair, 999, {
			Name = name .. step[1],
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(step[3], step[4], 0, 55),
			Size = UDim2.fromOffset(50, 50),
		}, function()
			show(volume + step[2])
			save()
		end)
		Theme.label(press.face, step[1], 28)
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
	soundWindow = Theme.window("Sound", "Sound", Theme.Pair.Violet, 480, 362, "Music-")
	volumeSlider("Music", "Music", "drum", Theme.Pair.Violet, 0)
	volumeSlider("Effects", "Sound effects", "speaker", Theme.Pair.Cyan, 94)
	volumeSlider("Shake", "Camera shake", "wave", Theme.Pair.Gold, 188)
	-- the icons' licence asks for this
	Theme.text(soundWindow.body, "Icons: lorc, delapouite, game-icons.net, CC BY 3.0", 12, {
		Font = Theme.Body,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 288),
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
	if Theme.anyOpen() then -- on a pill of its own, so it reads over the window
		label.Size = UDim2.fromOffset(0, 34)
		label.AutomaticSize = Enum.AutomaticSize.X
		label.TextScaled, label.TextSize = false, 18
		label.BackgroundTransparency, label.BackgroundColor3 = 0, Theme.Pair.Slate[2]
		Theme.round(label, 17)
		new("UIPadding", label, { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18) })
	end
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
	showGoal()
	carryBar.Visible = now.carrying
	for level, step in steps do
		local won = level <= now.best
		step.ImageColor3 = if won then Color.Accent else Color3.fromRGB(92, 100, 160)
	end
	for name, order in orders do -- the one in use is bright, the others wait
		local on = name == now.order
		order.plate.tint(if on
			then order.pair
			else {
				order.pair[1]:Lerp(Color.Outline, 0.28),
				order.pair[2]:Lerp(Color.Outline, 0.28),
			})
		order.edge.Enabled = on
	end
	if not before then -- the saved volumes; from here on the sliders lead
		for name, value in now.volume do
			showVolume[name](value)
		end
	end
	if before and now.coins > before.coins + 5 then
		coins.TextColor3 = Color.Coin
		TweenService:Create(coins, TweenInfo.new(0.5), { TextColor3 = Theme.Cream }):Play()
	end
	pressArmy.Visible = now.hint ~= nil
	Battle.set(now.style, now.ult)
	Battle.show(not now.carrying and not Theme.anyOpen(), not Theme.anyOpen())
	PowerWindows.update(now)
	PathWindow.update(now)
	drawArmy()
end

local function makeScreen(touch: boolean)
	-- a big coin lying on a pill, with what the workers earn on a tag below
	local purse = new("Frame", gui, { Name = "Purse", BackgroundTransparency = 1 })
	Theme.fits(purse)
	local pill = Theme.plate(purse, Theme.Pair.Blue, 999, {})
	coins = Theme.label(pill.face, "0", 28, {
		TextColor3 = Theme.Cream,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local tag = Theme.plate(purse, Theme.Pair.Green, 999, { ZIndex = 2 })
	income = Theme.label(tag.face, "", 14)
	local coin = Theme.shape(purse, "coin", 60)
	coin.ZIndex = 3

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
	local slots = {}
	for order, each in
		{
			{
				"army",
				"Army",
				function()
					Hud.toggle()
				end,
				Theme.Pair.Cyan,
			},
			{ "crown", "Path", PathWindow.toggle, Theme.Pair.Gold },
			{ "slashes", "Class", PowerWindows.toggleMoves, Theme.Pair.Red },
			{
				"speaker",
				"Sound",
				function()
					Hud.toggleSound()
				end,
				Theme.Pair.Violet,
			},
			{ "flask", "Test", TestMenu.toggle, Theme.Pair.Green },
		} :: { any }
	do
		if each[2] ~= "Test" or Config.isTester(Players.LocalPlayer) then
			local _, slot = Theme.hudButton(rail, each[1], each[2], order, each[4], each[3])
			table.insert(slots, slot)
		end
	end

	pressArmy = pressSign(slots[1], "Press here!")

	-- the goal, with the messages under it
	local front = new("ScreenGui", gui.Parent, { -- messages also show over an open window
		Name = "Messages",
		ResetOnSpawn = false,
		DisplayOrder = 15,
	})
	gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		front.Enabled = gui.Enabled
	end)
	local edge = 16
	local top = new("Frame", front, {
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
	-- the goal is a ribbon with a star for each camp level beaten
	local card = new("Frame", top, { BackgroundTransparency = 1 })
	local ribbon, words, fitRibbon = Theme.ribbon(card, "", Theme.Pair.Blue, 40)
	ribbon.AnchorPoint = Vector2.new(0.5, 0)
	ribbon.Position = UDim2.fromScale(0.5, 0)
	goal = words
	for level = 1, #Config.Camps do
		steps[level] = Theme.shape(card, "star", 30)
		steps[level].ZIndex = 2
	end
	Bars.start(top)
	Streak.start(gui)
	messages = new("Frame", top, {
		LayoutOrder = 3,
		Size = UDim2.new(1, 0, 0, 100),
		BackgroundTransparency = 1,
	})
	new("UIListLayout", messages, {
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	})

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
		Padding = UDim.new(0, 12),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
	for index, order in
		{
			{ "follow", "Follow", Theme.Pair.Blue },
			{ "charge", "Charge!", Theme.Pair.Red },
			{ "retreat", "Retreat", Theme.Pair.Green },
		} :: { any }
	do
		local made, slot, plate = Theme.hudButton(
			bottom,
			order[1],
			order[2],
			index,
			order[3],
			function()
				Hud.onOrder(order[1])
			end
		)
		-- round, with the word on the lower edge
		plate.corner(999)
		made:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0.5, 0)
		plate.face.Icon.Position = UDim2.fromScale(0.5, 0.46)
		plate.face.Word.Position = UDim2.new(0, -6, 1, 9)
		orders[order[1]] = {
			slot = slot,
			plate = plate,
			pair = order[3],
			edge = dash(made, { Color3.new(1, 1, 1) }),
		}
		orders[order[1]].edge.Thickness = 3
		if not touch then
			Theme.label(plate.face, tostring(index), 13, {
				Name = "Key",
				Position = UDim2.new(1, -12, 0, -4),
				Size = UDim2.fromOffset(16, 15),
			})
		end
	end
	local hit: any = nil
	if touch then
		hit = new("TextButton", gui, {
			Name = "Hit",
			Text = "",
			AnchorPoint = Vector2.new(1, 1),
			BackgroundTransparency = 1,
		})
		local red = Theme.plate(
			hit,
			{ Color3.fromRGB(255, 112, 104), Color3.fromRGB(222, 32, 52) },
			999,
			{
				Size = UDim2.fromScale(1, 1),
			}
		)
		Theme.icon(red.face, "brawler", 10).Size = UDim2.fromScale(0.56, 0.56)
		hit.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				Hud.onAttack(true)
			end
		end)
		hit.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				Hud.onAttack(false)
			end
		end)
	end

	carryBar = Theme.plate(gui, Theme.Pair.Gold, 999, {
		Name = "Carry",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(320, 60),
		Visible = false,
	}).frame
	Theme.fits(carryBar)
	Theme.label(carryBar.Face, "Hands full!", 20, {
		Position = UDim2.fromOffset(24, 4),
		Size = UDim2.new(1, -120, 0, 24),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	Theme.label(carryBar.Face, "Charge: your clones cover you", 13, {
		Position = UDim2.fromOffset(24, 28),
		Size = UDim2.new(1, -120, 0, 16),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local _, drop = Theme.candy(carryBar, Theme.Pair.Red, 999, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -54, 0.5, -2),
		Size = UDim2.fromOffset(90, 46),
	}, function()
		act:FireServer("Drop")
	end)
	Theme.label(drop.face, "Drop", 18)

	-- the pill and the ribbon are as wide as what they say
	local big, bar = 60, 46 -- the coin and its pill
	local function fitText()
		local wide = Theme.width(coins) + big * 0.62 + 24
		purse.Size = UDim2.fromOffset(big * 0.45 + wide, big + 10)
		coin.Size = UDim2.fromOffset(big, big)
		coin.Position = UDim2.fromOffset(big / 2, big / 2)
		pill.frame.Position = UDim2.fromOffset(big * 0.45, (big - bar) / 2 - 5)
		pill.frame.Size = UDim2.fromOffset(wide, bar)
		coins.Position = UDim2.fromOffset(big * 0.62, 0)
		local tall = math.floor(big * 0.42)
		tag.frame.Size = UDim2.fromOffset(Theme.width(income) + 24, tall)
		tag.frame.Position = UDim2.fromOffset(big * 0.9, big / 2 + bar / 2 - 11)
		fitRibbon()
		local star = ribbon.Size.Y.Offset * 0.72
		card.Size = UDim2.fromOffset(ribbon.Size.X.Offset, ribbon.Size.Y.Offset + star * 0.72)
		for level, step in steps do
			step.Size = UDim2.fromOffset(star, star)
			step.Position = UDim2.new(
				0.5,
				(level - (#steps + 1) / 2) * star * 0.98,
				0,
				ribbon.Size.Y.Offset + star * 0.2
			)
		end
	end
	for _, label in { coins, income, goal } do
		label:GetPropertyChangedSignal("Text"):Connect(fitText)
	end

	Theme.onScreen(function(_, compact)
		edge = if compact then 8 else 16
		big, bar = if compact then 46 else 60, if compact then 36 else 46
		purse.Position = UDim2.fromOffset(16, edge)
		coins.TextSize = if compact then 21 else 28
		income.TextSize = if compact then 11 else 14
		railList.FillDirection = if compact
			then Enum.FillDirection.Horizontal
			else Enum.FillDirection.Vertical
		for _, slot in slots do
			slot.Size = UDim2.fromOffset(if compact then 50 else 68, if compact then 50 else 68)
		end
		pressArmy.AnchorPoint = if compact then Vector2.new(0, 0) else Vector2.new(0, 0.5)
		pressArmy.Position = if compact then UDim2.new(0, 0, 1, 6) else UDim2.new(1, 10, 0.5, 0)
		top.Position = UDim2.new(0.5, 0, 0, edge)
		ribbon.Size = UDim2.fromOffset(10, if compact then 34 else 42)
		fitText()
		for _, order in orders do
			order.slot.Size = if compact then UDim2.fromOffset(52, 52) else UDim2.fromOffset(74, 74)
		end
		if not touch then
			bottom.Position = UDim2.new(0, 16, 1, -22)
		end
		carryBar.Position = if touch
			then UDim2.new(0.5, if compact then -20 else 0, 1, -12) -- clear of the hit button
			else UDim2.new(0.5, 0, 1, -16) -- the health bar is over it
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
	-- an open window has the screen to itself; coins and the window buttons stay
	local covered = false
	showGoal = function() -- no words, no card: the player is on their own now
		card.Visible = not covered and goal.Text ~= ""
	end
	Theme.onWindow = function(on)
		covered = on
		showGoal()
		bottom.Visible, rail.Visible = not on, not on
		top.Position = if on then UDim2.new(0.5, 0, 1, -64) else UDim2.new(0.5, 0, 0, edge)
		Battle.show(not on and not (state and state.carrying), not on)
		if hit then
			hit.Visible = not on
		end
	end
end

-- During a finishing move only its name is on the screen.
function Hud.film(on: boolean)
	gui.Enabled = not on
end

-- The name of a finishing move: its icon on a tile in its own colour, then the words.
function Hud.shout(words: string, color: Color3, icon: string)
	local screen = new("ScreenGui", Players.LocalPlayer:WaitForChild("PlayerGui"), {
		Name = "Shout",
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		DisplayOrder = 20,
	})
	local tall = math.clamp(workspace.CurrentCamera.ViewportSize.Y * 0.11, 44, 96)
	local row = new("Frame", screen, {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.94),
	})
	local pair =
		{ color:Lerp(Color3.new(1, 1, 1), 0.2), color:Lerp(Color3.new(0.3, 0.1, 0.5), 0.35) }
	local tile = Theme.plate(row, pair, tall * 0.26, {
		Size = UDim2.fromOffset(tall, tall),
		Rotation = -6,
	})
	Theme.icon(tile.face, icon, tall * 0.66)
	local label = Theme.label(row, words, tall * 0.92, {
		TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.25),
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(tall * 1.2, 0),
	})
	label:FindFirstChildOfClass("UIStroke").Thickness = math.max(3, tall * 0.06)
	row.Size = UDim2.fromOffset(tall * 1.2 + Theme.width(label), tall)
	local scale = new("UIScale", row, { Scale = 2.2 })
	TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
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
	PathWindow.start()
	if Config.isTester(Players.LocalPlayer) then
		TestMenu.start()
	end
end

function Hud.toggleSound()
	soundWindow.toggle()
end

function Hud.toggle()
	if state and state.hint then
		chosen = state.hint
	end
	armyWindow.toggle()
	drawArmy()
end

return Hud
