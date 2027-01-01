--!strict
-- The game: joins players, homes, clones, camps and money together. Clients only ask (Act);
-- every price, distance and cooldown is checked here.
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Journey = require(ReplicatedStorage.Shared.Journey)
local Powers = require(ReplicatedStorage.Shared.Powers)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Wire = require(ReplicatedStorage.Shared.Wire)
local Army = require(script.Army)
require(script.Beasts)
local Boats = require(script.Boats)
local Camps = require(script.Camps)
local Data = require(script.Data)
local Dress = require(script.Dress)
local Dungeon = require(script.Dungeon)
local Fight = require(script.Fight)
local Land = require(script.Land)
local March = require(script.March)
local Tester = require(script.Tester)
local Valley = require(script.Valley)

type Session = {
	profile: Rules.Profile,
	home: Model,
	homeAt: CFrame, -- its middle; -Z is the open front
	units: { [number]: Army.Unit }, -- by clone id
	down: { [number]: number }, -- clone id -> when it is healed
	dirty: boolean,
	fight: Fight.State,
	budget: number, -- requests left this second
	hatching: boolean, -- one egg at a time
	own: Rules.Profile?, -- their real save, while a tester lends everybody everything
	fellInArena: boolean?,
}

local sessions: { [Player]: Session } = {}
-- Screens that asked for all units while the save was still loading. They ask only until they hear of
-- their coins, so without this they would never learn of the guards that already stand in the camps.
local waiting: { [Player]: boolean } = {}
local freeHomes: { Model } = {}

local act, state, fx = Wire.get("Act"), Wire.get("State"), Wire.get("Fx")

local function tell(player: Player, name: string, data: any?)
	fx:FireClient(player, name, data)
end

local function atHome(player: Player, session: Session, margin: number): boolean
	local leader = Army.leaders[player]
	if not leader or not leader.alive then
		return false
	end
	local half = Config.HomeSize / 2 + margin
	local at = session.homeAt:PointToObjectSpace(Vector3.new(leader.x, 0, leader.z))
	return math.abs(at.X) < half and math.abs(at.Z) < half
end

local function push(player: Player, session: Session)
	local profile = session.profile
	local clones = {}
	for _, clone in profile.clones do
		local down = session.down[clone.id]
		local hp, damage = Rules.cloneStats(clone)
		local _, train = Rules.trainStep(clone)
		table.insert(clones, {
			id = clone.id,
			level = Rules.level(clone),
			hp = hp,
			hit = math.round(damage),
			train = train, -- nil: trained to the end
			kind = clone.kind,
			mut = clone.mut,
			job = clone.job,
			down = if down then math.max(0, math.ceil(down - os.clock())) else nil,
			sell = Rules.sellValue(clone),
		})
	end
	local prices, upgrades = {}, {}
	for kind in Config.Kinds :: any do
		prices[kind] = if Rules.unlocked(profile, kind) then Rules.clonePrice(profile, kind) else -1
	end
	for name in Config.Upgrades :: any do
		upgrades[name] = Rules.upgradePrice(profile, name) or -1
	end
	local carried = Camps.carriedBy(player)
	local carrying = carried ~= nil
	player:SetAttribute("Carrying", carrying or nil) -- the others see full hands
	local goal, text, level = Rules.goal(profile, carrying, carried and carried.level)
	local raid = Dungeon.text(player)
	if raid then
		goal, text = "none", raid
	end
	local level_, levelPart = Rules.level(profile)
	state:FireClient(player, {
		coins = math.floor(profile.coins),
		hit = Rules.swordDamage(profile) * Powers.plain(profile.style, session.fight.hand).mult, -- a plain hit now
		level = level_,
		levelPart = levelPart,
		mastery = profile.mastery,
		clones = clones,
		room = Rules.room(profile),
		prices = prices,
		upgrades = upgrades,
		best = profile.best,
		carrying = carrying,
		order = Army.leaders[player].order,
		goal = goal,
		goalText = text,
		goalLevel = level,
		home = session.home.Name,
		volume = profile.volume,
		style = profile.style,
		ult = profile.ult,
		ults = profile.ults,
		classes = profile.classes,
		levels = profile.levels,
	})
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		(stats:FindFirstChild("Clones") :: IntValue).Value = #profile.clones;
		(stats:FindFirstChild("Pods") :: IntValue).Value = profile.pods
	end
	-- the stands in the home always show what the next step costs and gives
	for name, upgrade in Config.Upgrades :: any do
		local stand = session.home:FindFirstChild("Stand_" .. name)
		local label = stand and stand:FindFirstChild("Text", true) :: TextLabel?
		if label then
			local now = profile.levels[name]
			local price = upgrades[name]
			label.Text = if price < 0
				then `{upgrade.name}\n{Rules.upgradeValue(name, now)} (best)`
				else `{upgrade.name}\n{Rules.upgradeValue(name, now)} > {Rules.upgradeValue(
					name,
					now + 1
				)}\n{price} coins`
		end
	end
	local machine = session.home:FindFirstChild("Machine")
	local label = machine and machine:FindFirstChild("Text", true) :: TextLabel?
	if label then
		label.Text = `NEW SOLDIER\n{prices.Brawler} coins`
	end
