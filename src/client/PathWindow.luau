--!strict
-- The "Path" window: the whole journey (shared/Journey.luau) as stepping stones on a road, one for each
-- camp level, and under it what to have before the next camp.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Journey = require(ReplicatedStorage.Shared.Journey)
local Powers = require(ReplicatedStorage.Shared.Powers)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Theme = require(script.Parent.Theme)

local PathWindow = {}

local new = Theme.new
local Color = Theme.Color
local WHITE = Color3.new(1, 1, 1)
local MID = Vector2.new(0.5, 0.5)
local UPGRADE_ICONS =
	{ Army = "army", Work = "work", Training = "brawler", Sword = "slash", Health = "heart" }

local window: Theme.Window
local state: any = nil
local chosen: number? = nil -- the stone whose card is shown; without one it is the next
local stones: { any } = {}
local card: any = nil
local needs: { any } = {}
local draw: () -> ()

local function iconOf(unlock: Journey.Unlock): string
	if unlock.kind == "class" then
		return Powers.Styles[unlock.name].icon
	elseif unlock.kind == "ult" then
		return Powers.Ults[unlock.name].icon
	end
	return string.lower(unlock.name)
end

type Gift = { icon: string, word: string }
--- Everything a level gives, for the tiles of a level without needs: a class comes with its moves.
local function giftsOf(chapter: Journey.Chapter): { Gift }
	local gifts: { Gift } = {}
	for _, unlock in chapter.unlocks do
		table.insert(gifts, { icon = iconOf(unlock), word = Journey.nameOf(unlock) })
	end
	for _, unlock in chapter.unlocks do
		if unlock.kind == "class" then
			for _, id in Powers.Styles[unlock.name].moves do
				table.insert(gifts, { icon = Powers.Moves[id].icon, word = Powers.Moves[id].name })
			end
			for _, ult in Powers.Ults do
				if ult.style == unlock.name then
					table.insert(gifts, { icon = ult.icon, word = ult.name })
				end
			end
		end
	end
	return gifts
end

local function pairOf(chapter: Journey.Chapter): Theme.Pair
	local first = chapter.unlocks[1]
	if first.kind == "class" then
		local glow = Powers.Styles[first.name].glow
		return { glow:Lerp(WHITE, 0.15), glow:Lerp(Color.Outline, 0.3) }
	end
	return Theme.Pair.Violet
end

