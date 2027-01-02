--!strict
-- The hit counter at the side of the screen: how many hits in a row, how well they are mixed, and what
-- the player just did ("Launch!", "Double knockout!"). The higher it climbs, the more the blade glows.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Gear = require(game:GetService("ReplicatedStorage").Shared.Gear)
local Powers = require(game:GetService("ReplicatedStorage").Shared.Powers)
local Theme = require(script.Parent.Theme)

local Streak = {}
Streak.onRank = function(_rank: number, _color: Color3) end
Streak.full = false -- the finishing move is ready

-- points: what a row is worth from here on. Each hit brings one, a kind not used lately three more.
local RANKS = {
	{ words = "NICE", points = 8, color = Color3.fromRGB(140, 222, 255) },
	{ words = "GREAT", points = 20, color = Color3.fromRGB(110, 235, 120) },
	{ words = "WILD", points = 38, color = Color3.fromRGB(255, 224, 92) },
	{ words = "FIERCE", points = 60, color = Color3.fromRGB(255, 150, 60) },
	{ words = "SAVAGE", points = 90, color = Color3.fromRGB(255, 92, 92) },
	{ words = "UNSTOPPABLE", points = 130, color = Color3.fromRGB(214, 120, 255) },
}
local KNOCKOUTS = { [2] = "DOUBLE KNOCKOUT!", [3] = "TRIPLE KNOCKOUT!", [4] = "MEGA KNOCKOUT!" }

local holder: any, count: any, word: any, title: any, meter: any, calls: any
local countScale: any, titleScale: any
local hits, points, rank, lastAt, popAt, rankAt = 0, 0, 0, -9, -9, -9
local recent: { string } = {}
local downs, downAt = 0, -9
local shown = 0
local total, best = 0, 9 -- damage in this row; the longest row of this visit, from ten on

function Streak.count(): number
	return hits
end

-- A short word for something special, one under the other.
function Streak.call(words: string, color: Color3)
	shown += 1
	local label = Theme.label(calls, words, 20, {
		Size = UDim2.new(1, 0, 0, 24),
		TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Right,
		LayoutOrder = -shown,
	})
	local scale = Theme.new("UIScale", label, { Scale = 1.5 })
	local begun = os.clock()
	local link: RBXScriptConnection
	link = RunService.PreRender:Connect(function()
		local age = os.clock() - begun
		if age > 1.3 or not label.Parent then
			link:Disconnect()
			label:Destroy()
			return
		end
		scale.Scale = 1 + 0.5 * math.max(0, 1 - age / 0.15)
		label.TextTransparency = math.clamp((age - 0.9) / 0.4, 0, 1)
		label:FindFirstChildOfClass("UIStroke").Transparency = label.TextTransparency
	end)
	local all = calls:GetChildren()
	if #all > 5 then -- the layout and four words
		for _, each in all do
			if each:IsA("TextLabel") and each.LayoutOrder >= -shown + 4 then
				each:Destroy()
			end
		end
	end
end

-- kind: what sort of hit it was, for the mixing.
function Streak.hit(kind: string, number: number, damage: number)
	local now = os.clock()
	if now - lastAt > Powers.Streak.keep then
		hits, points, rank, total = 0, 0, 0, 0
		table.clear(recent)
	end
	lastAt, popAt = now, now
	hits += number
	total += damage
	local fresh = not table.find(recent, kind)
	points += 1 + (if fresh then 3 else 0)
	table.insert(recent, kind)
	if #recent > 4 then
		table.remove(recent, 1)
	end
	local reached = 0
	for index, each in RANKS do
		if points >= each.points then
			reached = index
		end
	end
	if reached > rank then
		rank, rankAt = reached, now
		title.Text = RANKS[rank].words
		title.TextColor3 = RANKS[rank].color
		Streak.onRank(rank, RANKS[rank].color)
	end
end

-- Hurt: the row goes on, but the rank falls by one.
function Streak.hurt()
	if rank > 0 then
		rank -= 1
		points = if rank > 0 then RANKS[rank].points else 0
		title.Text = if rank > 0 then RANKS[rank].words else ""
		title.TextColor3 = if rank > 0 then RANKS[rank].color else Color3.new(1, 1, 1)
	end
end

-- with: the kind of hit that did it.
local WITH = {
	slam = "SLAM KNOCKOUT!",
	spike = "SPIKE KNOCKOUT!",
	air = "AIR KNOCKOUT!",
	up = "UPPERCUT KNOCKOUT!",
	heavy = "HEAVY KNOCKOUT!",
	dash = "DASH KNOCKOUT!",
	leap = "LEAP KNOCKOUT!",
	stab = "STAB KNOCKOUT!",
}
function Streak.knockout(with: string)
	local now = os.clock()
	downs = if now - downAt < 1.6 then downs + 1 else 1
	downAt = now
	local words = KNOCKOUTS[math.min(downs, 4)]
	if words then
		Streak.call(words, Color3.fromRGB(255, 206, 40))
	elseif WITH[with] then
		Streak.call(WITH[with], Color3.fromRGB(255, 236, 170))
	end
end