end

-- Whoever stays at home stands by the benches.
local function benchFor(session: Session, clone: Rules.Clone): (number, number)
	local index = 0
	for _, other in session.profile.clones do
		if other.job == "home" then
			index += 1
			if other.id == clone.id then
				break
			end
		end
	end
	local bench = session.home:FindFirstChild("Bench" .. index) :: BasePart?
	local at = if bench then bench.CFrame * CFrame.new(-2.4, 0, 0) else session.homeAt
	return at.X, at.Z
end

-- Makes the units in the world match the profile: adds missing ones, moves those at home to the benches.
local function muster(player: Player, session: Session, from: Vector3?)
	local leader = Army.leaders[player]
	if Dungeon.of(player) and leader then -- in a raid they get up where their player is
		from = Vector3.new(leader.x, 0, leader.z)
	end
	local wanted = {}
	for _, clone in session.profile.clones do
		wanted[clone.id] = true
		local unit = session.units[clone.id]
		local working = clone.job == "home"
		if unit and unit.working ~= working then
			Army.remove(unit, "swap")
			unit = nil :: any
		end
		if unit and working then
			unit.x, unit.z = benchFor(session, clone)
		elseif not unit and not session.down[clone.id] then
			local hp, damage = Rules.cloneStats(clone)
			local out = from or (session.homeAt * CFrame.new(0, 0, 2)).Position
			local x, z = out.X + math.random(-3, 3), out.Z + math.random(-2, 2)
			if working then
				x, z = benchFor(session, clone)
			end
			session.units[clone.id] = Army.add({
				owner = player,
				cloneId = clone.id,
				kind = clone.kind,
				mut = clone.mut,
				hp = hp,
				damage = damage,
				x = x,
				z = z,
				working = working,
				turn = select(2, session.homeAt:ToOrientation()),
			})
		end
	end
	for id, unit in session.units do
		if not wanted[id] then
			Army.remove(unit, "swap")
			session.units[id] = nil
		end
	end
	session.dirty = true
end

local function buyClone(player: Player, session: Session, kind: string)
	if not atHome(player, session, 4) then
		tell(player, "Say", "Go home to get a soldier")
		return
	end
	local clone, problem = Rules.buyClone(session.profile, kind)
	if not clone then
		tell(player, "No", problem)
		return
	end
	local machine = session.home:FindFirstChild("Machine")
	local out = machine and machine:FindFirstChild("Out") :: BasePart?
	muster(player, session, out and out.Position)
	fx:FireAllClients("Cloned", { user = player.UserId, home = session.home.Name })
end

-- A soldier got stronger: as hurt as before, no more.
local function refit(session: Session, clone: Rules.Clone)
	local unit = session.units[clone.id]
	if unit then
		local share = unit.hp / unit.maxHp
		unit.maxHp, unit.damage = Rules.cloneStats(clone)
		unit.hp = unit.maxHp * share
	end
end

local function questDid(player: Player, session: Session)
	if Rules.questDid(session.profile) then
		session.dirty = true
		tell(player, "Quest", { done = true })
	end
end

local dressStyle: (Player, Session) -> ()
local takeHand: (Player, Session, any) -> ()

