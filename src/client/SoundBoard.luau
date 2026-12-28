--!strict
-- The sound board of the test version (key B, or the button in the test tools): a pad for every
-- sound the game could use. Pressing a pad plays it and makes the game use it at once, so it can be
-- heard in a fight. The choices show as one line of text to copy; the Output window keeps it too.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SoundList = require(ReplicatedStorage.Shared.SoundList)
local Sounds = require(script.Parent.Sounds)
local Theme = require(script.Parent.Theme)

local SoundBoard = {}

local new = Theme.new
local COLORS =
	{ Theme.Pair.Red, Theme.Pair.Violet, Theme.Pair.Cyan, Theme.Pair.Green, Theme.Pair.Blue }
local window: Theme.Window? = nil
local answer: any

local function choices(): string
	local list = {}
	local function add(row: SoundList.Row)
		local choice = Sounds.choice[row.name] or 1
		if choice ~= 1 then
			table.insert(list, `{row.name} {choice}`)
		end
	end
	for _, group in SoundList.Groups do
		for _, row in group.rows do
			add(row)
		end
	end
	for _, row in SoundList.Music do
		add(row)
	end
	return if #list == 0 then "nothing changed yet" else table.concat(list, ", ")
end

local function line(list: any, order: number, row: SoundList.Row, pair: Theme.Pair, song: boolean)
	local pale = { pair[1]:Lerp(Color3.new(1, 1, 1), 0.72), pair[1]:Lerp(Color3.new(1, 1, 1), 0.5) }
	local strip = Theme.plate(list, pale, 20, {
		Name = row.name,
		LayoutOrder = order,
		Size = UDim2.new(1, -14, 0, 62),
	})
	Theme.text(strip.face, row.label, 18, {
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.new(1, -272, 1, 0),
		TextColor3 = Color3.fromRGB(40, 30, 84),
		TextWrapped = true,
	})
	local plates = {}
	local function paint()
		for index, plate in plates do
			local on = (Sounds.choice[row.name] or 1) == index
			plate.plate.tint(if on then Theme.Pair.Gold else pair)
			plate.star.Visible = on
		end
	end
	for index in row.options do
		local pad, plate = Theme.candy(strip.face, pair, 14, {
			Name = "Pad" .. index,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -7 - (#row.options - index) * 62, 0.5, 0),
			Size = UDim2.fromOffset(56, 44),
		}, function()
			Sounds.choice[row.name] = index
			paint()
			if song then
				Sounds.changeSong(row.name)
				Sounds.hold = row.name
				Sounds.music(row.name)
			else
				Sounds.play(row.name, nil, 0)
			end
			answer.Text = choices()
			print("Sound choices: " .. choices())
		end)
		pad:SetAttribute("Quiet", true) -- the pad's own sound is the one to hear
		Theme.label(plate.face, tostring(index), 21)
		local star = Theme.icon(plate.face, "star", 17)
		star.Position = UDim2.new(1, -9, 0, 9)
		plates[index] = { plate = plate, star = star }
	end
	paint()
end

local function make(): Theme.Window
	local made = Theme.window("SoundBoard", "Sound board", Theme.Pair.Violet, 700, 500)
	local lists, tabs = {}, {}
	local names = {}
	for _, group in SoundList.Groups do
		table.insert(names, { group.name, group.icon })
	end
	table.insert(names, { "Music", "speaker" })
	local function show(which: number)
		for index, list in lists do
			list.Visible = index == which
			tabs[index].tint(if index == which then COLORS[index] else Theme.Pair.Slate)
		end
		Sounds.hold = "Quiet"
		Sounds.music("Quiet")
	end
	for index, each in names do
		local _, plate = Theme.candy(made.body, COLORS[index], 16, {
			Name = each[1],
			Position = UDim2.new((index - 1) / #names, 3, 0, 4),
			Size = UDim2.new(1 / #names, -6, 0, 46),
		}, function()
			show(index)
		end)
		Theme.icon(plate.face, each[2], 22).Position = UDim2.new(0, 20, 0.5, 0)
		Theme.label(plate.face, each[1], 16, {
			Position = UDim2.fromOffset(32, 0),
			Size = UDim2.new(1, -36, 1, 0),
		})
		tabs[index] = plate
		local list = new("ScrollingFrame", made.body, {
			Name = each[1] .. "List",
			Position = UDim2.fromOffset(4, 60),
			Size = UDim2.new(1, -4, 1, -118),
			BackgroundTransparency = 1,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.new(),
			ScrollingDirection = Enum.ScrollingDirection.Y,
			ScrollBarImageColor3 = Color3.new(1, 1, 1),
			ScrollBarThickness = 6,
		})
		new(
			"UIListLayout",
			list,
			{ Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder }
		)
		local group = SoundList.Groups[index]
		for order, row in if group then group.rows else SoundList.Music do
			line(list, order, row, COLORS[index], group == nil)
		end
		lists[index] = list
	end
	-- the choices, to copy and send
	local slip = Theme.plate(made.body, Theme.Pair.Paper, 18, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 4, 1, 0),
		Size = UDim2.new(1, -18, 0, 50),
	})
	local ink = Color3.fromRGB(74, 44, 26)
	Theme.text(slip.face, "My choices:", 17, {
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.new(0, 100, 1, 0),
		TextColor3 = ink,
	})
	answer = new("TextBox", slip.face, {
		Name = "Answer",
		Text = choices(),
		TextEditable = false,
		ClearTextOnFocus = false,
		Font = Theme.Body,
		TextSize = 14,
		TextColor3 = ink,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(118, 0),
		Size = UDim2.new(1, -130, 1, 0),
	})
	show(1)
	-- the game's own music rests while the board is open
	made.panel.Parent:GetPropertyChangedSignal("Enabled"):Connect(function()
		Sounds.hold = if made.shown() then "Quiet" else nil
		if made.shown() then
			Sounds.music("Quiet")
		end
	end)
	return made
end

function SoundBoard.toggle()
	local board = window or make()
	window = board
	board.toggle()
end

return SoundBoard
