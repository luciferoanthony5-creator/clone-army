--!nocheck
-- The sound board: a panel in Roblox Studio (Plugins tab, "Sound board") that works without Play.
-- Every sound plays whole, with all its layers at once, as loud and as fast as in the game
-- (src/client/Sounds.luau). "In the game" plays what is heard together in one move or film.
-- It reads SoundList and Config from the open place. Install: node scripts/install-soundboard.js
-- Picks are kept in ServerStorage's attribute "SoundPicks", so they can be read from a script.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

if RunService:IsRunning() then
	return -- the board is for Edit mode; in Play mode the game itself makes the sounds
end

local BACK, CARD, LINE = Color3.fromRGB(38, 38, 44), Color3.fromRGB(52, 52, 60), Color3.fromRGB(70, 70, 80)
local TEXT, SOFT = Color3.fromRGB(240, 240, 245), Color3.fromRGB(165, 165, 178)
local BLUE, GOLD, RED, GREEN =
	Color3.fromRGB(64, 120, 220), Color3.fromRGB(226, 168, 30), Color3.fromRGB(190, 62, 62), Color3.fromRGB(52, 148, 84)
local NONE = "none" -- the verdict that no choice is good

local widget = plugin:CreateDockWidgetPluginGui(
	"CloneArmySoundBoard",
	DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Float, false, false, 560, 700, 420, 320)
)
widget.Title, widget.Name = "Sound board", "CloneArmySoundBoard"
local button = plugin:CreateToolbar("Clone Army"):CreateButton(
	"SoundBoard",
	"Listen to every sound of the game, whole, without pressing Play",
	"rbxasset://textures/ui/Settings/MenuBarIcons/GameSettingsTab.png",
	"Sound board"
)
button.ClickableWhenViewportHidden = true

local function new(class, parent, props)
	local made = Instance.new(class)
	for name, value in props do
		made[name] = value
	end
	made.Parent = parent
	return made
end
local function round(on, by)
	new("UICorner", on, { CornerRadius = UDim.new(0, by or 6) })
