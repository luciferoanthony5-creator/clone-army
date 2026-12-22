--!strict
-- Coins, the goal card, army orders, the army panel and messages. Everything is drawn from the
-- State the server sends; buttons only send requests.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Wire = require(ReplicatedStorage.Shared.Wire)

local Hud = {}
Hud.onAttack = function() end
Hud.onOrder = function(_order: string) end

local PANEL = Color3.fromRGB(28, 32, 48)
local ROW = Color3.fromRGB(44, 50, 72)
local BLUE = Color3.fromRGB(60, 150, 255)
local GREEN = Color3.fromRGB(60, 200, 95)
local RED = Color3.fromRGB(235, 70, 75)
local YELLOW = Color3.fromRGB(255, 205, 60)
local GREY = Color3.fromRGB(96, 104, 128)
local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromRGB(18, 20, 30)

local act = Wire.get("Act")
local gui: ScreenGui
local state: any = nil

local function new(class: string, parent: Instance?, props: any): any
	local made = Instance.new(class)
	for key, value in props do
		(made :: any)[key] = value
	end
	made.Parent = parent
	return made
end

local function round(on: Instance, pixels: number, edge: Color3?)
	new("UICorner", on, { CornerRadius = UDim.new(0, pixels) })
	if edge then
		new(
			"UIStroke",
			on,
			{ Color = edge, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }
		)
	end
end

local function text(class: string, parent: Instance, value: string, props: any): any
	local made = new(class, parent, {
		Text = value,
		Font = Enum.Font.FredokaOne,
		TextColor3 = WHITE,
		TextScaled = true,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	})
	for key, prop in props do
		made[key] = prop
	end
	new("UIStroke", made, { Color = INK, Thickness = 2 })
	return made
end

local function button(
	parent: Instance,
	value: string,
	color: Color3,
	props: any,
	run: () -> ()
): TextButton
	local made = text(
		"TextButton",
		parent,
		value,
		{ BackgroundColor3 = color, BackgroundTransparency = 0, AutoButtonColor = true }
	)
	for key, prop in props do
		made[key] = prop
	end
	round(made, 12, INK)
	new("UIPadding", made, {
		PaddingTop = UDim.new(0.12, 0),
		PaddingBottom = UDim.new(0.12, 0),
		PaddingLeft = UDim.new(0.06, 0),
		PaddingRight = UDim.new(0.06, 0),
	})
	made.Activated:Connect(run)
	return made
end

local coins, income, goal, squad, panel, list, buys: any
local orders: { [string]: TextButton } = {}
local carryBar: any
local messages: any
local shown = 0

local function paintOrders(order: string)
	for name, each in orders do
		each.BackgroundColor3 = if name == order then GREEN else BLUE
	end
end

local function drawPanel()
	if not state or not panel.Visible then
		return
	end
	for _, each in list:GetChildren() do
		if each:IsA("Frame") then
			each:Destroy()
		end
	end
	local army, work = 0, 0
	for index, clone in state.clones do
		if clone.job == "army" then
			army += 1
		else
			work += 1
		end
		local row = new("Frame", list, {
			Size = UDim2.new(1, -12, 0, 46),
			BackgroundColor3 = ROW,
			LayoutOrder = (if clone.job == "army" then 0 else 1000) + index,
		})
		round(row, 10)
		local mutation = (Config.Mutations :: any)[clone.mut]
		local name = if clone.mut == "Normal"
			then clone.kind
			else `{clone.mut} {clone.kind}  x{mutation.mult}`
		if clone.down then
			name ..= `  (back in {clone.down}s)`
		end
		text("TextLabel", row, name, {
			Size = UDim2.fromScale(0.48, 0.6),
			Position = UDim2.fromScale(0.03, 0.2),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = mutation.color,
		})
		local fights = clone.job == "army"
		button(
			row,
			if fights then "Fighting" else "Working",
			if fights then RED else GREEN,
			{ Size = UDim2.fromScale(0.25, 0.8), Position = UDim2.fromScale(0.52, 0.1) },
			function()
				act:FireServer("Job", clone.id, if fights then "work" else "army")
			end
		)
		-- the first press asks, the second sells
		local armed = false
		local sell: TextButton
		sell = button(
			row,
			`Sell {clone.sell}`,
			GREY,
			{ Size = UDim2.fromScale(0.19, 0.8), Position = UDim2.fromScale(0.79, 0.1) },
			function()
				if armed then
					act:FireServer("Sell", clone.id)
				else
					armed = true
					sell.Text = "Sure?"
					sell.BackgroundColor3 = RED
				end
			end
		)
	end
	squad.Text = `Fighting {army}/{state.army}     Working {work}/{state.work}`
	for kind, each in buys do
		local price = state.prices[kind]
		each.Text = if price < 0
			then `{kind}: beat level {(Config.Kinds :: any)[kind].unlock}`
			else `{kind}  {price}`
		each.BackgroundColor3 = if price >= 0 and state.coins >= price then GREEN else GREY
	end