-- From anywhere: the shop window is in the menu (2027-01-01). The stands at home and in town sell the same.
local function buyUpgrade(player: Player, session: Session, name: string)
	local ok, problem = Rules.buyUpgrade(session.profile, name)
	if not ok then
		tell(player, "No", problem)
		return
	end
	if name == "Sword" and session.profile.style == "Wizard" then
		local before = session.profile.levels.Sword - 1
		if before // Config.Staffs.each ~= (before + 1) // Config.Staffs.each then
			dressStyle(player, session) -- a new staff
		end
	end
	session.dirty = true
	tell(player, "Upgraded", name)
end

local random = Random.new()

-- The egg is paid for and hatched at once in the save; everyone sees it shake first.
-- `nest`: the egg of the town; otherwise it is the one at home.
local function buyEgg(player: Player, session: Session, nest: Model?)
	if session.hatching or not (nest or atHome(player, session, 4)) then
		return
	end
	local got, problem = Rules.buyEgg(session.profile, random:NextNumber(), random:NextNumber())
	if not got then
		tell(player, "No", problem)
		return
	end
	session.hatching, session.dirty = true, true
	fx:FireAllClients("Egg", { nest = nest or session.home:FindFirstChild("Egg"), mut = got.mut })
	task.delay(Config.Egg.hatch, function()
		session.hatching = false
		if sessions[player] ~= session then
			return
		end
		local egg = nest or session.home:FindFirstChild("Egg") :: Model
		local at = egg:GetPivot().Position
		muster(player, session, at)
		fx:FireAllClients("Opened", {
			user = player.UserId,
			name = `{got.mut} {(Config.Kinds :: any)[got.kind].name}`,
			mut = got.mut,
			coins = got.coins,
			out = got.out,
			job = got.job,
			x = at.X,
			z = at.Z,
		})
	end)
end

local ORDERS = { follow = true, charge = true, retreat = true }

local ACTIONS: { [string]: (Player, Session, any, any, any) -> () } = {
	Ready = function(player, session)
		Army.sendAll(player)
		session.dirty = true
	end,
	Clone = function(player, session, kind)
		if type(kind) == "string" then
			buyClone(player, session, kind)
		end
	end,
	Upgrade = function(player, session, name)
		if type(name) == "string" then
			buyUpgrade(player, session, name)
		end
	end,
	Job = function(player, session, id, job)
		if not atHome(player, session, 4) then
			tell(player, "No", "Choose your soldiers at home")
			return
		end
		if type(id) == "number" and type(job) == "string" then
			local ok, problem = Rules.setJob(session.profile, id, job)
			if ok then
				muster(player, session)
			else
				tell(player, "No", problem)
			end
		end
	end,
	Train = function(player, session, id) -- from anywhere, like the shop
		if type(id) ~= "number" then
			return
		end
		local ok, problem = Rules.train(session.profile, id)
		if not ok then
			tell(player, "No", problem)
			return
		end
		for _, clone in session.profile.clones do
			if clone.id == id then
				refit(session, clone)
			end
		end
		session.dirty = true
		tell(player, "Trained", id)
	end,
	Sell = function(player, session, id)
		if type(id) == "number" and atHome(player, session, 4) then
			local value, problem = Rules.sell(session.profile, id)
			if value then
				session.down[id] = nil
				muster(player, session)
				tell(player, "Coins", value)
			else
				tell(player, "No", problem)
			end
		end
	end,
	Order = function(player, session, order)
		if type(order) == "string" and ORDERS[order] then
			Army.leaders[player].order = order
			player:SetAttribute("Order", order)
			session.dirty = true
		end
	end,
	Swing = function(player, session, direction, kind)
		Fight.swing(player, session.profile, session.fight, direction, kind)
	end,
	Move = function(player, session, slot, direction, aim)
		if not Rules.armed(session.profile) then
			return
		end
		takeHand(player, session, "weapon")
		Fight.move(player, session.profile, session.fight, slot, direction, aim)
	end,
	Dash = function(player, session, direction, slide, air)
		Fight.dash(player, session.fight, direction, slide == true, air == true)
	end,
	Block = function(player, session, on)
		Fight.block(player, session.fight, on == true)
	end,
	Pose = function(player, session, name, direction)
		Fight.pose(player, session.fight, name, direction)
	end,
	Ult = function(player, session, direction)
		if not Rules.armed(session.profile) then
			return
		end
		takeHand(player, session, "weapon")
		Fight.ult(player, session.profile, session.fight, direction)
	end,
	Hand = function(player, session, hand)
		takeHand(player, session, hand)
	end,
	BuyStyle = function(player, session, name)
		local ok, problem = Rules.buyStyle(session.profile, name)
		if not ok then
			tell(player, "No", problem)
			return
		end
		session.fight.hand = "weapon" -- in the hand at once, to be seen
		dressStyle(player, session)
		session.dirty = true
		tell(player, "Bought", name)
	end,
	Style = function(player, session, name)
		if session.profile.style == name then
			return
		elseif Rules.hasStyle(session.profile, name) then
			session.profile.style = name
			dressStyle(player, session)
			session.dirty = true
			tell(player, "Picked", Powers.Styles[name].name)
		else
			tell(player, "No", "Buy it in the shop first")
		end
	end,
	PickUlt = function(player, session, name)
		if Rules.hasUlt(session.profile, name) then
			session.profile.ult = name
			session.dirty = true
			tell(player, "Picked", Powers.Ults[name].name)
		else
			tell(
				player,
				"No",
				if Powers.Ults[name] and Powers.Ults[name].style
					then "It comes with its weapon, in the shop"
					else "Beat harder camps to unlock it"
			)
		end
	end,
	Test = function(player, session, line)
		if type(line) == "string" and #line < 200 then
			Tester.run(player, session, line)
		end
	end,
	Volume = function(_, session, name, value)
		Rules.setVolume(session.profile, name, value)
	end,
	Drop = function(player)
		Camps.drop(player)
	end,
}

