--!strict
-- The look of the screens, a cartoon toy box. No window has a box round it: its pieces float over
-- the blurred game, each in the shape of what it is (a gift, medals, a clipboard, ribbons, pills).
-- Every piece is made the same way: an outline in a dark shade of its own colour, a bright two-colour
-- face, a thin light rim and a darker lip below. Arcs are concentric: an inner corner is the outer one minus the gap (Theme.plate).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Sounds = require(script.Parent.Sounds)

local Theme = {}

Theme.Color = {
	Panel = Color3.fromRGB(20, 22, 30),
	Row = Color3.fromRGB(30, 33, 44),
	Raised = Color3.fromRGB(44, 47, 62), -- quiet buttons
	Empty = Color3.fromRGB(72, 77, 98), -- a goal piece not reached yet
	Deep = Color3.fromRGB(13, 14, 20), -- slider tracks and switches
	Text = Color3.fromRGB(236, 238, 240),
	Muted = Color3.fromRGB(176, 182, 192),
	Ink = Color3.fromRGB(24, 24, 26), -- on yellow
	Accent = Color3.fromRGB(245, 196, 40),
	Coin = Color3.fromRGB(255, 210, 62),
	Good = Color3.fromRGB(88, 200, 110),
	Chosen = Color3.fromRGB(44, 92, 196),
	Danger = Color3.fromRGB(232, 50, 63),
	Outline = Color3.fromRGB(12, 10, 24),
}
Theme.Cream = Color3.fromRGB(255, 241, 205) -- the number of coins
Theme.Line = 3 -- the dark outline of every piece
Theme.Lip = 5

export type Pair = { Color3 }
local rgb = Color3.fromRGB
Theme.Pair = {
	Cyan = { rgb(94, 224, 255), rgb(45, 125, 255) },
	Green = { rgb(125, 240, 142), rgb(31, 174, 90) },
	Gold = { rgb(255, 210, 62), rgb(255, 138, 31) },
	Ice = { rgb(200, 244, 255), rgb(84, 172, 226) },
	Red = { rgb(255, 150, 90), rgb(214, 48, 42) },
	Violet = { rgb(208, 139, 255), rgb(122, 77, 255) },
	Grey = { rgb(150, 154, 172), rgb(98, 102, 124) },
	Slate = { rgb(92, 106, 158), rgb(58, 66, 112) }, -- not chosen, or not enough coins
	Blue = { rgb(96, 150, 255), rgb(62, 80, 222) },
	Paper = { rgb(255, 250, 232), rgb(250, 236, 204) },
	Wood = { rgb(206, 140, 84), rgb(158, 96, 52) },
}

Theme.Heavy = Enum.Font.FredokaOne
Theme.Body = Enum.Font.GothamMedium

function Theme.new(class: string, parent: Instance?, props: { [string]: any }): any
	local made = Instance.new(class)
	if made:IsA("GuiObject") then
		made.BorderSizePixel = 0
	end
	for key, value in props do
		(made :: any)[key] = value
	end
	made.Parent = parent
	return made
end
local new = Theme.new

function Theme.round(on: Instance, pixels: number)
	new("UICorner", on, { CornerRadius = UDim.new(0, pixels) })
end

function Theme.gradient(on: Instance, pair: Pair, rotation: number): UIGradient
	return new(
		"UIGradient",
		on,
		{ Color = ColorSequence.new(pair[1], pair[2]), Rotation = rotation }
	)
end

-- The outline of a piece in this colour: plum round pink, dark brown round gold.
function Theme.edge(color: Color3): Color3
	return color:Lerp(Theme.Color.Outline, 0.7)
end

export type Plate = { frame: any, face: any, tint: (Pair) -> (), corner: (number) -> () }