local function makeStone(road: any, index: number, chapter: Journey.Chapter)
	local count = #Journey.Chapters
	local press, plate = Theme.candy(road, pairOf(chapter), 999, {
		Name = "Stone" .. chapter.level,
		AnchorPoint = MID,
		ZIndex = 2,
	}, function()
		chosen = chapter.level
		draw()
	end)
	local icon = Theme.icon(plate.face, iconOf(chapter.unlocks[1]), 10)
	icon.Size = UDim2.fromScale(0.62, 0.62)
	local star = Theme.shape(press, "star", 30)
	star.Position, star.ZIndex = UDim2.fromScale(0.84, 0.14), 4
	local ring = new("UIStroke", press, {
		Color = Color.Accent,
		Thickness = 5,
		Enabled = false,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
	press:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0.5, 0)
	local name = Theme.label(road, Journey.nameOf(chapter.unlocks[1]), 17, {
		AnchorPoint = Vector2.new(0.5, 0),
	})
	local note =
		Theme.label(road, if chapter.level == 0 then "Start" else `Level {chapter.level}`, 13, {
			AnchorPoint = Vector2.new(0.5, 0),
		})
	stones[index] = {
		chapter = chapter,
		plate = plate,
		icon = icon,
		star = star,
		ring = ring,
		name = name,
		note = note,
		pair = pairOf(chapter),
	}
	Theme.onScreen(function(_, compact)
		local size = if compact then 60 else 84
		local x = (index - 0.5) / count
		-- the road winds a little
		local y = (if compact then 40 else 62)
			+ (if index % 2 == 0 then 1 else -1) * (if compact then 6 else 12)
		press.Size = UDim2.fromOffset(size, size)
		press.Position = UDim2.new(x, 0, 0, y)
		star.Size = UDim2.fromOffset(size * 0.4, size * 0.4)
		name.Position = UDim2.new(x, 0, 0, y + size / 2 + 6)
		name.Size = UDim2.new(1 / count, 0, 0, 18)
		name.TextSize = if compact then 13 else 17
		note.Position = UDim2.new(x, 0, 0, y + size / 2 + (if compact then 21 else 25))
		note.Size = UDim2.new(1 / count, 0, 0, 14)
		note.TextSize = if compact then 11 else 13
	end)
end

draw = function()
	if not state or not window.shown() then
		return
	end
	local next_ = math.min(state.best + 1, #Config.Camps)
	local all = state.best >= #Config.Camps
	for _, stone in stones do
		local level = stone.chapter.level
		local won, now = level <= state.best, level == next_ and not all
		stone.plate.tint(if won or now then stone.pair else Theme.Pair.Slate)
		stone.icon.ImageTransparency = if won or now then 0 else 0.35
		stone.star.Visible = won
		if now ~= stone.calls then
			stone.calls = now
			if now then
				stone.call:Play()
			else
				stone.call:Cancel()
			end
		end
		stone.ring.Enabled = level == (chosen or next_)
		stone.name.TextColor3 = if won or now then WHITE else Color.Muted
		stone.note.TextColor3 = if now then Color.Accent else Color.Muted
		stone.note.Text = if now then "Next" elseif level == 0 then "Start" else `Level {level}`
	end
	local level = chosen or next_
	local chapter = Journey.chapter(level) :: Journey.Chapter
	local won = level <= state.best
	card.plate.tint(if won then Theme.Pair.Green else Theme.Pair.Blue)
	card.title.Text = if level == 0 then "The start" else Journey.campName(level)
	card.line.Text = (if won then "Unlocked: " else "Unlocks: ") .. Journey.words(level)
	card.hint.Text = if won or #chapter.ready == 0
		then (if won then "Beaten! Weapons are in the shop." else "Bring your clones and charge!")
		elseif
			Rules.overSea(level)
		then `Have these first. A boat costs {Config.BoatPrice} coins each way.`
		else "Have these first. Buy them at home or in town."
	local missing = Journey.missing(state.levels, level)
	local gifts = if won or #chapter.ready == 0 then giftsOf(chapter) else {}
	for index, pill in needs do
		local need = chapter.ready[index]
		local gift = gifts[index]
		pill.plate.frame.Visible = gift ~= nil or (need ~= nil and not won)
		if gift then
			pill.plate.tint(pairOf(chapter))
			Theme.setIcon(pill.icon, gift.icon)
			pill.word.Text, pill.count.Text = gift.word, ""
			pill.icon.Position = UDim2.new(0.5, 0, 0, pill.icon.Size.Y.Offset / 2 + 5)
			continue
		end
		pill.icon.Position = UDim2.new(0.5, -22, 0, pill.icon.Size.Y.Offset / 2 + 5)
		if need and not won then
			local have = state.levels[need.upgrade]
			local done = have >= need.level
			pill.plate.tint(
				if done
					then Theme.Pair.Green
					elseif missing and missing.upgrade == need.upgrade then Theme.Pair.Gold
					else Theme.Pair.Slate
			)
			Theme.setIcon(pill.icon, (UPGRADE_ICONS :: any)[need.upgrade])
			pill.word.Text = (Config.Upgrades :: any)[need.upgrade].name
			pill.count.Text = `{math.min(have, need.level)}/{need.level}`
		end
	end
end

function PathWindow.start()
	window = Theme.window("Path", "Your path", Theme.Pair.Gold, 720, 440)
	local road = new("Frame", window.body, { BackgroundTransparency = 1 })
	local line = Theme.plate(road, Theme.Pair.Wood, 999, { AnchorPoint = Vector2.new(0, 0.5) })
	for index, chapter in Journey.Chapters do
		makeStone(road, index, chapter)
	end
	local plate = Theme.plate(window.body, Theme.Pair.Blue, 24, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
	})
	local left = { TextXAlignment = Enum.TextXAlignment.Left }
	card = {
		plate = plate,
		title = Theme.label(plate.face, "", 24, left),
		line = Theme.label(plate.face, "", 17, left),
		hint = Theme.text(plate.face, "", 14, {
			Font = Theme.Body,
			TextXAlignment = Enum.TextXAlignment.Left,
		}),
	}
	for index = 1, 5 do
		local pill = Theme.plate(plate.face, Theme.Pair.Slate, 13, { Visible = false })
		local icon = Theme.icon(pill.face, "army", 24)
		needs[index] = {
			plate = pill,
			icon = icon,
			word = Theme.label(pill.face, "", 13, { TextWrapped = true }),
			count = Theme.label(pill.face, "", 20),
		}
	end
	Theme.onScreen(function(_, compact)
		local high = if compact then 112 else 178
		road.Size = UDim2.new(1, 0, 0, high)
		road.Position = UDim2.fromOffset(0, if compact then 4 else 10)
		line.frame.Position = UDim2.new(1 / 12, 0, 0, if compact then 40 else 62)
		line.frame.Size = UDim2.new(10 / 12, 0, 0, if compact then 16 else 24)
		plate.frame.Size = UDim2.new(1, 0, 1, -high - (if compact then 8 else 16))
		local pad = if compact then 12 else 18
		card.title.Position = UDim2.fromOffset(pad, if compact then 6 else 12)
		card.title.Size = UDim2.new(1, -pad * 2, 0, 26)
		card.title.TextSize = if compact then 18 else 24
		card.line.Position = UDim2.fromOffset(pad, if compact then 28 else 40)
		card.line.Size = UDim2.new(1, -pad * 2, 0, 20)
		card.line.TextSize = if compact then 14 else 17
		-- a phone has no row left for it: there it stands beside the title
		card.hint.Position = if compact then UDim2.new(0.3, 0, 0, 10) else UDim2.fromOffset(pad, 63)
		card.hint.Size = if compact
			then UDim2.new(0.7, -pad, 0, 16)
			else UDim2.new(1, -pad * 2, 0, 16)
		card.hint.TextXAlignment = if compact
			then Enum.TextXAlignment.Right
			else Enum.TextXAlignment.Left
		card.hint.TextSize = if compact then 11 else 14
		-- 24 outside, 3 of outline and a gap of 8 leave 13 for the tiles inside
		local tall = if compact then 62 else 88
		for index, pill in needs do
			pill.plate.frame.Size = UDim2.new(1 / 5, -9.6, 0, tall)
			pill.plate.frame.Position =
				UDim2.new((index - 1) / 5, 8 - (index - 1) * 1.6, 1, -tall - 8)
			local size = if compact then 20 else 28
			pill.icon.Size = UDim2.fromOffset(size, size)
			pill.count.Position = UDim2.new(0.5, -2, 0, 5)
			pill.count.Size = UDim2.fromOffset(44, size)
			pill.count.TextSize = if compact then 15 else 20
			pill.word.Position = UDim2.fromOffset(4, size + 5)
			pill.word.Size = UDim2.new(1, -8, 1, -size - 10)
			pill.word.TextSize = if compact then 11 else 14
		end
		draw()
	end)
	for _, stone in stones do -- the next one calls
		stone.call = TweenService:Create(
			new("UIScale", stone.icon, {}),
			TweenInfo.new(0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ Scale = 1.18 }
		)
	end
end

function PathWindow.toggle()
	chosen = nil
	window.toggle()
	draw()
end

function PathWindow.update(now: any)
	state = now
	draw()
end

return PathWindow