act.OnServerEvent:Connect(function(player: Player, name: any, a: any, b: any, c: any)
	local session = sessions[player]
	local action = if type(name) == "string" then ACTIONS[name] else nil
	if session and action and session.budget > 0 then
		session.budget -= 1
		action(player, session, a, b, c)
	elseif name == "Ready" and not session then
		waiting[player] = true
	end
end)

Army.onDamage = function(unit, by)
	if by and unit.camp and not unit.chase then
		unit.camp.fighters[by] = true
	end
end

local function learn(player: Player, session: Session, xp: number)
	local level = Rules.addXp(session.profile, xp)
	session.dirty = true
	-- whoever came along learns as well, also one who was knocked out; who stays at home falls behind
	for _, clone in session.profile.clones do
		if clone.job == "army" then
			local now = Rules.addXp(clone, xp)
			if now then
				refit(session, clone)
				tell(player, "SoldierLevel", { id = clone.id, kind = clone.kind, level = now })
			end
		end
	end
	if level then -- the new health comes with setPace; a new level also heals
		local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if human and human.Health > 0 then
			human.MaxHealth = Rules.health(session.profile)
			human.Health = human.MaxHealth
		end
		tell(player, "Level", { level = level })
	end
end

Army.onKnockedOut = function(unit, by)
	if unit.owner then
		local session = sessions[unit.owner]
		if session and unit.cloneId then
			session.units[unit.cloneId] = nil
			session.down[unit.cloneId] = os.clock() + Config.RecoverSeconds
			session.dirty = true
		end
		return
	end
	local session = by and sessions[by]
	if by and session then
		local coins = (Config.Camps :: any)[unit.level].kill * (if unit.boss then 10 else 1)
		session.profile.coins += coins
		Fight.charge(
			session.profile,
			session.fight,
			if unit.boss then Powers.Gain.boss else Powers.Gain.guard
		)
		session.dirty = true
		local xp = Config.Level.guard[unit.level] * (if unit.boss then Config.Level.boss else 1)
		learn(by, session, xp)
		tell(by, "Kill", {
			id = unit.id,
			x = unit.x,
			z = unit.z,
			coins = coins,
			xp = xp,
			boss = unit.boss,
			own = Fight.landing == by, -- by the player's own hand, not a clone's
		})
	end
	if unit.camp.run then
		Dungeon.knockedOut(unit)
	else
		Camps.knockedOut(unit)
	end
end

Army.onLost = function(unit)
	local session = unit.owner and sessions[unit.owner]
	Army.remove(unit, "swap")
	if session and unit.cloneId then
		session.units[unit.cloneId] = nil
		muster(unit.owner :: Player, session)
	end
end

