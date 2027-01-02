--!strict
-- Raids: the closed places behind the gates of the beasts. Eggs of strong camps are the keys. Up to four players
-- go in together; soldiers fill the free places. Rooms open one after the other, the beast waits in the last one,
-- and whoever carries its egg through the exit in time wins for everybody.
-- A place lies far out beyond the sea, in the same server; each is built when it is first needed and used again.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Army = require(script.Parent.Army)
local Camps = require(script.Parent.Camps)
local Valley = require(script.Parent.Valley)

type Place = { model: Model, at: CFrame, doors: { Part }, run: Run? }
export type Run = {
	beast: string,
	place: Place,
	members: { [Player]: number }, -- how often each has fallen
	room: number, -- the last one is the beast's
	wave: number,
	left: number, -- enemies still standing in it
	egg: Camps.Camp?,
	began: number,
	till: number?, -- the place falls in then
	over: boolean?,
}
type Gate = {
	beast: string,
	model: Model,
	at: Vector3,
	starter: Player?,
	waiting: { Player },
	goes: number, -- when the raid begins
	said: string,
}

local Dungeon = {}
Dungeon.gates = {} :: { Gate }
-- Set by the game.
Dungeon.tell = function(_player: Player, _name: string, _data: any?) end
Dungeon.profile = function(_player: Player): Rules.Profile?
	return nil
end
Dungeon.rest = function(_player: Player) end -- its soldiers are all up again, at its side
Dungeon.onWon = function(_player: Player, _beast: string, _seconds: number) end
Dungeon.onChange = function(_player: Player) end -- its screen has to be told

local of: { [Player]: Run } = {}
local places: { Place } = {}

local WALL, MOSS, FLOOR =
	Color3.fromRGB(112, 118, 104), Color3.fromRGB(96, 142, 78), Color3.fromRGB(128, 126, 108)
local SLIME = Color3.fromRGB(122, 220, 92)
local WOOD = Color3.fromRGB(104, 72, 46)
local HIGH = 46

local function block(model: Instance, name: string, size: Vector3, at: CFrame, color: Color3): Part
	local made = Instance.new("Part")
	made.Name, made.Size, made.CFrame, made.Color = name, size, at, color
	made.Anchored = true
	made.Material = Enum.Material.SmoothPlastic
	made.TopSurface, made.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	made.Parent = model
	return made
end