end
local function label(parent, words, size, props)
	local made = new("TextLabel", parent, {
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		Text = words,
		TextColor3 = TEXT,
		TextSize = size,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	for name, value in props or {} do
		made[name] = value
	end
	return made
end
local function press(parent, words, color, props, run)
	local made = new("TextButton", parent, {
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Font = Enum.Font.GothamBold,
		Text = words,
		TextColor3 = TEXT,
		TextSize = 14,
	})
	for name, value in props do
		made[name] = value
	end
	round(made)
	made.Activated:Connect(run)
	return made
end

-- Playing -----------------------------------------------------------------------------------------

-- Studio lets a sound be heard outside Play mode only from inside a plugin's window.
local speaker = new("Folder", widget, { Name = "Speaker" })
local trims, list, powers = {}, nil, nil
local picks = {}
local turn = 0 -- goes up with everything that starts, so the last one knows it is over

local function silence()
	turn += 1
	speaker:ClearAllChildren()
end

-- A cue is one named sound: { at, name, pitch, own, option }. own: in the game the player's own sound
-- starts over when it is played again; the others overlap.
local function play(cues, done)
	silence()
	local mine = turn
	local plan, last = {}, 0
	for _, cue in cues do
		local row = list.byName[cue.name]
		local option = cue.option or (type(picks[cue.name]) == "number" and picks[cue.name]) or 1
		for index, layer in (row and row.options[option]) or {} do
			local trim = trims[layer[1]] or { 0, 0.7 }
			table.insert(plan, {
				key = if cue.own then cue.name .. index else nil,
				at = cue.at + layer[4],
				trim = trim[1],
				cut = layer[5],
				sound = new("Sound", speaker, {
					Name = cue.name .. index,
					SoundId = if type(layer[1]) == "number" then "rbxassetid://" .. layer[1] else layer[1],
					Volume = layer[2] * trim[2],
					PlaybackSpeed = layer[3] * (cue.pitch or 1),
				}),
			})
		end
	end
	local function waitFor(test, most)
		local till = os.clock() + most
		while mine == turn and not test() and os.clock() < till do
			task.wait()
		end
		return mine == turn
	end
	-- all of them have to be here first, or the layers would come one after the other
	local missing = {}
	if
		not waitFor(function()
			for _, each in plan do
				if not each.sound.IsLoaded then
					return false
				end
			end
			return true
		end, 8)
	then
		return
	end
	for _, each in plan do
		if not each.sound.IsLoaded then
			missing[each.sound.SoundId] = true
		end
	end
	for id in missing do
		warn("Sound board: could not load " .. id)
	end
	table.sort(plan, function(a, b)
		return a.at < b.at
	end)
	local begun, running = os.clock(), {}
	for _, each in plan do
		if each.at > 0 and not waitFor(function()
			return os.clock() - begun >= each.at
		end, 60) then
			return
		end
		local sound = each.sound
		if each.key then
			if running[each.key] then
				running[each.key]:Stop()
			end
			running[each.key] = sound
		end
		sound.TimePosition = each.trim
		sound:Play()
		sound.TimePosition = each.trim
		local long = math.max(sound.TimeLength - each.trim, 0.1) / sound.PlaybackSpeed
		if each.cut and each.cut < long then
			long = each.cut
			task.delay(math.max(each.cut - 0.15, 0.05), function() -- ends softly, as in the game
				local loud = sound.Volume
				for step = 1, 8 do
					if sound.Parent then
						sound.Volume = loud * (1 - step / 8)
						task.wait(0.15 / 8)
					end
				end
				sound:Stop()
			end)
		end
		last = math.max(last, each.at + long)
	end
	if waitFor(function()
		return os.clock() - begun >= last
	end, 60) then
		done()
	end
end

-- A song plays until something else starts.
local function playSongs(songs, done)
	silence()
	local mine = turn
	for _, id in songs do
		local song = new("Sound", speaker, {
			SoundId = "rbxassetid://" .. id,
			Volume = 0.22 * (trims[id] or { 0, 1 })[2],
		})
		local till = os.clock() + 8
		while mine == turn and not song.IsLoaded and os.clock() < till do
			task.wait()
		end
		if mine ~= turn then
			return
		end
		song:Play()
		while mine == turn and song.IsPlaying do
			task.wait(0.1)
		end
		if mine ~= turn then
			return
		end
	end
	done()
end

-- What is heard together ------------------------------------------------------------------------------

-- Times and pitches are those of Show.luau, Fighter.luau and init.client.luau; change them there first.
local function scenes()
	local made = {}
	local function scene(name, ...)
		table.insert(made, { label = name, cues = { ... } })
	end
	local function cue(at, name, pitch, own)
		return { at = at, name = name, pitch = pitch, own = own }
	end
	local function many(first, count, every, name, pitch, own)
		local all = {}
		for index = 0, count - 1 do
			table.insert(all, cue(first + index * every, name, pitch, own))
		end
		return all
	end
	local function joined(...)
		local all = {}
		for _, part in { ... } do
			for _, each in part do
				table.insert(all, each)
			end
		end
		return unpack(all)
	end
	local function row(name, style, swing, hit)
		local wait, all = powers.Styles[style].attack.cooldown, {}
		for step = 1, 4 do
			local at = (step - 1) * wait
			table.insert(all, cue(at, swing, 0.94 + step * 0.05, true))
			local lands = at + (if step == 4 then powers.Combo.land else 0.08)
			table.insert(all, cue(lands, hit, 0.92 + step * 0.07, true))
		end
		scene(name, unpack(all))
	end
	row("Sword: four hits in a row", "Sword", "Swing", "Hit")
	row("Giant: four punches in a row", "Giant", "GiantSwing", "HitPunch")
	row("Tank: four hits in a row", "Tank", "Swing", "Hit")
	row("Archer: four arrows in a row", "Archer", "Shot", "Hit")
	row("Wizard: four stars in a row", "Wizard", "WizardShot", "Hit")
	for _, each in
		{
			{ "Hit on armour", "HitMetal" },
			{ "Hit on ice", "HitIce" },
			{ "Hit on stone", "HitStone" },
			{ "Hit on slime", "HitSlime" },
			{ "Critical hit", "Crit" },
			{ "Hit that throws up", "Launch" },
			{ "Hit against a wall", "Crash" },
			{ "Hit that knocks out", "KnockedOut" },
		}
	do
		scene(each[1], cue(0, "Swing", 1, true), cue(0.08, "Hit", 1, true), cue(0.08, each[2]))
	end
	scene("Slam out of the air", cue(0, "Swing", 0.7, true), cue(0.4, "Slam"))
	scene("Dash, second jump, landing", cue(0, "Dash"), cue(0.5, "Jump"), cue(1.3, "Land"))

	local moves = powers.Moves
	local dash, rain = moves.DashCut, moves.ArrowRain
	scene(
		"Dash cut",
		cue(dash.charge, "DashCut"),
		joined(many(dash.charge + dash.every, dash.times - 1, dash.every, "CutStorm"))
	)
	scene("Cut storm", joined(many(0, 8, 0.09, "CutStorm")))
	scene("Stomp", cue(moves.Stomp.delay, "Stomp"))
	scene("Big fist", cue(moves.BigFist.delay, "BigFist"))
	scene("Power shot", cue(moves.PowerShot.delay - 0.02, "DashCut", 1.25))
	scene(
		"Arrow rain",
		joined(many(0.24, 2, 0.24, "Arrow"), many(rain.delay, rain.times, rain.every, "Arrow", 0.85))
	)
	local bash, wall = moves.ShieldBash.delay, moves.IronWall.delay
	scene("Shield bash", cue(bash, "Clash", 0.7), cue(bash, "Stomp", 1.25))
	scene("Iron wall", cue(wall, "Clash", 0.6), cue(wall, "Stomp"))
	scene("Star drop", cue(0, "WizardShot"), cue(moves.StarDrop.delay, "StarDrop"))
	scene("Magic ring", cue(0, "MagicRing"))

	local land = powers.Ult.windup
	local cuts = {}
	for cut = 1, 9 do
		cuts[cut] = cue(0.35 + math.sqrt(cut / 9) * 1.35, "CutStorm", 0.85 + cut * 0.06, true)
	end
	scene(
		"Ultimate: Sky Cut",
		cue(0, "UltCharge"),
		cue(land - 0.12, "SkyCut"),
		cue(land, "UltHit"),
		unpack(cuts)
	)
	scene("Ultimate: Giant You", cue(0, "GiantYou"), cue(land, "GiantYouHit"))
	scene(
		"Ultimate: Arrow Storm",
		cue(0, "UltCharge"),
		cue(1.36, "DashCut", 0.8),
		cue(land, "UltHit"),
		joined(many(land - 0.14, 3, 0.105, "Arrow", 0.7))
	)
	scene(
		"Ultimate: Shield Fall",
		cue(0, "UltCharge"),
		cue(0.5, "Clash", 0.7, true),
		cue(0.9, "Clash", 0.7, true),
		cue(land, "GiantYouHit")
	)
	scene(
		"Ultimate: Star Fall",
		cue(0, "UltCharge"),
		cue(land, "StarFallHit"),
		joined(many(land - 0.44, 8, 1 / 16, "StarFall"))
	)
	scene("Ultimate: Black Sun", cue(0, "BlackSun"), cue((powers.ultTime("BlackSun")), "BlackSunHit"))
	return made
end

-- The window ------------------------------------------------------------------------------------------

local root = new("Frame", widget, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = BACK, BorderSizePixel = 0 })
local tabs = new("Frame", root, {
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(8, 8),
	Size = UDim2.new(1, -16, 0, 64),
})
new("UIGridLayout", tabs, {
	CellPadding = UDim2.fromOffset(4, 4),
	CellSize = UDim2.new(0.25, -3, 0, 30),
	SortOrder = Enum.SortOrder.LayoutOrder,
})
local now = label(root, "", 14, { Position = UDim2.fromOffset(12, 78), Size = UDim2.new(1, -230, 0, 32) })
local rows = new("ScrollingFrame", root, {
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	CanvasSize = UDim2.new(),
	Position = UDim2.fromOffset(8, 116),
	ScrollBarThickness = 8,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	Size = UDim2.new(1, -12, 1, -174),
})
new("UIListLayout", rows, { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder })
local foot = new("Frame", root, {
	AnchorPoint = Vector2.new(0, 1),
	BackgroundColor3 = CARD,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 8, 1, -8),
	Size = UDim2.new(1, -16, 0, 44),
})
round(foot)
local answer = new("TextBox", foot, {
	BackgroundTransparency = 1,
	ClearTextOnFocus = false,
	Font = Enum.Font.Gotham,
	Position = UDim2.fromOffset(10, 0),
	Size = UDim2.new(1, -20, 1, 0),
	Text = "",
	TextColor3 = SOFT,
	TextEditable = false,
	TextSize = 13,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
})