local warned: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
Army.onTooStrong = function(player, unit)
	local session = sessions[player]
	if not session or os.clock() - (warned[player] or -math.huge) < 25 then
		return
	end
	warned[player] = os.clock()
	local helped = false
	for _, mine in session.units do
		helped = helped or (not mine.working and Army.distance(mine.x, mine.z, unit.x, unit.z) < 60)
	end
	tell(
		player,
		"Say",
		if helped
			then "They heal too fast! Get better gear, more soldiers or friends"
			else "They heal too fast for you alone! Bring your soldiers"
	)
end

Army.onBroken = function(unit, left)
	fx:FireAllClients("Broken", { id = unit.id, x = unit.x, z = unit.z, left = left })
end

Fight.onRivalHit = function(player, damage, by, ult)
	local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if human and human.Health > 0 then
		local from = Army.leaders[by]
		damage = Fight.defend(player, damage, from, nil, by, ult)
		if damage <= 0 then
			return
		end
		human:TakeDamage(damage)
		tell(player, "Hurt", { damage = damage, x = from and from.x, z = from and from.z })
		Camps.carrierHit(player)
	end
end

Army.onPlayerHit = function(player, damage, by)
	local session = sessions[player]
	local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if by and session and Fight.parries(player, by) then
		return
	end
	-- a new character stands in the middle of the map for a moment, among guards, before it is home
	local fresh = session ~= nil and os.clock() < session.fight.freshUntil
	if human and session and not fresh and not Fight.isSafe(session.fight) then
		damage = Fight.defend(player, damage, by, by)
		if damage <= 0 then
			return
		end
		human:TakeDamage(damage)
		tell(player, "Hurt", { damage = damage, x = by and by.x, z = by and by.z })
		Camps.carrierHit(player)
	end
end

Camps.onCleared = function(camp, player)
	local session = sessions[player]
	if session then
		local beast = Camps.beastOf(camp)
		local coins = (Config.Camps :: any)[camp.level].clear
			* (if beast then Config.BeastPower[beast].share else 1)
		session.profile.coins += coins
		Fight.charge(session.profile, session.fight, Powers.Gain.camp)
		local first = camp.level > session.profile.best and Rules.counts(beast)
		if first then
			session.profile.best = camp.level
		end
		session.dirty = true
		tell(player, "Cleared", {
			level = camp.level,
			coins = coins,
			xp = Config.Level.clear[camp.level],
			first = first,
			unlocked = if first then Journey.words(camp.level) else nil,
			camp = camp.model.Name,
		})
		questDid(player, session)
		learn(player, session, Config.Level.clear[camp.level])
	end
end

Camps.onGrabbed = function(camp, player)
	local session = sessions[player]
	if session then
		session.dirty = true
		tell(player, "Grabbed", Camps.podName(camp))
	end
end

-- Nobody can take a new player's very first crate: their first soldier is in it.
Camps.isKept = function(player)
	local session = sessions[player]
	return session ~= nil and session.profile.step == "first"
end

Camps.onDropped = function(camp, player)
	local session = sessions[player]
	if session then
		session.dirty = true
		tell(player, "Dropped", Camps.podName(camp))
	end
end

-- A freed clone joins, or turns into coins where there is no room.
local function openCage(player: Player, session: Session, kind: string, mut: string)
	local mult = (Config.Mutations :: any)[mut].mult
	local clone = Rules.addClone(session.profile, kind, mut)
	local coins = 0
	if not clone then -- no room: it is worth twice what selling it would bring
		coins = Rules.sellValue({ kind = kind, mut = mut }) * 2
		session.profile.coins += coins
	end
	local leader = Army.leaders[player]
	muster(player, session, Vector3.new(leader.x, 0, leader.z))
	fx:FireAllClients("Opened", {
		user = player.UserId,
		name = (if mult == 1 then "" else mut .. " ") .. (Config.Kinds :: any)[kind].name,
		mut = mut,
		coins = coins,
		job = clone and clone.job,
		x = leader.x,
		z = leader.z,
	})
end

local function deliver(player: Player, session: Session, camp: Camps.Camp)
	local kind, mut = Camps.finish(camp)
	session.profile.pods += 1
	Fight.charge(session.profile, session.fight, Powers.Gain.cage)
	openCage(player, session, kind, mut)
	if Rules.startQuest(session.profile) then
		tell(player, "Quest", { done = false })
	end
end