end

function Hud.say(value: string, color: Color3?, seconds: number?)
	shown += 1
	local label = text(
		"TextLabel",
		messages,
		value,
		{ Size = UDim2.new(1, 0, 0, 34), TextColor3 = color or WHITE, LayoutOrder = shown }
	)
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
	text("TextLabel", holder, title, { Size = UDim2.fromScale(1, 0.62), TextColor3 = color })
	text(
		"TextLabel",
		holder,
		line,
		{ Size = UDim2.fromScale(1, 0.32), Position = UDim2.fromScale(0, 0.66) }
	)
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
	text("TextLabel", board, value, { Size = UDim2.fromScale(1, 1), TextColor3 = color })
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
	income.Text = `+{now.income} a second`
	goal.Text = now.goalText
	carryBar.Visible = now.carrying
	paintOrders(now.order)
	if before and now.coins > before.coins + 5 then
		coins.TextColor3 = WHITE
		TweenService:Create(coins, TweenInfo.new(0.4), { TextColor3 = YELLOW }):Play()
	end
	drawPanel()
end

function Hud.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = new(
		"ScreenGui",
		playerGui,
		{ Name = "Hud", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }
	)
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

	local purse = new("Frame", gui, {
		Size = UDim2.fromOffset(190, 64),
		Position = UDim2.new(0, 12, 0.36, 0),
		BackgroundColor3 = PANEL,
	})
	round(purse, 14, INK)
	local coin = new("Frame", purse, {
		Size = UDim2.fromOffset(38, 38),
		Position = UDim2.fromOffset(10, 13),
		BackgroundColor3 = YELLOW,
	})
	round(coin, 19, Color3.fromRGB(200, 140, 20))
	coins = text("TextLabel", purse, "0", {
		Size = UDim2.new(1, -66, 0, 34),
		Position = UDim2.fromOffset(58, 4),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = YELLOW,
	})
	income = text("TextLabel", purse, "", {
		Size = UDim2.new(1, -66, 0, 18),
		Position = UDim2.fromOffset(58, 40),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	button(
		gui,
		if touch then "ARMY" else "ARMY [F]",
		BLUE,
		{ Size = UDim2.fromOffset(190, 46), Position = UDim2.new(0, 12, 0.36, 74) },
		function()
			Hud.toggle()
		end
	)

	local card = new("Frame", gui, {
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.new(0.4, 0, 0, 46),
		Position = UDim2.new(0.5, 0, 0, 8),
		BackgroundColor3 = PANEL,
	})
	new(
		"UISizeConstraint",
		card,
		{ MaxSize = Vector2.new(460, 46), MinSize = Vector2.new(250, 40) }
	)
	round(card, 14, YELLOW)
	goal = text(
		"TextLabel",
		card,
		"",
		{ Size = UDim2.new(1, -24, 0.64, 0), Position = UDim2.new(0, 12, 0.18, 0) }
	)

	messages = new("Frame", gui, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 64),
		Size = UDim2.new(0.6, 0, 0, 110),
		BackgroundTransparency = 1,
	})
	new("UIListLayout", messages, { SortOrder = Enum.SortOrder.LayoutOrder })

	-- orders: bottom middle on a computer, above the jump button on a phone
	local bar = new("Frame", gui, {
		AnchorPoint = if touch then Vector2.new(1, 1) else Vector2.new(0.5, 1),
		Position = if touch then UDim2.new(1, -16, 1, -190) else UDim2.new(0.5, 0, 1, -14),
		Size = if touch then UDim2.fromOffset(330, 52) else UDim2.fromOffset(480, 54),
		BackgroundTransparency = 1,
	})
	new("UIListLayout", bar, {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
	for index, order in
		{ { "follow", "FOLLOW", "1" }, { "charge", "CHARGE!", "2" }, { "retreat", "RETREAT", "3" } }
	do
		orders[order[1]] = button(
			bar,
			if touch then order[2] else `{order[2]} [{order[3]}]`,
			BLUE,
			{ Size = UDim2.new(1 / 3, -6, 1, 0), LayoutOrder = index },
			function()
				Hud.onOrder(order[1])
			end
		)
	end
	if touch then
		local hit = button(gui, "HIT", RED, {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -120, 1, -84),
			Size = UDim2.fromOffset(92, 92),
		}, function() end)
		hit.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				Hud.onAttack()
			end
		end)
	end

	carryBar = new("Frame", gui, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, if touch then -20 else -78),
		Size = UDim2.fromOffset(380, 46),
		BackgroundTransparency = 1,
		Visible = false,
	})
	text(
		"TextLabel",
		carryBar,
		"Hands full! Your clones cover you",
		{ Size = UDim2.fromScale(0.68, 1), TextColor3 = YELLOW }
	)
	button(
		carryBar,
		"Drop",
		GREY,
		{ Size = UDim2.fromScale(0.28, 1), Position = UDim2.fromScale(0.72, 0) },
		function()
			act:FireServer("Drop")
		end
	)

	panel = new("Frame", gui, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.62, 0.74),
		BackgroundColor3 = PANEL,
		Visible = false,
		ZIndex = 5,
	})
	new(
		"UISizeConstraint",
		panel,
		{ MaxSize = Vector2.new(620, 520), MinSize = Vector2.new(420, 270) }
	)
	round(panel, 18, BLUE)
	text("TextLabel", panel, "YOUR ARMY", {
		Size = UDim2.new(0.6, 0, 0, 32),
		Position = UDim2.fromOffset(18, 10),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	button(
		panel,
		"X",
		RED,
		{ Size = UDim2.fromOffset(42, 38), Position = UDim2.new(1, -52, 0, 8) },
		function()
			Hud.toggle()
		end
	)
	squad = text("TextLabel", panel, "", {
		Size = UDim2.new(1, -36, 0, 22),
		Position = UDim2.fromOffset(18, 46),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = YELLOW,
	})
	list = new("ScrollingFrame", panel, {
		Size = UDim2.new(1, -28, 1, -140),
		Position = UDim2.fromOffset(14, 76),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollBarThickness = 8,
	})
	new("UIListLayout", list, { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })
	buys = {}
	for kind, info in Config.Kinds :: any do
		buys[kind] = button(panel, kind, GREEN, {
			Size = UDim2.new(1 / 3, -16, 0, 46),
			Position = UDim2.new((info.order - 1) / 3, 10, 1, -56),
		}, function()
			act:FireServer("Clone", kind)
		end)
	end
end

function Hud.toggle()
	panel.Visible = not panel.Visible
	drawPanel()
	if panel.Visible and UserInputService.GamepadEnabled then
		GuiService:Select(panel)
	end
end

return Hud
