-- Studio only: press B in Play to choose sounds by ear. A number plays an option, the star beside
-- it picks it. Option 1 is what the game uses now. Picks are kept in the player attribute
-- "SoundPicks" until Play stops.
-- An option is an id, or a list of { id, delay, pitch, seconds to play }. Every id comes from
-- Roblox's licensed libraries (Pro Sound Effects and APM Music).
-- Only the events the owner has not settled are listed; the settled ones are in Config.Sounds.
local POP = 9117848644 -- the owner's clone pop
local BOARD = {
	{
		"A clone pops out of the machine",
		POP,
		{ { 9120310476, 0, 1, 0.5 }, { POP, 0.45 } },
		{ { 9117643235, 0, 1.3, 0.45 }, { POP, 0.4 } },
		{ { 9117849777, 0, 1.3 }, { POP, 0.16 } },
		{ { POP, 0, 0.8 }, { POP, 0.12 }, { POP, 0.24, 1.25 } },
	},
	{
		"The cage opens at home",
		{ { 9120801590, 0 }, { 9048764562, 0.3 } },
		{ { 9113760351, 0, 1, 0.8 }, { 1841221347, 0.5 } },
		{ { 9120801590, 0 }, { POP, 0.25 }, { 9039636406, 0.4 } },
		{ { 9117907161, 0, 1, 0.7 }, { 1846674862, 0.5 } },
		{ { 9120801590, 0 }, { 1841221347, 0.3 } },
	},
	{
		"Coins",
		{ { 9120288772, 0, 2, 0.1 }, { 9120288772, 0.08, 2.67, 0.35 } },
		{ { 9114618924, 0, 1.5, 0.5 } },
		{ { 9114058995, 0, 1.6, 0.3 } },
		{ { 9113421863, 0, 1.8, 0.1 }, { 9113421863, 0.08, 2.4, 0.4 } },
		{ { 9113849583, 0, 1.2, 0.5 } },
	},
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