-- What the class of a player puts on them: nothing as long as they have no weapon.
local function wear(player: Player, session: Session, character: Model)
	local profile, fight = session.profile, session.fight
	fight.hand = Rules.handFor(profile, fight.hand)
	player:SetAttribute("Hand", fight.hand)
	Dress.put(
		character,
		if Rules.armed(profile) then profile.style else nil,
		profile.levels.Sword,
		fight.hand ~= "weapon"
	)
end

-- Puts on the chosen class, at normal size.
dressStyle = function(player: Player, session: Session)
	local character = player.Character
	if character and character.Parent then
		session.fight.grow = 0
		if session.fight.size ~= 1 then
			session.fight.size = 1
			character:ScaleTo(1)
		end
		wear(player, session, character)
	end
end

-- The weapon from the back, fists, or nothing at all.
local function hand(player: Player, session: Session, wanted: any)
	local now = Rules.handFor(session.profile, wanted)
	if session.fight.hand ~= now then
		session.fight.hand = now
		player:SetAttribute("Hand", now)
		session.dirty = true
		dressStyle(player, session)
	end
end
takeHand = hand

local function onCharacter(player: Player, character: Model)
	local session = sessions[player]
	local human = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not session or not human then
		return
	end
	session.fight.size, session.fight.grow = 1, 0
	session.fight.freshUntil = os.clock() + Config.Duel.fresh
	player.DevEnableMouseLock = false -- Shift is the dash
	human.MaxHealth = Rules.health(session.profile)
	human.Health = human.MaxHealth
	human.WalkSpeed = Config.WalkSpeed
	human.MaxSlopeAngle = Config.SteepestWalk
	task.wait()
	local start = session.home:FindFirstChild("Start") :: BasePart
	local spot = start.CFrame * CFrame.new(0, 4, 0) * CFrame.Angles(0, math.pi, 0)
	if session.fellInArena then -- back at its gate, for another round
		session.fellInArena = nil
		spot = Valley.arenaGate() * CFrame.new(0, 4, 0)
	end
	spot = Dungeon.spot(player) or spot
	character:PivotTo(spot)
	task.spawn(pcall, player.RequestStreamAroundAsync, player, spot.Position, 5) -- what is there loads first
	wear(player, session, character)
	human.Died:Connect(function()
		local at = Army.leaders[player]
		session.fellInArena = at ~= nil and Rules.inArena(at.x, at.z)
		Camps.drop(player)
		Dungeon.fell(player)
	end)
end

local function join(player: Player)
	local profile = Data.load(player)
	local home = if profile then table.remove(freeHomes, 1) else nil
	if not profile or not home then
		return
	end
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, name in { "Clones", "Pods" } do
		local value = Instance.new("IntValue")
		value.Name = name
		value.Parent = stats
	end
	stats.Parent = player
	local session: Session = {
		profile = profile,
		home = home,
		homeAt = home:GetPivot(),
		units = {},
		down = {},
		dirty = true,
		fight = Fight.new(),
		budget = 40,
		hatching = false,
	}
	Tester.joined(player, session)
	Army.leaders[player] = {
		player = player,
		x = session.homeAt.X,
		z = session.homeAt.Z,
		dirX = session.homeAt.LookVector.X,
		dirZ = session.homeAt.LookVector.Z,
		order = "charge", -- soldiers fight what you fight
		gate = session.homeAt * CFrame.new(0, 0, -Config.HomeSize / 2 - 14),
		alive = false,
		up = 0,
		peak = 0,
		peakAt = 0,
	}
	player:SetAttribute("Hand", session.fight.hand)
	player:SetAttribute("Order", "charge")
	sessions[player] = session
	Fight.states[player] = session.fight
	local owner = (home:FindFirstChild("Gate") :: Instance):FindFirstChild(
			"Text",
			true
		) :: TextLabel
	owner.Text = player.DisplayName .. "'s camp"
	muster(player, session)
	if waiting[player] then
		waiting[player] = nil
		Army.sendAll(player)
	end
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		onCharacter(player, player.Character)
	end
end

local function leave(player: Player)
	Camps.drop(player)
	Dungeon.leave(player)
	waiting[player] = nil
	local session = sessions[player]
	if session then
		sessions[player] = nil
		Fight.states[player] = nil
		local owner = (session.home:FindFirstChild("Gate") :: Instance):FindFirstChild(
				"Text",
				true
			) :: TextLabel
		owner.Text = "FREE HOME"
		table.insert(freeHomes, session.home)
	end
	Data.close(player)