-- One piece of the screen, with everything on it parented to `face`. `radius` is the outer corner;
-- 999 makes a pill or a circle.
function Theme.plate(parent: Instance?, pair: Pair, radius: number, props: { [string]: any }): Plate
	local line, lipSize = Theme.Line, Theme.Lip
	local frame = new("Frame", nil, { BackgroundColor3 = Theme.Color.Outline })
	for key, value in props do
		frame[key] = value
	end
	local lip = new("Frame", frame, {
		Name = "Lip",
		Position = UDim2.fromOffset(line, line),
		Size = UDim2.new(1, -line * 2, 1, -line * 2),
	})
	local face = new("Frame", frame, {
		Name = "Face",
		BackgroundColor3 = Color3.new(1, 1, 1),
		Position = UDim2.fromOffset(line, line),
		Size = UDim2.new(1, -line * 2, 1, -line * 2 - lipSize),
	})
	local colors = Theme.gradient(face, pair, 90)
	new(
		"UIStroke",
		new("Frame", face, { -- the light rim
			Name = "Rim",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
		}),
		{
			Color = Color3.new(1, 1, 1),
			Transparency = 0.55,
			Thickness = 2,
			BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		}
	)
	local corners = {}
	for index, each in { frame, lip, face, face.Rim } do
		corners[index] = new("UICorner", each, {})
	end
	local plate = {} :: Plate
	plate.frame, plate.face = frame, face
	plate.tint = function(now)
		colors.Color = ColorSequence.new(now[1], now[2])
		lip.BackgroundColor3 = now[2]:Lerp(Theme.Color.Outline, 0.38)
		frame.BackgroundColor3 = Theme.edge(now[2])
	end
	plate.corner = function(size)
		for index, each in corners do
			each.CornerRadius = UDim.new(0, if index == 1 then size else math.max(size - line, 0))
		end
	end
	plate.tint(pair)
	plate.corner(radius)
	frame.Parent = parent
	return plate
end

-- One line of text at a fixed size.
function Theme.text(parent: Instance?, value: string, size: number, props: { [string]: any }): any
	local made = new("TextLabel", parent, {
		Text = value,
		TextSize = size,
		Font = Theme.Heavy,
		TextColor3 = Theme.Color.Text,
		BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, 0, 0, size + 2),
	})
	for key, prop in props do
		made[key] = prop
	end
	return made
end

-- How wide a one-line label's words are, before any UIScale.
function Theme.width(label: TextLabel): number
	return TextService:GetTextSize(label.Text, label.TextSize, label.Font, Vector2.one * 9999).X
end

-- Text straight on the world needs an outline to stay readable.
function Theme.outline(on: Instance, thickness: number)
	new("UIStroke", on, { Color = Theme.Color.Outline, Thickness = thickness })
end

-- One white sheet, drawn by art/ui/icon-sheet.js: 8 cells a row, in this order.
local ICON_SHEET = "rbxassetid://110026690198550"
local CELL = 128
local ICONS = {
	"coins",
	"army",
	"charge",
	"follow",
	"retreat",
	"brawler",
	"archer",
	"tank",
	"work",
	"locked",
	"speaker",
	"close",
	"slash",
	"slashes",
	"slam",
	"fist",
	"meteor",
	"swirl",
	"dash",
	"crown",
	"box",
	"bubbles",
	"candy",
	"drum",
	"eclipse",
	"wave",
	"flask",
	"star",
	"heart",
}