-- The weapon glows with the row; a full finishing move makes the whole body glow.
local blade: Highlight? = nil
local aura: ParticleEmitter? = nil
local dressed: Model? = nil
local function glow(now: number)
	local character = Players.LocalPlayer.Character
	local gear = Gear.of(character)
	if gear ~= dressed then
		if blade then
			blade:Destroy()
			blade = nil
		end
		dressed = gear
	end
	local strong = if hits >= 5 and now - lastAt < Powers.Streak.keep
		then math.min(hits / 40, 1)
		else 0
	if gear and strong > 0 then
		local on = blade or Instance.new("Highlight")
		on.DepthMode = Enum.HighlightDepthMode.Occluded
		local color = if rank > 0 then RANKS[rank].color else Color3.new(1, 1, 1)
		on.FillColor, on.OutlineColor = color, color
		on.FillTransparency = 0.95 - strong * 0.35 + math.sin(now * 9) * 0.05
		on.OutlineTransparency = 0.7 - strong * 0.6
		on.Parent = gear
		blade = on
	elseif blade then
		blade:Destroy()
		blade = nil
	end
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if aura and aura.Parent ~= root then
		aura:Destroy()
		aura = nil
	end
	if root and not aura then
		local made = Instance.new("ParticleEmitter")
		made.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		made.Color = ColorSequence.new(Color3.fromRGB(255, 226, 90), Color3.fromRGB(255, 138, 20))
		made.LightEmission = 0.8
		made.Size = NumberSequence.new(0.7, 0)
		made.Speed = NumberRange.new(3, 6)
		made.EmissionDirection = Enum.NormalId.Top
		made.SpreadAngle = Vector2.new(12, 12)
		made.Lifetime = NumberRange.new(0.5, 0.9)
		made.Rate = 16
		made.LockedToPart = true
		made.Shape = Enum.ParticleEmitterShape.Cylinder
		made.Enabled = false
		made.Parent = root
		aura = made
	end
	if aura then
		aura.Enabled = Streak.full
	end
end

-- The row is over: what it was worth, and whether it was the longest so far.
local function finish()
	if hits >= 5 then
		Streak.call(`{hits} HITS, {total} DAMAGE`, Color3.new(1, 1, 1))
		if hits > best then
			best = hits
			Streak.call("NEW BEST ROW!", Color3.fromRGB(255, 206, 40))
		end
	end
	hits, points, rank, total = 0, 0, 0, 0
end

local function step()
	local now, still = os.clock(), GuiService.ReducedMotionEnabled
	if hits > 0 and now - lastAt > Powers.Streak.keep then
		finish()
	end
	local left = 1 - (now - lastAt) / Powers.Streak.keep
	count.Text = tostring(hits) -- before it shows, or the old number is seen for a moment
	holder.Visible = hits >= 2 and left > 0
	glow(now)
	if not holder.Visible then
		return
	end
	local color = if rank > 0 then RANKS[rank].color else Color3.new(1, 1, 1)
	count.TextColor3 = color
	word.TextColor3 = color
	meter.Size = UDim2.new(math.clamp(left, 0, 1), 0, 0, 5)
	meter.BackgroundColor3 = color
	local pop = math.max(0, 1 - (now - popAt) / 0.14)
	countScale.Scale = 1 + (if still then 0 else pop * (0.25 + math.min(hits, 60) / 130))
	count.Rotation = if still then 0 else math.sin(now * 50) * pop * math.min(hits / 5, 9)
	title.Visible = rank > 0
	titleScale.Scale = 1 + (if still then 0 else math.max(0, 1 - (now - rankAt) / 0.25) * 0.9)
end

function Streak.start(gui: Instance)
	holder = Theme.new("Frame", gui, {
		Name = "Streak",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(230, 104),
		Visible = false,
	})
	Theme.fits(holder)
	local right = { TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0) }
	local function label(words: string, size: number, x: number, y: number): any
		return Theme.label(holder, words, size, {
			TextXAlignment = right.TextXAlignment,
			AnchorPoint = right.AnchorPoint,
			Position = UDim2.new(1, x, 0, y),
			Size = UDim2.new(1, x, 0, size + 4),
		})
	end
	count, word = label("0", 54, -58, 0), label("HITS", 20, 0, 28)
	title = label("", 25, 0, 58)
	countScale, titleScale = Theme.new("UIScale", count, {}), Theme.new("UIScale", title, {})
	local back = Theme.new("Frame", holder, {
		BackgroundColor3 = Theme.Color.Outline,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 91),
		Size = UDim2.fromOffset(150, 5),
	})
	Theme.round(back, 3)
	meter = Theme.new(
		"Frame",
		back,
		{ AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0) }
	)
	Theme.round(meter, 3)
	calls = Theme.new("Frame", gui, {
		Name = "Calls",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(300, 110),
	})
	Theme.fits(calls)
	Theme.new("UIListLayout", calls, {
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
	Theme.onScreen(function(scale, compact)
		-- under Roblox's own player list on a computer, left of the familiars' button on a phone
		holder.Position = if compact then UDim2.new(1, -136, 0, 4) else UDim2.new(1, -20, 0.3, 0)
		calls.Position = if compact
			then UDim2.new(1, -196, 0, 4 + 104 * scale)
			else UDim2.new(1, -20, 0.3, 110 * scale)
	end)
	RunService.PreRender:Connect(step)
end

return Streak
