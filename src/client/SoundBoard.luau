-- Studio only: press B in Play to choose sounds by ear. A number plays an option, the star beside
-- it picks it. Option 1 is what the game uses now. Picks are kept in the player attribute
-- "SoundPicks" until Play stops.
-- An option is an id, or a list of { id, delay, pitch, seconds to play }. Every id comes from
-- Roblox's licensed libraries (Pro Sound Effects and APM Music).
local BOARD = {
	{
		"A clone pops out of the machine",
		{ { 9113917088, 0, 1.5 }, { 9113263444, 0.45 } },
		{ { 9113917328, 0, 1.5 }, { 9113263649, 0.5 } },
		{ { 9114349888, 0, 1.4 }, { 9117848644, 0.7 } },
		9125369608,
		{ { 9114384420, 0, 1.6, 0.8 }, { 9119198140, 0.6, 1.3 } },
	},
	{
		"CHARGE! order",
		9114360647,
		9114360486,
		9114013719,
		9120974378,
		{ { 9042819203, 0 }, { 9114360647, 0.6 } },
	},
	{ "FOLLOW order", 9118113825, 9117261163, 9118114086, 9125776474, 9116915365 },
	{ "Your sword hits a guard", 9119746751, 9119747138, 9119072660, 9119072674, 9119747120 },
	{
		"An archer shoots",
		{ { 9113166206, 0, 1.2 } },
		9113163332,
		9113161728,
		9113161406,
		{ { 9113166206, 0, 1.6 } },
	},
	{ "Someone is knocked out", 9113480917, 9113480915, 9113263647, 9119198150, 9113525391 },
	{ "Camp beaten", 1842130722, 1842331985, 94590027038118, 9042409054, 1844278029 },
	{
		"You grab the cage: run!",
		{ { 9114858605, 0, 1.2, 1.5 }, { 9114013719, 0.5 } },
		{ { 9114863539, 0 }, { 9114360486, 0.4 } },
		{ { 9114858605, 0, 1.2, 1.2 }, { 9118113825, 0.4, 0.8 } },
		{ { 9119577515, 0 }, { 9125905021, 0.3 } },
		{ { 1846883624, 0 } },
	},
	{ "You drop the cage", 9119198140, 9119198150, 1846942471, 1847237409, 9046171148 },
	{
		"The cage opens at home",
		{ { 9114590269, 0, 1.1, 1.5 }, { 94590027038118, 0.35 } },
		{ { 9114591515, 0, 1, 1.2 }, { 1842130722, 0.4 } },
		{ { 9114592102, 0, 1, 1.2 }, { 9042409054, 0.4 } },
		{ { 9114592510, 0, 1.2, 1 }, { 1846901578, 0.35 } },
		{ { 9113263968, 0 }, { 1841221346, 0.3 } },
	},
	{ "Coins", 9113849435, 9125445376, 9113849492, 9113849011, 9125508215 },
	{ "Music at home", 1841134066, 1836712987, 1839885864, 1838591168, 1836039989 },
	{ "Music in battle", 1848132656, 9043602056, 1839431807, 1836080007, 1845725180 },
}

local TRIM = require(game:GetService("ReplicatedStorage").Shared.Config).SoundTrim

local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