local groups = {} -- { name, rows, kind }
local chosen, lines = 1, {}
local walking = false -- plays the sounds of a page one after the other

local function save()
	local words = {}
	for _, group in groups do
		for _, row in if group.kind == "scene" then {} else group.rows do
			if picks[row.name] then
				table.insert(words, `{row.name} {picks[row.name]}`)
			end
		end
	end
	local all = table.concat(words, ", ")
	if (ServerStorage:GetAttribute("SoundPicks") or "") ~= all then
		ServerStorage:SetAttribute("SoundPicks", if all == "" then nil else all)
	end
	answer.Text = if all == "" then "My picks: nothing changed yet" else "My picks: " .. all
end

local function paint()
	for _, line in lines do
		line.paint()
	end
end

local function start(line, option)
	local row = line.row
	for _, each in lines do
		each.card.BackgroundColor3 = if each == line then LINE else CARD
	end
	now.Text = "▶  " .. row.label
	local function done()
		now.Text = ""
		line.card.BackgroundColor3 = CARD
		if walking then
			local after = lines[line.index + 1]
			if after then
				task.wait(0.5)
				if walking then
					rows.CanvasPosition = Vector2.new(0, math.max(0, (after.index - 3) * 55))
					after.play()
				end
			else
				walking = false
				now.Text = "That was the whole page"
			end
		end
	end
	local kind = groups[chosen].kind
	task.spawn(function()
		if kind == "scene" then
			play(row.cues, done)
		elseif kind == "music" then
			playSongs(row.options[option], done)
		else
			play({ { at = 0, name = row.name, option = option } }, done)
		end
	end)
