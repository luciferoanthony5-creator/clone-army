--!strict
-- The shop: every weapon on a shelf, turning, with what it does and its price, and the upgrades on a second
-- shelf. A weapon is put in the shop by the camp that unlocks it (shared/Journey.luau).
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Gear = require(ReplicatedStorage.Shared.Gear)
local Journey = require(ReplicatedStorage.Shared.Journey)
local Powers = require(ReplicatedStorage.Shared.Powers)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Wire = require(ReplicatedStorage.Shared.Wire)
local Theme = require(script.Parent.Theme)

local ShopWindow = {}

local new = Theme.new
local Color = Theme.Color
local WHITE = Color3.new(1, 1, 1)
local MID = Vector2.new(0.5, 0.5)
local act = Wire.get("Act")
local LEFT = { TextXAlignment = Enum.TextXAlignment.Left }

local window: Theme.Window
local state: any = nil
local tab = "weapons"
local chosen = "Sword"
local pages: { [string]: any } = {}
local tabs: { [string]: any } = {}
local cards: { [string]: any } = {} -- the weapons
local goods: { [string]: any } = {} -- the upgrades
local detail: any = nil
local purse: any = nil -- the coins, beside the title
local turning: { { body: Model, rest: CFrame } } = {}
local bursts: { any } = {}
local draw: () -> ()

local UPGRADES = { -- in this order, with an icon and a colour
	{ "Sword", "slash", Theme.Pair.Red },
	{ "Health", "heart", { Color3.fromRGB(255, 130, 150), Color3.fromRGB(196, 30, 70) } },
	{ "Training", "brawler", Theme.Pair.Cyan },
	{ "Army", "army", Theme.Pair.Violet },
	{ "Work", "work", Theme.Pair.Gold },
} :: { any }

-- A colour with a moving pattern, cut to the piece it lies on.
local function patterned(face: Instance, pair: Theme.Pair, kind: string): (any, UIGradient)
	local group = new("CanvasGroup", face, {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		ZIndex = 0,
	})
	new("UICorner", group, { CornerRadius = UDim.new(0, 3) })
	local colors = Theme.backdrop(group, pair, 90)
	table.insert(bursts, Theme.pattern(group, kind, 0.86))
	return group, colors
end