-- Where the middle of a room lies, counted along the place, and how long and wide it is.
local function roomAt(index: number): (number, number, number)
	local rule = Config.Raid
	if index > #rule.rooms then
		return rule.long * (#rule.rooms - 0.5) + rule.boss / 2, rule.boss, rule.boss
	end
	return rule.long * (index - 1), rule.long, rule.wide
end

local function exitAt(): number
	local middle, long = roomAt(#Config.Raid.rooms + 1)
	return middle + long / 2 + Config.Raid.out
end

-- A hall of rooms in a row along its own +X, with a door after each, and the way out at the end.
local function build(index: number): Place
	local rule = Config.Raid
	local side, column = if index % 2 == 1 then 1 else -1, (index - 1) // 2
	local at = CFrame.new(-1900 + column * 1000, rule.high, side * (Config.Deep + 350))
	local model = Instance.new("Model")
	model.Name = "Raid" .. index
	local doors = {}
	local random = Random.new(index)
	local function section(middle: number, long: number, wide: number)
		local floor =
			block(model, "Floor", Vector3.new(long, 2, wide), at * CFrame.new(middle, -1, 0), FLOOR)
		floor.Material = Enum.Material.Cobblestone
		CollectionService:AddTag(floor, "Floor")
		for way = -1, 1, 2 do
			block(
				model,
				"Wall",
				Vector3.new(long, HIGH, 4),
				at * CFrame.new(middle, HIGH / 2 - 2, way * (wide / 2 + 2)),
				WALL
			).Material =
				Enum.Material.Slate
			for off = -long / 2 + 12, long / 2 - 6, 24 do
				local foot = at * CFrame.new(middle + off, 0, way * (wide / 2 - 1))
				block(
					model,
					"Pillar",
					Vector3.new(5, HIGH, 4),
					foot * CFrame.new(0, HIGH / 2 - 2, way),
					MOSS
				)
				local torch = block(
					model,
					"Torch",
					Vector3.new(1, 2, 1),
					foot * CFrame.new(0, 11, -way * 1.6),
					SLIME
				)
				torch.Material, torch.CanCollide, torch.CastShadow =
					Enum.Material.Neon, false, false
				local light = Instance.new("PointLight")
				light.Color, light.Range, light.Brightness = SLIME, 20, 1.2
				light.Parent = torch
				local vine = Vector3.new(1.4, random:NextNumber(8, 20), 0.6)
				block(
					model,
					"Vine",
					vine,
					foot * CFrame.new(9, HIGH - 4 - vine.Y / 2, way * 0.6),
					MOSS
				).CanCollide =
					false
			end
		end
	end
	-- a wall across with a gap in the middle; with a door in it, or open, or closed for good
	local function across(x: number, wide: number, gap: number)
		for way = -1, 1, 2 do
			local long = (wide - gap) / 2
			block(
				model,
				"Wall",
				Vector3.new(4, HIGH, long),
				at * CFrame.new(x, HIGH / 2 - 2, way * (gap / 2 + long / 2)),
				WALL
			).Material =
				Enum.Material.Slate
		end
		if gap > 0 then
			local door = block(
				model,
				"Door",
				Vector3.new(3, HIGH, gap),
				at * CFrame.new(x, HIGH / 2 - 2, 0),
				WOOD
			)
			door.Material = Enum.Material.WoodPlanks
			door:SetAttribute("Shut", door.CFrame)
			table.insert(doors, door)
		end
	end
	for each = 1, #rule.rooms + 1 do
		local middle, long, wide = roomAt(each)
		section(middle, long, wide)
		across(middle + long / 2, if each == #rule.rooms then rule.boss else wide, rule.gap)
	end
	across(-rule.long / 2, rule.wide, 0)
	section(exitAt() - rule.out / 2 + 6, rule.out + 12, rule.gap)
	block(
		model,
		"End",
		Vector3.new(4, HIGH, rule.gap),
		at * CFrame.new(exitAt() + 12, HIGH / 2 - 2, 0),
		WALL
	)
	local glow = block(
		model,
		"Exit",
		Vector3.new(1, 14, rule.gap - 2),
		at * CFrame.new(exitAt(), 7, 0),
		Color3.fromRGB(255, 224, 130)
	)
	glow.Material, glow.Transparency, glow.CanCollide = Enum.Material.Neon, 0.45, false
	Valley.label(glow, "Title", 10, UDim2.fromScale(10, 2.4), "WAY OUT")
	local middle = roomAt(#rule.rooms + 1)
	-- what the egg needs of a camp: where it stands
	local stand = block(
		model,
		"Pod",
		Vector3.new(6, 1.4, 6),
		at * CFrame.new(middle, 0.7, 0),
		Color3.fromRGB(40, 42, 58)
	)
	stand.CanCollide = false
	local leave = block(
		model,
		"Leave",
		Vector3.new(1, 9, 8),
		at * CFrame.new(-rule.long / 2 + 3, 4.5, 0),
		Color3.fromRGB(255, 224, 130)
	)
	leave.Material, leave.Transparency, leave.CanCollide = Enum.Material.Neon, 0.5, false
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText = "Leave", "Raid"
	prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = 1, 10, false
	prompt.Parent = leave
	prompt.Triggered:Connect(function(player)
		if of[player] then
			Dungeon.leave(player, true)
		end
	end)
	model.Parent = workspace
	return { model = model, at = at, doors = doors, run = nil }
end

local function freePlace(): Place?
	for index = 1, Config.Raid.most do
		local place = places[index]
		if not place then
			place = build(index)
			places[index] = place
		end
		if not place.run then
			return place
		end
	end
	return nil
end

-- Brings a player and the soldiers who came along to a spot.
function Dungeon.goTo(player: Player, at: Vector3, face: Vector3)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not root then
		return
	end
	Camps.drop(player)
	root.Anchored = true -- until the ground there has loaded
	character:PivotTo(CFrame.lookAlong(at + Vector3.new(0, 6, 0), face))
	pcall(player.RequestStreamAroundAsync, player, at, 8)
	task.wait(0.3)
	root.Anchored = false
	for _, unit in Army.units do
		if unit.owner == player and not unit.working then
			unit.x, unit.z = at.X + math.random(-6, 6), at.Z + math.random(-6, 6)
			unit.target, unit.way = nil, nil
		end
	end
end

function Dungeon.of(player: Player): Run?
	return of[player]
end

local function say(run: Run, name: string, data: any?)
	for player in run.members do
		Dungeon.tell(player, name, data)
	end
end

local function changed(run: Run)
	for player in run.members do
		Dungeon.onChange(player)
	end
end

local function open(door: Part)
	door.CanCollide = false
	TweenService:Create(
		door,
		TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ CFrame = (door:GetAttribute("Shut") :: CFrame) * CFrame.new(0, -HIGH, 0) }
	):Play()
end

-- Lets a wave of a room in; the beast is the only one of its room.
local function enter(run: Run, index: number, wave: number)
	run.room, run.wave = index, wave
	local rule = Config.Raid
	local middle, long, wide = roomAt(index)
	local at = run.place.at * CFrame.new(middle, 0, 0)
	-- what its enemies need of a camp: see Army
	local ghost = {
		run = run,
		level = rule.level,
		state = "raid",
		x = at.X,
		z = at.Z,
		hitAt = {},
		fighters = {},
	}
	run.left = 0
	local function add(fields: any)
		fields.camp, fields.level = ghost, rule.level
		fields.speed = fields.speed or Config.GuardSpeed
		Army.add(fields)
		run.left += 1
	end
	if index > #rule.rooms then
		local boss = (Config.Dungeons :: any)[run.beast]
		add({
			kind = "Brawler",
			folk = "Dark",
			boss = true,
			beast = run.beast,
			scale = (Config.Camps :: any)[#Config.Camps].boss.scale,
			rate = 1.6,
			hp = boss.hp,
			damage = boss.damage,
			x = at.X + long / 5,
			z = at.Z,
		})
	else
		local all, count = {}, 0
		for _, group in rule.rooms[index].waves[wave] do
			for _ = 1, group.count do
				table.insert(all, group)
			end
		end
		for _, group in all do
			local stats = Rules.guardStats(rule.level, group.kind)
			local row = count % 2
			local across = (count // 2 + 0.5) / math.ceil(#all / 2) - 0.5
			count += 1
			add({
				kind = group.kind,
				folk = group.folk,
				scale = group.scale or 1,
				hp = stats.hp * group.hp * rule.hp,
				damage = stats.damage * group.damage * rule.damage,
				x = at.X + long * (0.1 + row * 0.2),
				z = at.Z + across * (wide - 16),
			})
		end
	end
	changed(run)
end

local function finish(run: Run)
	run.over = true
	for _, unit in table.clone(Army.units) do
		if unit.camp and (unit.camp.run == run) then
			Army.remove(unit, "left")
		end
	end
	if run.egg then
		Camps.forget(run.egg)
		run.egg = nil
	end
	run.place.run = nil
end

-- Takes a player out of the raid. `walk`: back to the gate; else the game puts them where they belong.
function Dungeon.leave(player: Player, walk: boolean?)
	local run = of[player]
	if not run then
		return
	end
	Camps.drop(player)
	of[player] = nil
	run.members[player] = nil
	if walk then
		for _, gate in Dungeon.gates do
			if gate.beast == run.beast then
				task.spawn(Dungeon.goTo, player, gate.at, -gate.model:GetPivot().LookVector)
			end
		end
	end
	Dungeon.onChange(player)
	if not next(run.members) and not run.over then
		finish(run)
	end
end

-- `from`: the room it begins with, for testers.
local function begin(beast: string, players: { Player }, from: number?): boolean
	local place = freePlace()
	if not place then
		return false
	end
	local first = math.clamp(from or 1, 1, #Config.Raid.rooms + 1)
	local middle, long = roomAt(first)
	local run: Run = {
		beast = beast,
		place = place,
		members = {},
		room = first,
		wave = 1,
		left = 0,
		began = os.clock(),
	}
	place.run = run
	for _, door in place.doors do
		door.CanCollide, door.CFrame = true, door:GetAttribute("Shut") :: CFrame
	end
	for _, player in players do
		run.members[player], of[player] = 0, run
	end
	for index, player in players do
		task.spawn(function()
			Dungeon.goTo(
				player,
				(place.at * CFrame.new(middle - long / 2 + 14, 0, (index - 2.5) * 7)).Position,
				Vector3.xAxis
			)
			Dungeon.rest(player)
		end)
	end
	say(run, "Raid", {
		title = string.upper(beast) .. "'S RAID",
		text = "Beat every room. Nobody else can come in",
	})
	enter(run, first, 1)
	return true
end
Dungeon.begin = begin

-- An enemy in a raid has fallen.
function Dungeon.knockedOut(unit: Army.Unit)
	local run: Run = unit.camp.run
	if run.over then
		return
	end
	run.left -= 1
	if run.left > 0 then
		changed(run)
		return
	end
	local room = Config.Raid.rooms[run.room]
	if room and run.wave < #room.waves then
		local index, wave = run.room, run.wave + 1
		run.left = #room.waves[wave] -- nobody is counted before they are here
		task.delay(Config.Raid.between, function()
			if not run.over and run.room == index then
				enter(run, index, wave)
			end
		end)
		return
	end
	open(run.place.doors[run.room])
	if run.room <= #Config.Raid.rooms then
		for player in run.members do
			Dungeon.rest(player)
		end
		local last = run.room == #Config.Raid.rooms
		say(run, "Raid", {
			title = if last then string.upper(run.beast) else "ROOM CLEARED!",
			text = if last
				then "is waiting behind the last door"
				else `Next: {Config.Raid.rooms[run.room + 1].name}`,
		})
		enter(run, run.room + 1, 1)
		return
	end
	run.till = os.clock() + Config.Raid.seconds
	local middle = roomAt(run.room)
	run.egg = Camps.crate({
		model = run.place.model,
		level = Config.Raid.level,
		frame = run.place.at * CFrame.new(middle, 0, 0) * CFrame.Angles(0, math.pi / 2, 0),
		mut = (Config.Dungeons :: any)[run.beast].prize,
		run = run,
		fighters = table.clone(run.members),
	})
	say(run, "Raid", { title = "IT IS FALLING IN!", text = "Grab his egg and run to the way out" })
	changed(run)
end

-- Whether a carrier stands in the way out.
function Dungeon.isOut(player: Player): boolean
	local run, leader = of[player], Army.leaders[player]
	return run ~= nil and leader ~= nil and leader.x > run.place.at.X + exitAt() - 3
end

local function home(run: Run)
	local members = table.clone(run.members)
	finish(run)
	for player in members do
		Dungeon.leave(player, true)
	end
end

function Dungeon.won(run: Run)
	local seconds = os.clock() - run.began
	local members = table.clone(run.members)
	home(run)
	task.delay(0.8, function() -- once they stand at the gate
		for player in members do
			if player.Parent then
				Dungeon.onWon(player, run.beast, seconds)
			end
		end
	end)
end

-- A player in a raid has fallen: they get up again at the last door, or are out.
function Dungeon.fell(player: Player)
	local run = of[player]
	if run then
		run.members[player] += 1
		local left = Config.Raid.up - run.members[player]
		if left < 0 then
			Dungeon.leave(player)
			Dungeon.tell(player, "Raid", {
				title = "OUT!",
				text = "You fell too often. Get stronger and come back",
				bad = true,
			})
		else
			Dungeon.tell(player, "Raid", {
				title = "YOU FELL!",
				text = if left > 0
					then `{left} more {if left == 1 then "try" else "tries"} after this one`
					else "This is your last try",
				bad = true,
			})
		end
	end
end

-- Where a new character of a player in a raid stands.
function Dungeon.spot(player: Player): CFrame?
	local run = of[player]
	if not run then
		return nil
	end
	local middle, long = roomAt(run.room)
	return run.place.at
		* CFrame.new(middle - long / 2 + 8, 4, 0)
		* CFrame.Angles(0, -math.pi / 2, 0)
end

-- What the screen says during a raid.
function Dungeon.text(player: Player): string?
	local run = of[player]
	if not run then
		return nil
	elseif run.till then
		return `Carry the egg out! {math.max(0, math.ceil(run.till - os.clock()))} s`
	elseif run.room > #Config.Raid.rooms then
		return `Beat {run.beast}!`
	end
	local room = Config.Raid.rooms[run.room]
	return `{run.room}/{#Config.Raid.rooms} {room.name}: wave {run.wave}/{#room.waves}, {run.left} left`
end

-- The gates ---------------------------------------------------------------------------------

local function price(player: Player, beast: string): (number, number)
	local profile = Dungeon.profile(player)
	return if profile then profile.keys else 0,
		if profile then Rules.raidPrice(profile, beast) else 0
end

local function start(gate: Gate)
	local starter = gate.starter :: Player
	local party = {}
	for _, player in gate.waiting do
		local leader = Army.leaders[player]
		if
			leader
			and leader.alive
			and not of[player]
			and Army.distance(leader.x, leader.z, gate.at.X, gate.at.Z) < 90
		then
			table.insert(party, player)
		end
	end
	gate.starter, gate.waiting = nil, {}
	local profile = Dungeon.profile(starter)
	if not profile or not table.find(party, starter) then
		return -- the one with the eggs has gone: it costs nothing
	end
	local cost = Rules.raidPrice(profile, gate.beast)
	if profile.keys < cost then
		return
	elseif begin(gate.beast, party) then
		profile.keys -= cost
		Dungeon.onChange(starter)
	else
		Dungeon.tell(starter, "No", "Every raid is full, try again in a minute")
	end
end

local function press(gate: Gate, player: Player)
	if of[player] then
		return
	elseif gate.starter == player then
		start(gate)
	elseif gate.starter then
		if not table.find(gate.waiting, player) and #gate.waiting < Config.Raid.players then
			table.insert(gate.waiting, player)
			Dungeon.tell(player, "Say", "You are in! Stay close to the gate")
		end
	else
		local have, need = price(player, gate.beast)
		if have < need then
			Dungeon.tell(
				player,
				"No",
				`Carry {need - have} more eggs of level {Config.Raid.key} or higher to this gate`
			)
			return
		end
		gate.starter, gate.waiting, gate.goes = player, { player }, os.clock() + Config.Raid.wait
		Dungeon.tell(player, "Say", "Friends can join now. Press again to start at once")
	end
end

-- Whether a carrier stands at a gate with an egg that counts there.
function Dungeon.takes(player: Player, camp: Camps.Camp): boolean
	local leader = Army.leaders[player]
	if camp.level < Config.Raid.key or not leader then
		return false
	end
	for _, gate in Dungeon.gates do
		if Army.distance(leader.x, leader.z, gate.at.X, gate.at.Z) < Config.Raid.near then
			return true
		end
	end
	return false
end

function Dungeon.start()
	for beast, model in Camps.gates do
		local at = model:GetPivot()
		local gate: Gate = {
			beast = beast,
			model = model,
			at = (at * CFrame.new(0, 0, 8)).Position,
			waiting = {},
			goes = 0,
			said = "",
		}
		local stand = model:FindFirstChild("Pod") :: BasePart
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText, prompt.ObjectText = "Start or join", beast .. "'s raid"
		prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight =
			0.3, 16, false
		prompt.Parent = stand
		prompt.Triggered:Connect(function(player)
			press(gate, player)
		end)
		table.insert(Dungeon.gates, gate)
	end
end

function Dungeon.step()
	local now = os.clock()
	for _, gate in Dungeon.gates do
		if gate.starter and now >= gate.goes then
			start(gate)
		end
		local words = if gate.starter
			then `{#gate.waiting}/{Config.Raid.players} raiders, starts in {math.max(
				0,
				math.ceil(gate.goes - now)
			)} s`
			else `Bring eggs of level {Config.Raid.key} or higher`
		if words ~= gate.said then
			gate.said = words
			local sign = gate.model:FindFirstChild("Sign")
			local label = sign and sign:FindFirstChild("Text", true) :: TextLabel?
			if label then
				label.Text = `{string.upper(gate.beast)}'S RAID\n{words}`
			end
		end
	end
	for _, place in places do
		local run = place.run
		if run and run.till then
			if now >= run.till then
				say(run, "Raid", {
					title = "TOO LATE!",
					text = "His egg is buried. Be faster next time",
					bad = true,
				})
				home(run)
			elseif math.floor(run.till - now) ~= math.floor(run.till - now + Config.Tick) then
				changed(run) -- the seconds on the screen
			end
		end
	end
end

return Dungeon
