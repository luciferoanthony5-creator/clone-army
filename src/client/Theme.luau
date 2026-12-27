--!strict
-- The look of the screens: dark panels, white icons, few words. Each window owns a two-colour
-- pair that shows in its slanted title tab, its edge and the HUD button that opens it. Yellow
-- marks the one thing to do next. The pictures the owner picked are options/ui-*.png.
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
	Outline = Color3.fromRGB(10, 10, 16),
}

export type Pair = { Color3 }
local rgb = Color3.fromRGB
Theme.Pair = {
	Cyan = { rgb(94, 224, 255), rgb(45, 125, 255) },
	Green = { rgb(125, 240, 142), rgb(31, 174, 90) },
	Gold = { rgb(255, 210, 62), rgb(255, 138, 31) },
	Ice = { rgb(200, 244, 255), rgb(84, 172, 226) },
	Red = { rgb(255, 150, 90), rgb(214, 48, 42) },
	Violet = { rgb(208, 139, 255), rgb(122, 77, 255) },
	Grey = { rgb(112, 114, 128), rgb(74, 76, 92) },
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

-- The thin two-colour edge of a window and of the button that opens it.
function Theme.edge(on: GuiObject, pair: Pair)
	local stroke = new("UIStroke", on, {
		Color = Color3.new(1, 1, 1),
		Thickness = 2.5,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		BorderStrokePosition = Enum.BorderStrokePosition.Inner,
	})
	Theme.gradient(stroke, pair, 55)
end

function Theme.panel(parent: Instance?, props: { [string]: any }): any
	local made = new(
		"Frame",
		parent,
		{ BackgroundColor3 = Theme.Color.Panel, BackgroundTransparency = 0.09 }
	)
	for key, value in props do
		made[key] = value
	end
	Theme.round(made, 12)
	return made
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
local ICON_SHEET = "rbxassetid://86492329606599"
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
		ImageColor3 = color or Theme.Color.Text,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
	})
	Theme.setIcon(image, name)
	return image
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
		Sounds.play("Click")
		run()
	end)
	return made
end

-- A square HUD button for a list: an icon with a short word under it. Returns the button and
-- the slot it sits in, which has the size and place, so a press never moves the neighbours.
function Theme.hudButton(
	parent: Instance?,
	icon: string,
	word: string,
	order: number,
	run: () -> ()
): (any, any)
	local slot = new("Frame", parent, { BackgroundTransparency = 1, LayoutOrder = order })
	local made = Theme.button(slot, Theme.Color.Panel, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
	}, run)
	made.BackgroundTransparency = 0.09
	Theme.icon(made, icon, 30).Position = UDim2.fromScale(0.5, 0.39)
	Theme.text(made, word, 13, {
		Name = "Word",
		Size = UDim2.new(1, 0, 0, 14),
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -6),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	return made, slot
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
local TAB, SLANT, TOP = 42, 18, 36
local open: Window? = nil

local function titleTab(panel: Frame, icon: string, title: string, pair: Pair)
	local tab = new("Frame", panel, {
		BackgroundColor3 = Color3.new(1, 1, 1),
		Position = UDim2.fromOffset(-10, -18),
		ZIndex = 3,
	})
	Theme.gradient(tab, pair, 0)
	Theme.icon(tab, icon, 28).Position = UDim2.new(0, 28, 0.5, 0)
	local words = Theme.text(tab, title, 24, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 50, 0.5, 0),
		Size = UDim2.new(1, 0, 0, 26),
	})
	Theme.outline(words, 1.5)
	tab.Size = UDim2.fromOffset(62 + Theme.width(words), TAB)
	-- the slanted end: a piece whose colour turns clear along its diagonal
	local tip = new("Frame", tab, {
		BackgroundColor3 = pair[2],
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, SLANT, 1, 0),
	})
	new("UIGradient", tip, {
		Rotation = math.deg(math.atan(SLANT / TAB)),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.48, 0),
			NumberSequenceKeypoint.new(0.52, 1),
			NumberSequenceKeypoint.new(1, 1),
		}),
	})
end

-- A window in the middle over a dark shade. Only one is open at a time. It is `width` by
-- `height` where the screen has room, and smaller where it has not. `first` names the button a
-- gamepad starts on.
function Theme.window(
	name: string,
	icon: string,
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
		BackgroundColor3 = Color3.fromRGB(6, 6, 10),
		BackgroundTransparency = 0.5,
		Position = UDim2.fromOffset(0, -100), -- the bar at the top is shaded too
		Size = UDim2.new(1, 0, 1, 200),
	})
	local panel = Theme.panel(gui, {
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 8), -- a little low: the tab stands out above
		BackgroundTransparency = 0,
		Active = true,
		SelectionGroup = true,
	})
	for _, side in { "Up", "Down", "Left", "Right" } do
		panel["SelectionBehavior" .. side] = Enum.SelectionBehavior.Stop
	end
	Theme.edge(panel, pair)
	titleTab(panel, icon, title, pair)
	local body = new("Frame", panel, {
		Name = "Body",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(18, TOP),
		Size = UDim2.new(1, -36, 1, -TOP - 16),
	})
	local grow = new("UIScale", panel, {})
	local full = 1
	Theme.onScreen(function(scale, _, view)
		full = scale
		grow.Scale = scale
		panel.Size = UDim2.fromOffset(
			math.min(width, view.X / scale - 60),
			math.min(height, (view.Y - GuiService:GetGuiInset().Y) / scale - 44)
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
		open = if show then window else nil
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
	local close = Theme.button(panel, Theme.Color.Danger, {
		Name = "Close",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -6, 0, 4),
		Size = UDim2.fromOffset(44, 44),
		ZIndex = 4,
	}, function()
		window.toggle(false)
	end)
	close:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0.5, 0)
	new("UIStroke", close, {
		Color = Color3.new(1, 1, 1),
		Thickness = 2.5,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
	Theme.icon(close, "close", 20)
	return window
end

-- A row with a bar in the colours of `pair` at its left. Returns the row and a function that
-- changes the colours.
function Theme.row(parent: Instance, height: number): (any, any, (Pair) -> ())
	local back = new("Frame", parent, {
		BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.new(1, -10, 0, height), -- 10 for the scroll bar
	})
	Theme.round(back, 10)
	local colors = Theme.gradient(back, Theme.Pair.Cyan, 90)
	local front = new("Frame", back, {
		BackgroundColor3 = Theme.Color.Row,
		Position = UDim2.fromOffset(6, 0),
		Size = UDim2.new(1, -6, 1, 0),
	})
	Theme.round(front, 8)
	return back, front, function(pair)
		colors.Color = ColorSequence.new(pair[1], pair[2])
	end
end

-- An icon on a tile filled with a pair's colours.
function Theme.tile(parent: Instance, icon: string, size: number): (any, any, (Pair) -> ())
	local tile = new("Frame", parent, {
		Name = "Tile",
		BackgroundColor3 = Color3.new(1, 1, 1),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(size, size),
	})
	Theme.round(tile, 10)
	local colors = Theme.gradient(tile, Theme.Pair.Cyan, 90)
	local image = Theme.icon(tile, icon, size * 0.64)
	return tile, image, function(pair)
		colors.Color = ColorSequence.new(pair[1], pair[2])
	end
end

return Theme