return function()
	local open = playerGui:FindFirstChild("SoundBoard")
	if open then
		open:Destroy()
		SoundService.SoundBoard:Destroy()
		player:SetAttribute("MusicOff", nil)
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "SoundBoard"
	folder.Parent = SoundService
	local sounds = {}
	local function sound(id)
		if not sounds[id] then
			local made = Instance.new("Sound")
			made.SoundId = "rbxassetid://" .. tostring(id)
			made.Volume = 0.7
			made.Parent = folder
			sounds[id] = made
		end
		return sounds[id]
	end
	for _, row in BOARD do
		for index = 2, #row do
			for _, layer in if type(row[index]) == "table" then row[index] else { { row[index] } } do
				sound(layer[1])
			end
		end
	end

	local GREEN, GREY, BACK =
		Color3.fromRGB(60, 170, 90), Color3.fromRGB(62, 68, 84), Color3.fromRGB(26, 29, 38)
	local function round(target, pixels)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, pixels)
		corner.Parent = target
	end
	local function text(class, parent, value, size, position)
		local label = Instance.new(class)
		label.Text, label.Size, label.Position = value, size, position
		label.Font, label.TextSize = Enum.Font.GothamBold, 17
		label.TextColor3 = Color3.new(1, 1, 1)
		label.BackgroundColor3, label.BorderSizePixel = GREY, 0
		label.Parent = parent
		return label
	end

	local gui = Instance.new("ScreenGui")
	gui.Name, gui.DisplayOrder, gui.ResetOnSpawn = "SoundBoard", 1000, false
	gui.Parent = playerGui
	local panel = Instance.new("Frame")
	panel.AnchorPoint, panel.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.94, 0.92)
	panel.BackgroundColor3 = BACK
	panel.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(900, 4000)
	limit.Parent = panel
	round(panel, 12)
	local title = text(
		"TextLabel",
		panel,
		"SOUND BOARD: press a number to hear it, the star to pick it",
		UDim2.new(1, -268, 0, 44),
		UDim2.fromOffset(14, 0)
	)
	title.BackgroundTransparency, title.TextXAlignment = 1, Enum.TextXAlignment.Left
	title.TextScaled = true
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 20
	cap.Parent = title
	local stop =
		text("TextButton", panel, "STOP", UDim2.fromOffset(96, 32), UDim2.new(1, -108, 0, 6))
	stop.BackgroundColor3 = Color3.fromRGB(190, 60, 60)
	round(stop, 8)
	-- The game's music is off while choosing sounds; this turns it back on. Only this session.
	local music = text("TextButton", panel, "", UDim2.fromOffset(130, 32), UDim2.new(1, -246, 0, 6))
	round(music, 8)
	local function setMusic(on)
		player:SetAttribute("MusicOff", not on)
		music.Text = if on then "MUSIC ON" else "MUSIC OFF"
		music.BackgroundColor3 = if on then GREEN else GREY
	end
	music.Activated:Connect(function()
		setMusic(player:GetAttribute("MusicOff") == true)
	end)
	setMusic(false)
	local list = Instance.new("ScrollingFrame")
	list.Position, list.Size = UDim2.fromOffset(10, 48), UDim2.new(1, -20, 1, -58)
	list.BackgroundTransparency, list.BorderSizePixel = 1, 0
	list.AutomaticCanvasSize, list.CanvasSize = Enum.AutomaticSize.Y, UDim2.new()
	list.ScrollBarThickness = 10
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	-- Every layer plays on its own copy, so a repeated sound overlaps itself as in the game.
	local playing = Instance.new("Folder")
	playing.Name = "SoundBoardPlaying"
	playing.Parent = folder
	local token = 0
	local function stopAll()
		token += 1
		playing:ClearAllChildren()
	end
	stop.Activated:Connect(stopAll)
	local function play(option)
		stopAll()
		local mine = token
		for _, layer in if type(option) == "table" then option else { { option, 0 } } do
			task.delay(layer[2] or 0, function()
				if token ~= mine then
					return
				end
				local each = sound(layer[1]):Clone()
				each.PlaybackSpeed = layer[3] or 1
				local trim = TRIM[layer[1]] or { 0, 0.7 }
				each.TimePosition = layer[5] or trim[1]
				each.Volume = trim[2]
				each.Parent = playing
				each:Play()
				if layer[4] then -- fades out over its last moments, so a short cut does not click
					local fade = math.min(0.5, layer[4] / 2)
					task.delay(layer[4] - fade, function()
						local tween = game:GetService("TweenService")
							:Create(each, TweenInfo.new(fade), { Volume = 0 })
						tween.Completed:Once(function()
							each:Destroy()
						end)
						tween:Play()
					end)
				end
			end)
		end
	end

	local picks = {}
	for name, number in string.gmatch(player:GetAttribute("SoundPicks") or "", "([^;]+)=(%d+)") do
		picks[name] = tonumber(number)
	end
	local function savePicks()
		local parts = {}
		for _, row in BOARD do
			if picks[row[1]] then
				table.insert(parts, row[1] .. "=" .. tostring(picks[row[1]]))
			end
		end
		player:SetAttribute("SoundPicks", table.concat(parts, ";"))
	end
	for order, row in BOARD do
		local line = Instance.new("Frame")
		line.LayoutOrder, line.Size = order, UDim2.new(1, -14, 0, 42)
		line.BackgroundTransparency = 1
		line.Parent = list
		local name = text("TextLabel", line, row[1], UDim2.fromScale(0.32, 1), UDim2.new())
		name.BackgroundTransparency, name.TextXAlignment = 1, Enum.TextXAlignment.Left
		name.TextWrapped = true
		local stars = {}
		local function paint()
			for which, each in stars do
				local on = picks[row[1]] == which
				each.BackgroundColor3 = if on then GREEN else GREY
				each.TextColor3 = if on then Color3.new(1, 1, 1) else Color3.fromRGB(130, 136, 150)
			end
		end
		for index = 2, #row do
			local number = index - 1
			local x = 0.33 + (number - 1) * 0.134
			local button = text(
				"TextButton",
				line,
				tostring(number),
				UDim2.fromScale(0.072, 1),
				UDim2.fromScale(x, 0)
			)
			round(button, 8)
			button.Activated:Connect(function()
				play(row[index])
			end)
			local star = text(
				"TextButton",
				line,
				"★",
				UDim2.fromScale(0.05, 1),
				UDim2.fromScale(x + 0.074, 0)
			)
			star.TextColor3 = Color3.fromRGB(130, 136, 150)
			round(star, 8)
			stars[number] = star
			star.Activated:Connect(function()
				picks[row[1]] = if picks[row[1]] == number then nil else number
				paint()
				savePicks()
			end)
		end
		paint()
	end
	savePicks()
end