end

local function addLine(index, row, kind)
	local card = new("Frame", rows, {
		BackgroundColor3 = CARD,
		BorderSizePixel = 0,
		LayoutOrder = index,
		Name = row.name or row.label,
		Size = UDim2.new(1, -12, 0, 50),
	})
	round(card)
	local options = if kind == "scene" then {} else row.options
	local room = if kind == "scene" then 90 else #options * 42 + 92
	label(card, row.label, 15, { Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -room - 16, 0, 20) })
	local small = label(card, "", 12, {
		Position = UDim2.fromOffset(12, 27),
		Size = UDim2.new(1, -room - 16, 0, 16),
		TextColor3 = SOFT,
	})
	local line = { card = card, row = row, index = index }
	local function current()
		return if type(picks[row.name]) == "number" then picks[row.name] else 1
	end
	local pads = {}
	line.play = function()
		start(line, current())
	end
	if kind == "scene" then
		press(card, "▶  Play", BLUE, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 0.5, 0),
			Size = UDim2.fromOffset(76, 34),
		}, function()
			walking = false
			line.play()
		end)
		small.Text = if #row.cues == 1 then "1 sound" else `{#row.cues} sounds together`
		line.paint = function() end
	else
		for option in options do
			pads[option] = press(card, tostring(option), BLUE, {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -92 - (#options - option) * 42, 0.5, 0),
				Size = UDim2.fromOffset(38, 34),
			}, function()
				walking = false
				picks[row.name] = if option == 1 then nil else option
				save()
				paint()
				start(line, option)
			end)
		end
		local bad = press(card, "None good", LINE, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 0.5, 0),
			Size = UDim2.fromOffset(78, 34),
			TextSize = 12,
		}, function()
			picks[row.name] = if picks[row.name] == NONE then nil else NONE
			save()
			paint()
		end)
		line.paint = function()
			local on = current()
			for option, pad in pads do
				pad.BackgroundColor3 = if picks[row.name] ~= NONE and option == on then GOLD else BLUE
			end
			bad.BackgroundColor3 = if picks[row.name] == NONE then RED else LINE
			local parts = #options[on]
			small.Text = if kind == "music"
				then (if parts == 1 then "1 song" else `{parts} songs in turn`)
				elseif parts == 1 then "1 layer"
				else `{parts} layers together`
		end
		line.paint()
	end
	lines[index] = line
