--!strict
-- The testers' window: one button for each thing worth testing. It only exists in test versions
-- (Config.isTest), and the server checks that again. Every button sends a line that can also be
-- typed in the chat, such as "/go 3" (server/Tester.luau).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Powers = require(ReplicatedStorage.Shared.Powers)
local Wire = require(ReplicatedStorage.Shared.Wire)
local Theme = require(script.Parent.Theme)

local TestMenu = {}

local Color = Theme.Color
local new = Theme.new
local window: Theme.Window
local help: any

-- { heading, { words, command, close the window?, attribute that says it is on } ... }
local GROUPS: { any } = {
	{
		"Quick start",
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
		"Loot boxes and army",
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
	window = Theme.window("Test", "flask", "Test tools", Theme.Pair.Green, 680, 460)
	local list = new("ScrollingFrame", window.body, {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 6,
	})
	new("UIListLayout", list, { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder })
	for order, group in GROUPS do
		Theme.text(list, group[1], 16, { LayoutOrder = order * 2 - 1 })
		local grid = new("Frame", list, {
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = order * 2,
			Size = UDim2.new(1, -12, 0, 0),
		})
		new("UIGridLayout", grid, {
			CellPadding = UDim2.fromOffset(8, 8),
			CellSize = UDim2.new(0.25, -6, 0, 46),
			SortOrder = Enum.SortOrder.LayoutOrder,
		})
		for index = 2, #group do
			local each = group[index]
			local first = order == 1 and index == 2
			local slot = new("Frame", grid, { BackgroundTransparency = 1, LayoutOrder = index })
			local button = Theme.button(slot, if first then Color.Accent else Color.Raised, {
				Name = each[2],
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(1, 1),
			}, function()
				Wire.get("Act"):FireServer("Test", each[2])
				if each[3] then
					window.toggle(false)
				end
			end)
			Theme.text(button, each[1], 15, {
				Position = UDim2.fromOffset(4, 0),
				Size = UDim2.new(1, -8, 1, 0),
				TextColor3 = if first then Color.Ink else Color.Text,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Center,
			})
			if each[4] then -- green while it is on
				local player = Players.LocalPlayer
				player:GetAttributeChangedSignal(each[4]):Connect(function()
					button.BackgroundColor3 = if player:GetAttribute(each[4])
						then Color3.fromRGB(38, 130, 62)
						else Color.Raised
				end)
			end
		end
	end
	Theme.text(list, "The same as chat commands", 16, { LayoutOrder = 90 })
	help = Theme.text(list, "Type /commands in the chat to list them here.", 14, {
		Font = Theme.Body,
		TextColor3 = Color.Muted,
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