end

local function addPrompt(
	on: Instance,
	action: string,
	object: string,
	run: (Player, Session) -> (),
	home: Model? -- whose owner may use it; without one, everybody
)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.MaxActivationDistance = 13
	prompt.RequiresLineOfSight = false
	prompt.Parent = on
	prompt.Triggered:Connect(function(player)
		local session = sessions[player]
		if session and (not home or session.home == home) then
			run(player, session)
		end
	end)
end

-- Clones and guards never push or block a player.
PhysicsService:RegisterCollisionGroup("Units")
PhysicsService:CollisionGroupSetCollidable("Units", "Default", false)
PhysicsService:CollisionGroupSetCollidable("Units", "Units", false)
Army.start()
for index = 1, #Config.Homes do
	local home = (Valley.get():FindFirstChild("Homes") :: Instance):FindFirstChild(
			"Home" .. index
		) :: Model
	home:SetAttribute("At", home:GetPivot()) -- clients need it before the parts stream in
	table.insert(freeHomes, home)
	local machine = home:FindFirstChild("Machine") :: Model
	addPrompt(
		machine:FindFirstChild("Tray") or machine,
		"Get a soldier",
		"Clone Machine",
		function(player, session)
			buyClone(player, session, "Brawler")
		end,
		home
	)
	Valley.healthStand(home)
	addPrompt(
		Valley.egg(home, CFrame.new(-12, 0.5, -23), "egg_stripes"),
		"Open",
		"Mystery Egg",
		buyEgg,
		home
	)
	for name in Config.Gone do -- their stands are still in the saved place
		local stand = home:FindFirstChild("Stand_" .. name)
		if stand then
			stand:Destroy()
		end
	end
	for name, upgrade in Config.Upgrades :: any do
		addPrompt(
			home:FindFirstChild("Stand_" .. name) :: Instance,
			"Buy",
			upgrade.name,
			function(player, session)
				buyUpgrade(player, session, name)
			end,
			home
		)
	end
end
local town = Valley.get():FindFirstChild("Town") :: Model
local townEgg = Valley.egg(town, CFrame.new(20, 0.5, -8), "egg_star")
addPrompt(townEgg, "Open", "Mystery Egg", function(player, session)
	buyEgg(player, session, townEgg)
end)
local stall = town:FindFirstChild("market_stall") :: BasePart
local front = Instance.new("Attachment") -- met before the goods on the counter
front.CFrame = stall.PivotOffset * CFrame.new(0, 3, -17)
front.Parent = stall
addPrompt(front, "Open", "Weapon shop", function(player)
	tell(player, "Shop")
end)
for name in Config.Gone do
	local goods = town:FindFirstChild("Goods_" .. name)
	if goods then
		goods:Destroy()
	end
end
for name, upgrade in Config.Upgrades :: any do
	local goods = town:FindFirstChild("Goods_" .. name)
	if goods then
		local title = goods:FindFirstChildWhichIsA("TextLabel", true)
		if title then
			title.Text = upgrade.name -- the saved place may still have an older one
		end
		addPrompt(goods, "Buy", upgrade.name, function(player, session)
			buyUpgrade(player, session, name)
		end)
	end
end
Boats.tell = function(player, line)
	tell(player, "Say", line)
end
Boats.pay = function(player)
	local session = sessions[player]
	if not session then
		return false
	elseif session.profile.coins < Config.BoatPrice then
		tell(
			player,
			"No",
			`A boat costs {Config.BoatPrice} coins. You can swim, but your soldiers cannot!`
		)
		return false
	end
	session.profile.coins -= Config.BoatPrice
	session.dirty = true
	return true
end
Boats.start(Valley.get():FindFirstChild("Ground") :: Instance)
Camps.start()
Dungeon.tell = tell
Dungeon.profile = function(player)
	local session = sessions[player]
	return session and session.profile
end
Dungeon.onChange = function(player)
	local session = sessions[player]
	if session then
		session.dirty = true
	end
end
Dungeon.rest = function(player)
	local session = sessions[player]
	if session then
		session.down = {}
		for _, unit in session.units do
			unit.hp = unit.maxHp
		end
		muster(player, session)
	end