end

local function show(which)
	silence()
	walking = false
	chosen = which
	now.Text = ""
	lines = {}
	for _, each in rows:GetChildren() do
		if each:IsA("Frame") then
			each:Destroy()
		end
	end
	for _, tab in tabs:GetChildren() do
		if tab:IsA("TextButton") then
			tab.BackgroundColor3 = if tab.LayoutOrder == which then BLUE else CARD
		end
	end
	local group = groups[which]
	rows.CanvasPosition = Vector2.zero
	for index, row in group.rows do
		addLine(index, row, group.kind)
	end
end

-- Reads the sounds from the place again, so a sync is heard at once.
local function read()
	silence()
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	if not workspace:GetAttribute("CloneArmy") or not shared then
		now.Text = "Open the place Grow a Clone Army first"
		return
	end
	local copy = shared:Clone() -- a module is only read once; its copy is read fresh
	list, powers = require(copy.SoundList), require(copy.Powers)
	trims = require(copy.Config).SoundTrim
	picks = {}
	for name, pick in string.gmatch(ServerStorage:GetAttribute("SoundPicks") or "", "(%w+) (%w+)") do
		picks[name] = tonumber(pick) or NONE
	end
	groups = { { name = "In the game", rows = scenes(), kind = "scene" } }
	for _, group in list.Groups do
		table.insert(groups, { name = group.name, rows = group.rows, kind = "sound" })
	end
	table.insert(groups, { name = "Music", rows = list.Music, kind = "music" })
	for _, tab in tabs:GetChildren() do
		if tab:IsA("TextButton") then
			tab:Destroy()
		end
	end
	for index, group in groups do
		press(tabs, group.name, CARD, { LayoutOrder = index }, function()
			show(index)
		end)
	end
	save()
	show(math.min(chosen, #groups))
end

for index, each in
	{
		{
			"Read again",
			LINE,
			88,
			function()
				read()
			end,
		},
		{
			"Stop",
			RED,
			52,
			function()
				walking = false
				silence()
				now.Text = ""
			end,
		},
		{
			"▶ All",
			GREEN,
			56,
			function()
				if lines[1] then
					walking = true
					rows.CanvasPosition = Vector2.zero
					lines[1].play()
				end
			end,
		},
	}
do
	local right = ({ 8, 100, 156 })[index]
	press(root, each[1], each[2], {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -right, 0, 78),
		Size = UDim2.fromOffset(each[3], 30),
		TextSize = 13,
	}, each[4])
end

button.Click:Connect(function()
	widget.Enabled = not widget.Enabled
end)
local function opened()
	button:SetActive(widget.Enabled)
	if widget.Enabled then
		read()
	else
		walking = false
		silence()
	end
end
widget:GetPropertyChangedSignal("Enabled"):Connect(opened)
plugin.Unloading:Connect(silence)
if widget.Enabled then
	task.defer(opened)
end
