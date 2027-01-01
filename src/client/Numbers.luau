--!strict
-- The numbers that fly off whoever is hit. Each starts white, flies along the blow, turns red and sinks; fast hits on
-- one enemy also add up over its head. One loop moves them all.
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")

local Theme = require(script.Parent.Theme)

type Number = {
	gui: BillboardGui,
	label: TextLabel,
	scale: UIScale,
	at: Vector3,
	speed: Vector3,
	born: number,
	life: number,
	pop: number, -- how big it starts
	fall: number,
	burst: boolean?,
	from: Color3?, -- turns red from this colour on its way
}
type Total = { sum: number, count: number, till: number, number: Number?, at: Vector3 }

local Numbers = {}
local GOLD, RED = Color3.fromRGB(255, 206, 40), Color3.fromRGB(255, 52, 52)
local BLUE, GREEN = Color3.fromRGB(130, 206, 255), Color3.fromRGB(110, 235, 120)
local MOST = 36 -- at once; the oldest go first
local alive: { Number } = {}
local totals: { [any]: Total } = {}
local fan = 0

local function make(words: string, at: Vector3, tall: number, color: Color3, life: number): Number
	if #alive >= MOST then
		(table.remove(alive, 1) :: any).gui.Parent:Destroy()
	end
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(tall * 4, tall)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 130
	gui.LightInfluence = 0
	local spot = Instance.new("Attachment")
	spot.WorldPosition = at
	spot.Parent = workspace.Terrain
	gui.Parent = spot
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Theme.Heavy
	label.TextScaled = true
	label.Text = words
	label.TextColor3 = color
	label.Parent = gui
	Theme.outline(label, 2.5)
	local scale = Instance.new("UIScale")
	scale.Parent = label
	label.AnchorPoint, label.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	local number: Number = {
		gui = gui,
		label = label,
		scale = scale,
		at = at,
		speed = Vector3.zero,
		born = os.clock(),
		life = life,
		pop = 1.5,
		fall = 34,
	}
	table.insert(alive, number)
	return number
end

-- way: where the blow goes.
export type Hit = {
	key: any, -- who was hit
	damage: number,
	at: Vector3,
	way: Vector3,
	last: boolean?, -- of a row
	crit: boolean?,
	kill: boolean?,
	strong: number, -- the damage next to a plain hit: 1 as much
}
function Numbers.hit(hit: Hit)
	local size = math.clamp(1.25 + (hit.strong - 1) * 0.45, 1.05, 2.6)
	local color = Color3.new(1, 1, 1)
	if hit.crit then
		size, color = size * 1.25, GOLD
	elseif hit.last then
		size *= 1.12
	end
	if hit.kill then
		size *= 1.25
	end
	fan = (fan + 1) % 5 -- each a little further round than the last, so they do not cover each other
	local number = make(
		tostring(hit.damage) .. (if hit.crit then "!" else ""),
		hit.at + Vector3.yAxis * (fan % 2) * 0.8,
		size,
		color,
		1
	)
	number.from = color
	number.pop = if hit.crit or hit.last or hit.kill then 2.3 else 1.6
	number.speed = CFrame.Angles(0, (fan - 2) * 0.42, 0) * hit.way * 8 + Vector3.yAxis * (11 + fan)
	number.fall = 27
	number.burst = hit.kill
	-- the sum over the head
	local now = os.clock()
	local total = totals[hit.key]
	if not total or now > total.till then
		total = { sum = 0, count = 0, till = 0, number = nil, at = hit.at }
		totals[hit.key] = total
	end
	total.sum += hit.damage
	total.count += 1
	total.till, total.at = now + 1.3, hit.at
	if total.count >= 3 then
		local shown = total.number
		if not shown or not shown.gui.Parent or now - shown.born > shown.life then
			shown = make("", hit.at, 1.5, GOLD, 1.4)
			shown.fall = 0
			total.number = shown
		end
		shown.at = hit.at + Vector3.yAxis * 4.5
		shown.born, shown.pop = now, 1.35
		shown.label.Text = tostring(total.sum)
		shown.label.TextColor3 = Color3.new(1, 1, 1):Lerp(GOLD, math.min(1, total.count / 8))
	end
end

local function float(words: string, at: Vector3, size: number, color: Color3)
	local number = make(words, at, size, color, 0.8)
	fan = (fan + 1) % 5
	number.speed = Vector3.new((fan - 2) * 3, 9, (math.random() - 0.5) * 6)
	number.fall = 16
	number.pop = 1.3
	return number
end

function Numbers.hurt(damage: number, at: Vector3, share: number)
	float(`-{math.ceil(damage)}`, at, 1.2 + math.min(share, 0.4) * 2.4, RED).pop = 2
end

function Numbers.heal(amount: number, at: Vector3)
	float(`+{math.ceil(amount)}`, at, 1.1, GREEN)
end

function Numbers.clones(damage: number, at: Vector3)
	float(tostring(damage), at, 0.85, BLUE)
end

function Numbers.words(words: string, at: Vector3, color: Color3, size: number?)
	local number = float(words, at, size or 1.5, color)
	number.pop, number.life = 1.9, 1
end

-- The number of a last hit breaks into its own digits.
local function shatter(number: Number)
	local words = number.label.Text
	for index = 1, math.max(#words, 4) do
		local letter = (index - 1) % #words + 1
		local angle = index / math.max(#words, 4) * math.pi * 2
		local bit =
			make(string.sub(words, letter, letter), number.at, 1, number.label.TextColor3, 0.4)
		bit.speed = Vector3.new(math.cos(angle) * 10, 6 + math.random() * 6, math.sin(angle) * 10)
	end
end

RunService.PreRender:Connect(function(dt)
	local now, still = os.clock(), GuiService.ReducedMotionEnabled
	for index = #alive, 1, -1 do
		local number = alive[index]
		local age = now - number.born
		if age > number.life then
			table.remove(alive, index)
			local spot = number.gui.Parent
			if spot then
				spot:Destroy()
			end
			if number.burst and not still then
				number.burst = nil
				shatter(number)
			end
			continue
		end
		number.speed -= Vector3.yAxis * number.fall * dt
		number.at += number.speed * dt * (if still then 0.3 else 1)
		local spot = number.gui.Parent :: Attachment
		spot.WorldPosition = number.at
		local grow = if age < 0.16 and not still
			then number.pop + (1 - number.pop) * (age / 0.16)
			else 1
		local fade = math.clamp((age - number.life * 0.65) / (number.life * 0.35), 0, 1)
		if number.from then
			number.label.TextColor3 = number.from:Lerp(RED, math.clamp((age - 0.22) / 0.33, 0, 1))
		end
		number.scale.Scale = grow * (1 - fade * 0.4)
		number.label.TextTransparency = fade
		local edge = number.label:FindFirstChildOfClass("UIStroke")
		if edge then
			edge.Transparency = fade
		end
	end
	for key, total in totals do
		if now > total.till + 1 then
			totals[key] = nil
		end
	end
end)

return Numbers
