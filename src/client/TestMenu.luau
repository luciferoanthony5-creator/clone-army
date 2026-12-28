--!strict
-- The testers' window: one button for each thing worth testing. Only testers have it
-- (Config.isTester), and the server checks that again. Every button sends a line that can also be
-- typed in the chat, such as "/go 3" (server/Tester.luau).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Powers = require(ReplicatedStorage.Shared.Powers)
local Wire = require(ReplicatedStorage.Shared.Wire)
local SoundBoard = require(script.Parent.SoundBoard)
local Theme = require(script.Parent.Theme)

local TestMenu = {}

local INK = Color3.fromRGB(74, 44, 26)
local COLORS = { -- one for each group below
	Theme.Pair.Blue,
	Theme.Pair.Red,
	Theme.Pair.Violet,
	Theme.Pair.Cyan,
	Theme.Pair.Green,
	{ Color3.fromRGB(255, 130, 190), Color3.fromRGB(214, 58, 150) },
}
local new = Theme.new
local window: Theme.Window
local help: any

-- { heading, { words, command, close the window?, attribute that says it is on } ... }
local GROUPS: { any } = {
	{
		"Quick start",
		{ "Sound board", "@sounds" },
		{ "Give me EVERYTHING", "give all" },
		{ "+10,000 coins", "coins 10000" },
		{ "Unlock everything", "unlock" },
		{ "Best upgrades", "upgrades" },
		{ "No upgrades", "upgrades 0" },
		{ "Start over", "reset" },
	},
	{
		"Fighting",
		{ "Never hurt", "god", false, "God" },
		{ "No waiting", "nowait", false, "NoWait" },
		{ "Fill power", "power" },
	},
	{ "Finishing moves (then press R)" },
	{
		"Go to",
		{ "Home", "go", true },
		{ "Level 1 camp", "go 1", true },
		{ "Level 2 camp", "go 2", true },
		{ "Level 3 camp", "go 3", true },
		{ "Level 4 camp", "go 4", true },
		{ "Old Kaboom", "boss kaboom", true },
		{ "King Gloop", "boss gloop", true },
		{ "Wind-Up Rex", "boss rex", true },
	},
	{
		"Camps and cages",
		{ "Beat nearest camp", "clear", true },
		{ "Bring guards back", "refill" },
		{ "Open slimy cage", "cage slimy", true },
		{ "Open golden cage", "cage golden archer", true },
		{ "Open frozen cage", "cage frozen tank", true },
		{ "Open lava cage", "cage lava", true },
		{ "Open galaxy cage", "cage galaxy tank", true },
	},
	{
		"Eggs, loot boxes and army",
		{ "Start first quest", "quest", true },
		{ "Open an egg (at home)", "egg", true },
		{ "Open 1 box", "box 1" },
		{ "Open 5 boxes", "box 5" },
		{ "Plain army", "army normal" },
		{ "Golden army", "army golden" },
		{ "Galaxy army", "army galaxy" },
	},
}

function TestMenu.start()
	for name, style in Powers.Styles do
		GROUPS[2][4 + style.order] = { style.name, "style " .. name }
	end
	for name, ult in Powers.Ults do
		GROUPS[3][1 + ult.order] = { ult.name, "ult " .. name, true }
	end
	window = Theme.window("Test", "Test tools", Theme.Pair.Green, 680, 500)
	-- a clipboard: 26 outside, 3 of outline and a gap of 11 leave 12 for the paper
	local board = Theme.plate(window.body, Theme.Pair.Wood, 26, {
		Position = UDim2.fromOffset(0, 16),
		Size = UDim2.new(1, 0, 1, -16),
	})
	local paper = new("Frame", board.face, {
		BackgroundColor3 = Color3.fromRGB(255, 249, 230),
		Position = UDim2.fromOffset(11, 24),
		Size = UDim2.new(1, -22, 1, -35),
	})
	Theme.round(paper, 12)
	local clip = Theme.shape(window.body, "clip", 92)
	clip.Position, clip.ZIndex = UDim2.fromOffset(74, 12), 3
	local list = new("ScrollingFrame", paper, {
		Position = UDim2.fromOffset(12, 6),
		Size = UDim2.new(1, -18, 1, -12),
		BackgroundTransparency = 1,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarImageColor3 = Color3.fromRGB(170, 110, 62),
		ScrollBarThickness = 6,
	})
	new("UIListLayout", list, { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })
	for order, group in GROUPS do
		local pair = COLORS[order]
		Theme.text(
			list,
			group[1],
			17,
			{ LayoutOrder = order * 2 - 1, TextColor3 = INK, Size = UDim2.new(1, 0, 0, 24) }
		)
		local grid = new("Frame", list, {
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = order * 2,
			Size = UDim2.new(1, -12, 0, 0),
		})
		new("UIGridLayout", grid, {
			CellPadding = UDim2.fromOffset(8, 8),
			CellSize = UDim2.new(0.25, -6, 0, 48),
			SortOrder = Enum.SortOrder.LayoutOrder,
		})
		for index = 2, #group do
			local each = group[index]
			local slot = new("Frame", grid, { BackgroundTransparency = 1, LayoutOrder = index })
			local usual = if order == 1 and index == 3 then Theme.Pair.Gold else pair
			local _, plate = Theme.candy(slot, usual, 14, {
				Name = each[2],
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(1, 1),
			}, function()
				if each[2] == "@sounds" then
					SoundBoard.toggle()
					return
				end
				Wire.get("Act"):FireServer("Test", each[2])
				if each[3] then
					window.toggle(false)
				end
			end)
			Theme.label(plate.face, each[1], 14, { TextWrapped = true })
			if each[4] then -- bright while it is on
				plate.tint(Theme.Pair.Slate)
				local player = Players.LocalPlayer
				player:GetAttributeChangedSignal(each[4]):Connect(function()
					plate.tint(
						if player:GetAttribute(each[4]) then Theme.Pair.Green else Theme.Pair.Slate
					)
				end)
			end
		end
	end
	Theme.text(
		list,
		"The same as chat commands",
		17,
		{ LayoutOrder = 90, TextColor3 = INK, Size = UDim2.new(1, 0, 0, 24) }
	)
	help = Theme.text(list, "Type /commands in the chat to list them here.", 14, {
		Font = Theme.Body,
		TextColor3 = INK,
		LayoutOrder = 91,
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		Size = UDim2.new(1, -12, 0, 18),
	})
end

function TestMenu.help(lines: { string })
	help.Text = table.concat(lines, "\n")
	window.toggle(true)
	help.Parent.CanvasPosition = Vector2.new(0, 9999)
end

function TestMenu.toggle()
	window.toggle()
end

return TestMenu