-- The weapon itself, standing on a slant. Returns nil for a class without one.
local function model(parent: Instance, name: string): any
	local held = Gear.Styles[name][1]
	local models = ReplicatedStorage:FindFirstChild("PeopleModels")
	if not held or not models then
		return nil
	end
	local id = if held.model == "staff"
		then Config.Staffs.names[#Config.Staffs.names]
		else held.model
	local view = new("ViewportFrame", parent, {
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(170, 170, 180),
		LightColor = Color3.fromRGB(255, 248, 232),
		LightDirection = Vector3.new(-1, -1.4, -1),
	})
	local body = Instance.new("Model")
	for _, each in { id, id .. "_glow" } do
		local source = models:FindFirstChild(each) :: MeshPart?
		if source then
			local part = source:Clone()
			part.Anchored = true
			part.CFrame = CFrame.new(part:GetAttribute("Middle") :: Vector3)
			part.Parent = body
		end
	end
	body.Parent = view
	local box, size = body:GetBoundingBox()
	body.WorldPivot = box
	local rest = CFrame.Angles(0, 0, math.rad(-32))
	body:PivotTo(rest)
	local camera = new("Camera", view, { FieldOfView = 30 })
	camera.CFrame = CFrame.new(0, 0, size.Magnitude * 1.72)
	view.CurrentCamera = camera
	table.insert(turning, { body = body, rest = rest })
	return view
end

local function ring(on: any): any
	local stroke = new("UIStroke", on, {
		Color = Color.Accent,
		Thickness = 4,
		Enabled = false,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
	on:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0, 7)
	return stroke
end

-- A coin, or a lock, with words behind it, centred together.
local function tag(parent: Instance): any
	local frame = new("Frame", parent, { BackgroundTransparency = 1 })
	new("UIListLayout", frame, {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 5),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
	local coin = Theme.shape(frame, "coin", 20)
	local lock = Theme.icon(frame, "locked", 18)
	local words = Theme.label(frame, "", 16, {
		LayoutOrder = 2,
		Size = UDim2.fromOffset(0, 22),
		AutomaticSize = Enum.AutomaticSize.X,
	})
	return {
		frame = frame,
		words = words,
		set = function(text: string, kind: string, color: Color3?)
			words.Text, words.TextColor3 = text, color or WHITE
			coin.Visible, lock.Visible = kind == "coin", kind == "lock"
		end,
	}
end

-- Weapons ------------------------------------------------------------------------------------

local function makeWeapons(page: any)
	local shelf = new("Frame", page, { BackgroundTransparency = 1 })
	for name, style in Powers.Styles do
		local pair = { style.glow:Lerp(WHITE, 0.1), style.glow:Lerp(Theme.Night, 0.45) }
		local press, plate = Theme.candy(shelf, Theme.Pair.Ink, 7, {
			Name = "Shop" .. name,
			AnchorPoint = MID,
		}, function()
			chosen = name
			draw()
		end)
		local _, colors = patterned(plate.face, pair, "burst")
		local view = model(plate.face, name) or Theme.icon(plate.face, style.icon, 90)
		view.AnchorPoint = MID
		local title = Theme.label(plate.face, style.weapon, 18)
		local price = tag(plate.face)
		cards[name] = {
			press = press,
			colors = colors,
			pair = pair,
			view = view,
			price = price,
			edge = ring(press),
		}
		Theme.onScreen(function(_, compact)
			press.Position = UDim2.fromScale((style.order - 0.5) / 5, 0.5)
			press.Size = UDim2.new(1 / 5, -10, 1, -10)
			local size = if compact then 60 else 128
			view.Position = UDim2.new(0.5, 0, 0, size / 2 + (if compact then 4 else 10))
			view.Size = if view:IsA("ViewportFrame")
				then UDim2.fromOffset(size, size)
				else UDim2.fromOffset(size * 0.7, size * 0.7)
			title.Position = UDim2.new(0, 0, 1, if compact then -45 else -62)
			title.Size = UDim2.new(1, 0, 0, 20)
			title.TextSize = if compact then 13 else 17
			price.frame.Position = UDim2.new(0, 0, 1, if compact then -25 else -35)
			price.frame.Size = UDim2.new(1, 0, 0, 22)
			price.words.TextSize = if compact then 12 else 16
		end)
	end

	local plate = Theme.plate(page, Theme.Pair.Ink, 7, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
	})
	local face = plate.face
	detail = {
		name = Theme.label(face, "", 24, LEFT),
		line = Theme.text(face, "", 14, { Font = Theme.Body, TextColor3 = Theme.Cream }),
		stats = {},
		moves = {},
	}
	for index, word in { "Power", "Speed", "Reach" } do
		local label = Theme.label(face, word, 14, LEFT)
		local groove = new("Frame", face, { BackgroundColor3 = Theme.Night })
		local fill = new("Frame", groove, {
			BackgroundColor3 = Theme.Gold,
			Position = UDim2.fromOffset(2, 2),
		})
		detail.stats[index] = { label = label, groove = groove, fill = fill }
	end
	for index = 1, 3 do
		local tile = Theme.plate(face, Theme.Pair.Ink, 5, {})
		detail.moves[index] = {
			tile = tile,
			icon = Theme.icon(tile.face, "slash", 10),
			word = Theme.label(tile.face, "", 13, { TextWrapped = true }),
		}
	end
	local buy, buyPlate = Theme.candy(face, Theme.Pair.Gold, 6, {
		Name = "Buy",
		AnchorPoint = MID,
	}, function()
		if Rules.hasStyle(state, chosen) then
			act:FireServer("Style", chosen)
		else
			act:FireServer("BuyStyle", chosen)
		end
	end)
	detail.buy, detail.plate, detail.price = buy, buyPlate, tag(buyPlate.face)
	detail.price.frame.Size = UDim2.fromScale(1, 1)

	Theme.onScreen(function(_, compact)
		local low = if compact then 122 else 176
		shelf.Size = UDim2.new(1, 0, 1, -low - (if compact then 4 else 8))
		plate.frame.Size = UDim2.new(1, 0, 0, low)
		local pad = if compact then 10 else 18
		local wide = if compact then 176 else 232 -- of the words and the bars
		detail.name.Position = UDim2.fromOffset(pad, if compact then 5 else 12)
		detail.name.Size = UDim2.fromOffset(wide, 26)
		detail.name.TextSize = if compact then 18 else 24
		detail.line.Position = UDim2.fromOffset(pad, if compact then 30 else 42)
		detail.line.Size = UDim2.fromOffset(wide, 16)
		detail.line.TextSize = if compact then 11 else 14
		for index, stat in detail.stats do
			local y = (if compact then 48 else 70) + (index - 1) * (if compact then 21 else 28)
			stat.label.Position = UDim2.fromOffset(pad, y)
			stat.label.Size = UDim2.fromOffset(60, 20)
			stat.label.TextSize = if compact then 12 else 14
			stat.groove.Position = UDim2.fromOffset(pad + 62, y + 4)
			stat.groove.Size = UDim2.fromOffset(wide - 62, 12)
		end
		local right = if compact then 138 else 178 -- of the button
		local from = pad + wide + (if compact then 10 else 18)
		for index, move in detail.moves do
			move.tile.frame.Position = UDim2.new(
				(index - 1) / 3,
				from - (from + right + pad * 1.5) * (index - 1) / 3,
				0,
				if compact then 14 else 28
			)
			move.tile.frame.Size = UDim2.new(
				1 / 3,
				-(from + right + pad * 1.5) / 3 - 6,
				1,
				if compact then -34 else -62
			)
			local size = if compact then 30 else 46
			move.icon.Size = UDim2.fromOffset(size, size)
			move.icon.Position = UDim2.new(0.5, 0, 0, size / 2 + (if compact then 5 else 10))
			move.word.Position = UDim2.fromOffset(2, size + (if compact then 5 else 12))
			move.word.Size = UDim2.new(1, -4, 1, -size - (if compact then 8 else 16))
			move.word.TextSize = if compact then 11 else 14
		end
		buy.Position = UDim2.new(1, -pad - right / 2, 0.5, 0)
		buy.Size = UDim2.fromOffset(right, if compact then 56 else 72)
		detail.price.words.TextSize = if compact then 15 else 20
	end)
end

local function best(of: (any) -> number): number
	local most = 0
	for _, style in Powers.Styles do
		most = math.max(most, of(style))
	end
	return most
end
local STATS: { (any) -> number } = {
	function(style)
		return style.attack.mult
	end,
	function(style)
		return 1 / style.attack.cooldown
	end,
	function(style)
		return style.attack.range
	end,
}

local function drawWeapons()
	for name, card in cards do
		local style = Powers.Styles[name]
		local owned, sold = Rules.hasStyle(state, name), Rules.inShop(state, name)
		card.edge.Enabled = name == chosen
		local pair = if owned or sold then card.pair else Theme.Pair.Grey
		card.colors.Color = ColorSequence.new(pair[1], pair[2])
		if card.view:IsA("ViewportFrame") then -- what is still locked shows as a dark shape
			card.view.ImageColor3 = if owned or sold then WHITE else Color3.fromRGB(40, 36, 44)
		else
			card.view.ImageColor3 = if owned or sold then WHITE else Color3.fromRGB(70, 66, 76)
		end
		if owned then
			local on = state.style == name
			card.price.set(if on then "In use" else "Yours", "", if on then Color.Accent else nil)
		elseif sold then
			local enough = state.coins >= style.price
			card.price.set(
				tostring(style.price),
				"coin",
				if enough then Theme.Cream else Color.Muted
			)
		else
			card.price.set(`Level {Journey.levelOf("class", name)}`, "lock", Color.Muted)
		end
	end
	local style = Powers.Styles[chosen]
	detail.name.Text, detail.line.Text = style.weapon, style.line
	for index, stat in detail.stats do
		local part = STATS[index](style) / best(STATS[index])
		TweenService:Create(stat.fill, TweenInfo.new(0.25, Enum.EasingStyle.Quad), {
			Size = UDim2.new(part, -4, 1, -4),
		}):Play()
	end
	local three = {}
	for _, id in style.moves do
		table.insert(three, Powers.Moves[id])
	end
	for _, ult in Powers.Ults do
		if ult.style == chosen then
			table.insert(three, ult)
		end
	end
	for index, tile in detail.moves do
		Theme.setIcon(tile.icon, if index == 3 then "crown" else three[index].icon)
		tile.word.Text = three[index].name
	end
	local owned = Rules.hasStyle(state, chosen)
	if owned and state.style == chosen then
		detail.plate.tint(Theme.Pair.Slate)
		detail.price.set("In use", "")
	elseif owned then
		detail.plate.tint(Theme.Pair.Green)
		detail.price.set("Use", "")
	elseif not Rules.inShop(state, chosen) then
		local level = Journey.levelOf("class", chosen) :: number
		detail.plate.tint(Theme.Pair.Slate)
		detail.price.set(`Beat level {level}`, "lock")
	else
		local enough = state.coins >= style.price
		detail.plate.tint(if enough then Theme.Pair.Gold else Theme.Pair.Slate)
		detail.price.set(
			if enough then `Buy {style.price}` else `{math.floor(state.coins)}/{style.price}`,
			"coin"
		)
	end
end

-- Upgrades -----------------------------------------------------------------------------------

local function makeUpgrades(page: any)
	for index, each in UPGRADES do
		local name = each[1] :: string
		local slot = new("Frame", page, { BackgroundTransparency = 1 })
		local plate = Theme.plate(slot, Theme.Pair.Ink, 7, { Size = UDim2.fromScale(1, 1) })
		local art = new("Frame", plate.face, { BackgroundTransparency = 1 })
		patterned(art, each[3], if index % 2 == 0 then "stripes" else "burst")
		local icon = Theme.icon(art, each[2], 10)
		icon.Size = UDim2.fromScale(0.72, 0.72)
		icon.SizeConstraint = Enum.SizeConstraint.RelativeYY
		local title = Theme.label(plate.face, (Config.Upgrades :: any)[name].name, 16)
		local level = Theme.text(plate.face, "", 13, {
			Font = Theme.Body,
			TextColor3 = Color.Muted,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		local gives = Theme.label(plate.face, "", 15, { TextColor3 = Theme.Cream })
		local buy, face = Theme.candy(plate.face, Theme.Pair.Gold, 6, {
			Name = "Up" .. name,
			AnchorPoint = MID,
		}, function()
			act:FireServer("Upgrade", name)
		end)
		local price = tag(face.face)
		price.frame.Size = UDim2.fromScale(1, 1)
		goods[name] = { press = slot, level = level, gives = gives, plate = face, price = price }
		Theme.onScreen(function(_, compact)
			slot.Position = UDim2.new((index - 1) / 5, 5, 0.5, if compact then -116 else -160)
			slot.Size = UDim2.new(1 / 5, -10, 0, if compact then 232 else 320)
			local high = if compact then 84 else 128
			art.Position, art.Size = UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, high)
			title.Position, title.Size = UDim2.fromOffset(0, high + 6), UDim2.new(1, 0, 0, 20)
			title.TextSize = if compact then 13 else 16
			level.Position, level.Size =
				UDim2.fromOffset(0, high + (if compact then 25 else 30)), UDim2.new(1, 0, 0, 16)
			level.TextSize = if compact then 11 else 13
			gives.Position, gives.Size =
				UDim2.fromOffset(0, high + (if compact then 43 else 58)), UDim2.new(1, 0, 0, 22)
			gives.TextSize = if compact then 13 else 17
			buy.Position = UDim2.new(0.5, 0, 1, if compact then -28 else -36)
			buy.Size = UDim2.new(1, -16, 0, if compact then 44 else 50)
			price.words.TextSize = if compact then 14 else 18
		end)
	end
end

local function drawUpgrades()
	for name, each in goods do
		local upgrade = (Config.Upgrades :: any)[name]
		local now, price = state.levels[name], state.upgrades[name]
		each.level.Text = `{now} / {upgrade.max}`
		if price < 0 then
			each.gives.Text = Rules.upgradeValue(name, now)
			each.plate.tint(Theme.Pair.Slate)
			each.price.set("Best", "")
		else
			each.gives.Text =
				`{Rules.upgradeValue(name, now)} > {Rules.upgradeValue(name, now + 1)}`
			local enough = state.coins >= price
			each.plate.tint(if enough then Theme.Pair.Gold else Theme.Pair.Slate)
			each.price.set(tostring(price), "coin", if enough then nil else Color.Muted)
		end
	end
end

-- The window ---------------------------------------------------------------------------------

draw = function()
	if not state or not window.shown() then
		return
	end
	purse.set(tostring(state.coins), "coin", Theme.Cream)
	for name, page in pages do
		page.Visible = name == tab
		tabs[name].tint(if name == tab then Theme.Pair.Lit else Theme.Pair.Ink)
	end
	if tab == "weapons" then
		drawWeapons()
	else
		drawUpgrades()
	end
end

-- Something was bought here: its card jumps and gold stars fly out of it.
function ShopWindow.bought(name: string)
	local card = (if cards[name] and tab == "weapons" then cards else goods)[name]
	if not card or not window.shown() or GuiService.ReducedMotionEnabled then
		return
	end
	local scale = card.press:FindFirstChildOfClass("UIScale") or new("UIScale", card.press, {})
	scale.Scale = 1.14
	TweenService:Create(scale, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	for index = 1, 10 do
		local angle = index * math.pi / 5
		local star = Theme.shape(card.press, "star", 26)
		star.ZIndex = 8
		TweenService:Create(star, TweenInfo.new(0.6, Enum.EasingStyle.Quad), {
			Position = UDim2.new(0.5, math.cos(angle) * 120, 0.5, math.sin(angle) * 120),
			Rotation = 220,
			ImageTransparency = 1,
		}):Play()
		task.delay(0.6, star.Destroy, star)
	end
end

function ShopWindow.start()
	window = Theme.window("Shop", "Shop", Theme.Pair.Gold, 790, 470, "ShopSword")
	purse = tag(window.panel)
	purse.frame.AnchorPoint = Vector2.new(1, 0)
	purse.frame.Position = UDim2.new(0.5, -84, 0, 8)
	purse.frame.Size = UDim2.fromOffset(0, 28)
	purse.frame.AutomaticSize = Enum.AutomaticSize.X
	purse.words.TextSize = 22
	for index, each in { { "weapons", "Weapons" }, { "upgrades", "Upgrades" } } do
		local name = each[1]
		local press, plate = Theme.candy(window.panel, Theme.Pair.Ink, 5, {
			Name = "Tab" .. name,
			AnchorPoint = Vector2.new(1, 0),
			ZIndex = 3,
		}, function()
			tab = name
			draw()
		end)
		Theme.label(plate.face, each[2], 15)
		tabs[name] = plate
		Theme.onScreen(function(_, compact)
			local wide = if compact then 92 else 112
			press.Position = UDim2.new(1, -58 - (2 - index) * (wide + 6), 0, 2)
			press.Size = UDim2.fromOffset(wide, if compact then 44 else 40)
		end)
		pages[name] = new("Frame", window.body, {
			Name = each[2],
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Visible = false,
		})
	end
	makeWeapons(pages.weapons)
	makeUpgrades(pages.upgrades)
	RunService.PreRender:Connect(function()
		if not window.shown() or GuiService.ReducedMotionEnabled then
			return
		end
		local now = os.clock()
		for _, each in turning do
			each.body:PivotTo(each.rest * CFrame.Angles(0, now * 0.8, 0))
		end
		for index, image in bursts do
			image.Rotation = now * (if index % 2 == 0 then -14 else 18) % 360
		end
	end)
end

-- `weapon`: opens on this one.
function ShopWindow.open(weapon: string?)
	if weapon then
		tab, chosen = "weapons", weapon
	end
	window.toggle(true)
	draw()
end

function ShopWindow.close()
	window.toggle(false)
end

function ShopWindow.shown(): boolean
	return window.shown()
end

function ShopWindow.toggle()
	window.toggle()
	draw()
end

function ShopWindow.update(now: any)
	state = now
	draw()
end

return ShopWindow