end
Dungeon.onWon = function(player, beast, seconds)
	local session = sessions[player]
	if session then
		local prize = Config.Dungeons[beast]
		local kinds = {}
		for kind in Config.Kinds :: any do
			if Rules.unlocked(session.profile, kind) then
				table.insert(kinds, kind)
			end
		end
		Rules.raidWon(session.profile, beast, seconds)
		session.profile.coins += prize.coins
		session.profile.pods += 1
		learn(player, session, prize.xp)
		tell(
			player,
			"RaidWon",
			{ beast = beast, coins = prize.coins, seconds = math.floor(seconds) }
		)
		openCage(player, session, kinds[math.random(#kinds)], prize.prize)
	end
end
Dungeon.start()
local walled = {}
for _, model in Camps.gates do
	table.insert(walled, { frame = model:GetPivot(), radius = Rules.campRadius(#Config.Camps) })
end
for _, home in freeHomes do
	local frame = home:GetPivot() * CFrame.Angles(0, math.pi, 0) -- a home's open front is -Z
	table.insert(walled, { frame = frame, radius = Config.HomeSize / 2 })
end
for _, camp in Camps.list do
	table.insert(walled, { frame = camp.frame, radius = Rules.campRadius(camp.level) })
end
March.start(walled)
Tester.start({
	session = function(player: Player): any
		return sessions[player]
	end,
	sessions = sessions,
	tell = tell,
	muster = muster,
	open = openCage,
	dress = dressStyle,
	egg = buyEgg,
})
Players.RespawnTime = 3
Players.PlayerAdded:Connect(join)
Players.PlayerRemoving:Connect(leave)
for _, player in Players:GetPlayers() do
	task.spawn(join, player)
end
if ServerScriptService:GetAttribute("RunTests") then
	require(script.Tests).run()
end

-- Out on the road everyone runs; near guards they walk, and with a cage they are slow while chased.
local function setPace(player: Player)
	local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not human then
		return
	end
	local most = Rules.health(sessions[player].profile)
	if human.Health > 0 and human.MaxHealth ~= most then -- upgraded: as hurt as before, no more
		local share = human.Health / human.MaxHealth
		human.MaxHealth = most
		human.Health = most * share
	end
	local near, chased = Army.danger(player, Config.Danger)
	near = near or sessions[player].fight.arena ~= nil -- in the arena they fight, not race
	local speed
	if Camps.carriedBy(player) then
		speed = if chased then Config.CarrySpeed else Config.CarryFree
	else
		speed = if near then Config.WalkSpeed else Config.RunSpeed
	end
	local fight = sessions[player].fight
	if fight.blockAt or os.clock() < fight.brokenUntil then
		speed *= 0.45
	end
	local root = human.RootPart
	local water = root and Land.water(root.Position.X, root.Position.Z)
	if root and water and root.Position.Y < water + 1.5 then
		speed = math.min(speed, Config.SwimSpeed)
	end
	if human.WalkSpeed ~= speed then
		human.WalkSpeed = speed
	end
end

local second, paceAt = 0, 0
while true do
	local dt = math.min(task.wait(Config.Tick), 0.3)
	Army.readLeaders()
	Boats.step()
	Army.step(dt)
	Camps.step()
	Dungeon.step()
	second += dt
	local tick = second >= 1
	if tick then
		second -= 1
	end
	local paced = os.clock() > paceAt
	if paced then
		paceAt = os.clock() + 0.3
	end
	for player, session in sessions do
		if paced then
			setPace(player)
		end
		Fight.step(player, session.profile, session.fight, dt)
		local camp = Camps.carriedBy(player)
		Army.leaders[player].carrying = camp ~= nil
		if camp and camp.run then
			if Dungeon.isOut(player) then
				Dungeon.won(camp.run)
			end
		elseif camp and atHome(player, session, 0) then
			deliver(player, session, camp)
		elseif camp and Dungeon.takes(player, camp) then
			Camps.finish(camp)
			session.profile.keys += 1
			session.profile.pods += 1
			session.dirty = true
			tell(player, "Key", { keys = session.profile.keys })
		end
		for id, at in session.down do
			if os.clock() >= at then
				session.down[id] = nil
				muster(player, session)
			end
		end
		if tick then
			session.budget = 40
			if next(session.down) then
				session.dirty = true -- the time until they are back
			end
		end
		if session.dirty then
			session.dirty = false
			push(player, session)
		end
	end
end