function Theme.setIcon(image: ImageLabel, name: string)
	local index = (table.find(ICONS, name) :: number) - 1
	image.ImageRectOffset = Vector2.new(index % 8, index // 8) * CELL
end

-- Centred on its position.
function Theme.icon(parent: Instance?, name: string, size: number, color: Color3?): any
	local image = new("ImageLabel", parent, {
		Name = "Icon",
		Image = ICON_SHEET,
		ImageRectSize = Vector2.one * CELL,
		ImageColor3 = color or Color3.new(1, 1, 1),
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
	})
	Theme.setIcon(image, name)
	return image
end

-- Coloured shapes, drawn by art/ui/shapes.js. Centred on its position.
local SHAPES = { "bow", "coin", "tail", "clip", "glow", "pointer", "star" }

function Theme.shape(parent: Instance?, name: string, size: number, color: Color3?): any
	local index = (table.find(SHAPES, name) :: number) - 1
	return new("ImageLabel", parent, {
		Name = name,
		Image = "rbxassetid://77968778886626",
		ImageRectSize = Vector2.one * 256,
		ImageRectOffset = Vector2.new(index % 4, index // 4) * 256,
		ImageColor3 = color or Color3.new(1, 1, 1),
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
	})
end

-- A ribbon with its two tails folded behind it. Its frame is as wide as its words; `fit` measures
-- them again.
function Theme.ribbon(
	parent: Instance?,
	words: string,
	pair: Pair,
	height: number
): (any, any, () -> ())
	local frame = new("Frame", parent, { Name = "Ribbon", BackgroundTransparency = 1 })
	local tails = {}
	for side = 0, 1 do
		tails[side] = Theme.shape(frame, "tail", 10, pair[2]:Lerp(Theme.Color.Outline, 0.25))
		tails[side].Rotation = side * 180
		tails[side].ZIndex = 0
	end
	local band = Theme.plate(frame, pair, 10, { Size = UDim2.fromScale(1, 1) })
	local label = Theme.text(band.face, words, 24, {
		Name = "Words",
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	Theme.outline(label, 2)
	local function fit()
		local tall = if frame.Size.Y.Offset > 0 then frame.Size.Y.Offset else height
		label.TextSize = math.floor(tall * 0.52)
		frame.Size = UDim2.fromOffset(Theme.width(label) + tall, tall)
		for side, tail in tails do
			tail.Size = UDim2.fromOffset(tall, tall)
			tail.Position = UDim2.new(side, (side * 2 - 1) * tall * 0.2, 0.5, tall * 0.18)
		end
	end
	fit()
	return frame, label, fit
end

-- The colour of a CanvasGroup: a gradient on the group itself would tint everything inside it too.
function Theme.backdrop(group: Instance, pair: Pair, rotation: number): UIGradient
	local back = new("Frame", group, {
		Name = "Backdrop",
		BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 0,
	})
	return Theme.gradient(back, pair, rotation)
end

-- White patterns to lay over a colour, drawn by art/ui/patterns.py. The picture is larger than its
-- parent, so it can turn or slide without showing an edge; a CanvasGroup cuts it off.
local PATTERN_SHEET = "rbxassetid://119680193114196"
local PATTERNS = { "burst", "stripes", "dots", "hatch" }

function Theme.setPattern(image: ImageLabel, name: string)
	local index = (table.find(PATTERNS, name) :: number) - 1
	image.ImageRectOffset = Vector2.new(index % 2, index // 2) * 512
end

function Theme.pattern(parent: Instance, name: string, see: number): any
	local image = new("ImageLabel", parent, {
		Name = "Pattern",
		Image = PATTERN_SHEET,
		ImageRectSize = Vector2.one * 512,
		ImageTransparency = see,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(2.2, 2.2),
		SizeConstraint = Enum.SizeConstraint.RelativeXX,
	})
	Theme.setPattern(image, name)
	return image
end

-- A press squishes the button and lets it spring back. Anchor it at its middle where it can be.
function Theme.button(
	parent: Instance?,
	color: Color3,
	props: { [string]: any },
	run: () -> ()
): any
	local made = new("TextButton", parent, {
		Text = "",
		BackgroundColor3 = color,
		AutoButtonColor = true,
	})
	for key, value in props do
		made[key] = value
	end
	Theme.round(made, 10)
	local scale = new("UIScale", made, {})
	local function to(size: number, seconds: number, style: Enum.EasingStyle)
		if not GuiService.ReducedMotionEnabled then
			TweenService:Create(scale, TweenInfo.new(seconds, style), { Scale = size }):Play()
		end
	end
	made.MouseButton1Down:Connect(function()
		to(0.9, 0.06, Enum.EasingStyle.Quad)
	end)
	for _, over in { made.MouseButton1Up, made.MouseLeave } do
		over:Connect(function()
			to(1, 0.22, Enum.EasingStyle.Back)
		end)
	end
	made.Activated:Connect(function()
		if not made:GetAttribute("Quiet") then
			Sounds.play("Click")
		end
		run()
	end)
	return made
end

-- A button in the shape and colours of a plate. Put what it shows on the plate's face.
function Theme.candy(
	parent: Instance?,
	pair: Pair,
	radius: number,
	props: { [string]: any },
	run: () -> ()
): (any, Plate)
	local made = Theme.button(parent, Theme.Color.Outline, props, run)
	made.BackgroundTransparency = 1
	made:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0, radius)
	return made, Theme.plate(made, pair, radius, { Size = UDim2.fromScale(1, 1) })
end

-- Outlined words in the middle of a plate.
function Theme.label(parent: Instance, value: string, size: number, props: { [string]: any }?): any
	local made = Theme.text(parent, value, size, {
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
	})
	for key, prop in props or {} do
		made[key] = prop
	end
	Theme.outline(made, if size > 20 then 2.5 else 2)
	return made
end

-- A HUD button for a list: an icon with a short word under it. Returns the button, the slot it sits
-- in, which has the size and place, so a press never moves the neighbours, and its plate.
function Theme.hudButton(
	parent: Instance?,
	icon: string,
	word: string,
	order: number,
	pair: Pair,
	run: () -> ()
): (any, any, Plate)
	local slot = new("Frame", parent, { BackgroundTransparency = 1, LayoutOrder = order })
	local made, plate = Theme.candy(slot, pair, 16, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
	}, run)
	Theme.icon(plate.face, icon, 10).Position = UDim2.fromScale(0.5, 0.4)
	plate.face.Icon.Size = UDim2.fromScale(0.68, 0.68)
	plate.face.Icon.SizeConstraint = Enum.SizeConstraint.RelativeYY
	Theme.label(plate.face, word, 13, {
		Name = "Word",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, -6, 1, -1),
		Size = UDim2.new(1, 12, 0, 15),
	})
	return made, slot, plate
end

-- Screen size -----------------------------------------------------------------------------

-- Runs now and whenever the screen changes. `scale` grows a layout drawn for a small screen;
-- `compact` is a phone held sideways, which has its own arrangement.
function Theme.onScreen(apply: (scale: number, compact: boolean, view: Vector2) -> ())
	local camera = workspace.CurrentCamera
	local function run()
		local view = camera.ViewportSize
		apply(math.clamp(math.min(view.Y / 620, view.X / 1000), 1, 1.6), view.Y < 500, view)
	end
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(run)
	run()
end

function Theme.fits(on: GuiObject)
	local size = new("UIScale", on, { Name = "ScreenScale" })
	Theme.onScreen(function(scale)
		size.Scale = scale
	end)
end

-- Windows ---------------------------------------------------------------------------------

export type Window = { panel: any, body: any, toggle: (boolean?) -> (), shown: () -> boolean }
local TOP = 52 -- the title ribbon
local open: Window? = nil
Theme.onWindow = function(_open: boolean) end

function Theme.anyOpen(): boolean
	return open ~= nil
end

local blur = new("BlurEffect", game:GetService("Lighting"), { Name = "WindowBlur", Size = 0 })

-- A window: a title ribbon and a clear space for its pieces over the blurred game. Only one is open at a time. It is `width` by
-- `height` where the screen has room, and smaller where it has not. `first` names the button a
-- gamepad starts on.
function Theme.window(
	name: string,
	title: string,
	pair: Pair,
	width: number,
	height: number,
	first: string?
): Window
	local gui = new("ScreenGui", Players.LocalPlayer:WaitForChild("PlayerGui"), {
		Name = name,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 10,
		Enabled = false,
	})
	local shade = new("TextButton", gui, {
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		BackgroundColor3 = Color3.fromRGB(24, 20, 66),
		BackgroundTransparency = 0.55,
		Position = UDim2.fromOffset(0, -100), -- the bar at the top is shaded too
		Size = UDim2.new(1, 0, 1, 200),
	})
	local panel = new("Frame", gui, {
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		Active = true,
		SelectionGroup = true,
	})
	for _, side in { "Up", "Down", "Left", "Right" } do
		panel["SelectionBehavior" .. side] = Enum.SelectionBehavior.Stop
	end
	local ribbon = Theme.ribbon(panel, title, pair, 44)
	ribbon.AnchorPoint = Vector2.new(0.5, 0)
	ribbon.Position = UDim2.fromScale(0.5, 0)
	ribbon.ZIndex = 3
	local body = new("Frame", panel, {
		Name = "Body",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, TOP),
		Size = UDim2.new(1, 0, 1, -TOP),
	})
	local grow = new("UIScale", panel, {})
	local full = 1
	Theme.onScreen(function(_, _, view)
		-- a window has the screen to itself, so it may grow more than the buttons do
		local scale = math.clamp(math.min(view.Y / 540, view.X / 800), 1, 2.4)
		full = scale
		grow.Scale = scale
		panel.Size = UDim2.fromOffset(
			math.min(width, view.X / scale - 48),
			math.min(height, (view.Y - GuiService:GetGuiInset().Y) / scale - 14)
		)
	end)

	local window = {} :: Window
	window.panel, window.body = panel, body
	window.shown = function()
		return gui.Enabled
	end
	window.toggle = function(on: boolean?)
		local show = if on == nil then not gui.Enabled else on
		if show == gui.Enabled then
			return
		end
		if show and open then
			open.toggle(false)
		end
		gui.Enabled = show
		if show then
			Sounds.play("Window")
		end
		open = if show then window else nil
		Theme.onWindow(show)
		TweenService:Create(blur, TweenInfo.new(0.2), { Size = if show then 16 else 0 }):Play()
		if show and not GuiService.ReducedMotionEnabled then
			grow.Scale = full * 0.9
			local info = TweenInfo.new(0.16, Enum.EasingStyle.Back)
			TweenService:Create(grow, info, { Scale = full }):Play()
		end
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = if show and first
				then panel:FindFirstChild(first, true)
				else nil
		end
	end
	shade.Activated:Connect(function()
		window.toggle(false)
	end)
	local close, plate = Theme.candy(panel, { rgb(255, 110, 110), rgb(222, 36, 52) }, 999, {
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(46, 46),
		ZIndex = 4,
	}, function()
		window.toggle(false)
	end)
	close.Modal = false
	Theme.icon(plate.face, "close", 20)
	return window
end

return Theme
