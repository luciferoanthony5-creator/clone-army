--!strict
-- The game: joins players, homes, clones, camps and money together. Clients only ask (Act);
-- every price, distance and cooldown is checked here.
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Wire = require(ReplicatedStorage.Shared.Wire)
local Army = require(script.Army)
require(script.Beasts)
local Camps = require(script.Camps)
local Data = require(script.Data)
local Valley = require(script.Valley)

type Session = {
	profile: Rules.Profile,
	home: Model,
	homeAt: CFrame, -- its middle; -Z is the open front
	units: { [number]: Army.Unit }, -- by clone id
	down: { [number]: number }, -- clone id -> when it is healed
	dirty: boolean,
	swungAt: number,
	budget: number, -- requests left this second
}

local sessions: { [Player]: Session } = {}
local freeHomes: { Model } = {}

local act, state, fx = Wire.get("Act"), Wire.get("State"), Wire.get("Fx")

local function tell(player: Player, name: string, data: any?)
	fx:FireClient(player, name, data)
end

local function upgradeValue(name: string, level: number): string
	local upgrade = (Config.Upgrades :: any)[name]
	if upgrade.values then
		return tostring(upgrade.values[math.min(level + 1, #upgrade.values)])
	elseif name == "Training" then
		return `+{math.round(Config.TrainingStep * level * 100)}%`
	end
	return tostring(Config.Sword.damage + Config.Sword.step * level)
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
		table.insert(clones, {
			id = clone.id,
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
	local carrying = Camps.carriedBy(player) ~= nil
	local goal, text, level = Rules.goal(profile, carrying)
	state:FireClient(player, {
		coins = math.floor(profile.coins),
		income = Rules.income(profile),
		clones = clones,
		army = Rules.slots(profile, "army"),
		work = Rules.slots(profile, "work"),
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
				then `{upgrade.name}\n{upgradeValue(name, now)} (best)`
				else `{upgrade.name}\n{upgradeValue(name, now)} > {upgradeValue(name, now + 1)}\n{price} coins`
		end
	end
	local machine = session.home:FindFirstChild("Machine")
	local label = machine and machine:FindFirstChild("Text", true) :: TextLabel?
	if label then
		label.Text = `CLONE YOURSELF\n{prices.Brawler} coins`
	end
end

local function benchFor(session: Session, clone: Rules.Clone): (number, number)
	local index = 0
	for _, other in session.profile.clones do
		if other.job == "work" then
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

-- Makes the units in the world match the profile: adds missing ones, moves workers to benches.
local function muster(player: Player, session: Session, from: Vector3?)
	local wanted = {}
	for _, clone in session.profile.clones do
		wanted[clone.id] = true
		local unit = session.units[clone.id]
		local working = clone.job == "work"
		if unit and unit.working ~= working then
			Army.remove(unit, "swap")
			unit = nil :: any
		end
		if unit and working then
			unit.x, unit.z = benchFor(session, clone)
		elseif not unit and not session.down[clone.id] then
			local hp, damage = Rules.cloneStats(session.profile, clone)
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
		tell(player, "Say", "Go home to clone yourself")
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

local function buyUpgrade(player: Player, session: Session, name: string)
	if not atHome(player, session, 4) then
		return
	end
	local ok, problem = Rules.buyUpgrade(session.profile, name)
	if not ok then
		tell(player, "No", problem)
		return
	end
	if name == "Training" then
		for _, clone in session.profile.clones do
			local unit = session.units[clone.id]
			if unit then
				local share = unit.hp / unit.maxHp
				unit.maxHp, unit.damage = Rules.cloneStats(session.profile, clone)
				unit.hp = unit.maxHp * share
			end
		end
	end
	session.dirty = true
	tell(player, "Upgraded", name)
end

local function swing(player: Player, session: Session, direction: any)
	local leader = Army.leaders[player]
	if
		typeof(direction) ~= "Vector3"
		or direction ~= direction
		or not leader.alive
		or Camps.carriedBy(player)
	then
		return
	end
	local flat = Vector3.new(direction.X, 0, direction.Z)
	local now = os.clock()
	if
		flat.Magnitude < 0.01
		or flat.Magnitude > 1e6
		or now - session.swungAt < Config.Sword.cooldown * 0.9
	then
		return
	end
	session.swungAt = now
	flat = flat.Unit
	local damage = Rules.swordDamage(session.profile)
	local hits = {}
	for _, unit in Army.inFront(player, flat.X, flat.Z, Config.Sword.range) do
		if not unit.boss then
			unit.x += flat.X * 2
			unit.z += flat.Z * 2
		end
		table.insert(hits, { x = unit.x, z = unit.z, damage = damage, big = unit.boss })
		Army.hurt(unit, damage, player)
	end
	if #hits > 0 then
		tell(player, "Hits", hits)
	end
end

local ORDERS = { follow = true, charge = true, retreat = true }

local ACTIONS: { [string]: (Player, Session, any, any) -> () } = {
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
			tell(player, "No", "Clones swap jobs at home")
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
			session.dirty = true
		end
	end,
	Swing = swing,
	Volume = function(_, session, name, value)
		Rules.setVolume(session.profile, name, value)
	end,
	Drop = function(player)
		Camps.drop(player)
	end,
}

act.OnServerEvent:Connect(function(player: Player, name: any, a: any, b: any)
	local session = sessions[player]
	local action = if type(name) == "string" then ACTIONS[name] else nil
	if session and action and session.budget > 0 then
		session.budget -= 1
		action(player, session, a, b)
	end
end)

Army.onDamage = function(unit, by)
	if by and unit.camp and not unit.chase then
		unit.camp.fighters[by] = true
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
		session.dirty = true
		tell(by, "Kill", { x = unit.x, z = unit.z, coins = coins, boss = unit.boss })
	end
	Camps.knockedOut(unit)
end

Army.onPlayerHit = function(player, damage)
	local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if human then
		human:TakeDamage(damage)
		tell(player, "Hurt", damage)
		Camps.carrierHit(player)
	end
end

Camps.onCleared = function(camp, player)
	local session = sessions[player]
	if session then
		local coins = (Config.Camps :: any)[camp.level].clear
		session.profile.coins += coins
		local first = camp.level > session.profile.best
		session.profile.best = math.max(session.profile.best, camp.level)
		session.dirty = true
		local unlocked = nil
		for kind, info in Config.Kinds :: any do
			if first and info.unlock == camp.level then
				unlocked = kind
			end
		end
		tell(player, "Cleared", {
			level = camp.level,
			coins = coins,
			first = first,
			unlocked = unlocked,
			camp = camp.model.Name,
		})
	end
end

Camps.onGrabbed = function(camp, player)
	local session = sessions[player]
	if session then
		Army.leaders[player].order = "follow" -- hands are full, so the clones stay close and cover
		session.dirty = true
		tell(player, "Grabbed", Camps.podName(camp))
	end
end

Camps.onDropped = function(camp, player)
	local session = sessions[player]
	if session then
		session.dirty = true
		tell(player, "Dropped", Camps.podName(camp))
	end
end

local function deliver(player: Player, session: Session, camp: Camps.Camp)
	local name = Camps.podName(camp)
	local kind, mut = Camps.finish(camp)
	session.profile.pods += 1
	local clone = Rules.addClone(session.profile, kind, mut)
	local coins = 0
	if not clone then -- no room: it is worth twice what selling it would bring
		coins = Rules.sellValue({ id = 0, kind = kind, mut = mut, job = "army" }) * 2
		session.profile.coins += coins
	end
	muster(player, session, Vector3.new(Army.leaders[player].x, 0, Army.leaders[player].z))
	fx:FireAllClients("Opened", {
		user = player.UserId,
		name = name,
		mut = mut,
		coins = coins,
		x = Army.leaders[player].x,
		z = Army.leaders[player].z,
	})
end

local function giveSword(character: Model)
	local hand = (
		character:WaitForChild("RightHand", 5) or character:FindFirstChild("Right Arm")
	) :: BasePart?
	if not hand then
		return
	end
	local sword = Instance.new("Model")
	sword.Name = "Sword"
	local function piece(size: Vector3, at: CFrame, color: Color3, material: Enum.Material)
		local made = Instance.new("Part")
		made.Size, made.Color, made.Material = size, color, material
		made.CanCollide, made.CanQuery, made.CanTouch, made.Massless = false, false, false, true
		made.CFrame = (hand :: BasePart).CFrame * at
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = hand, made
		weld.Parent = made
		made.Parent = sword
	end
	piece(
		Vector3.new(0.35, 0.35, 1.2),
		CFrame.new(0, -0.3, 0),
		Color3.fromRGB(96, 62, 40),
		Enum.Material.Wood
	)
	piece(
		Vector3.new(1.3, 0.3, 0.35),
		CFrame.new(0, -0.3, -0.7),
		Color3.fromRGB(250, 200, 60),
		Enum.Material.Metal
	)
	piece(
		Vector3.new(0.55, 0.18, 3.6),
		CFrame.new(0, -0.3, -2.6),
		Color3.fromRGB(225, 232, 240),
		Enum.Material.Metal
	)
	sword.Parent = character
end

local function onCharacter(player: Player, character: Model)
	local session = sessions[player]
	local human = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not session or not human then
		return
	end
	human.WalkSpeed = Config.WalkSpeed
	human.MaxSlopeAngle = Config.SteepestWalk
	task.wait()
	local start = session.home:FindFirstChild("Start") :: BasePart
	character:PivotTo(start.CFrame * CFrame.new(0, 4, 0) * CFrame.Angles(0, math.pi, 0))
	task.spawn(pcall, player.RequestStreamAroundAsync, player, start.Position, 5) -- the home loads first
	giveSword(character)
	human.Died:Connect(function()
		Camps.drop(player)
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
		swungAt = 0,
		budget = 40,
	}
	Army.leaders[player] = {
		player = player,
		x = session.homeAt.X,
		z = session.homeAt.Z,
		dirX = session.homeAt.LookVector.X,
		dirZ = session.homeAt.LookVector.Z,
		order = "follow",
		alive = false,
	}
	sessions[player] = session
	local owner = (home:FindFirstChild("Gate") :: Instance):FindFirstChild(
			"Text",
			true
		) :: TextLabel
	owner.Text = player.DisplayName .. "'s army"
	muster(player, session)
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		onCharacter(player, player.Character)
	end
end

local function leave(player: Player)
	Camps.drop(player)
	local session = sessions[player]
	if session then
		sessions[player] = nil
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
	home: Model
)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.MaxActivationDistance = 13
	prompt.RequiresLineOfSight = false
	prompt.Parent = on
	prompt.Triggered:Connect(function(player)
		local session = sessions[player]
		if session and session.home == home then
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
		"Clone yourself",
		"Clone Machine",
		function(player, session)
			buyClone(player, session, "Brawler")
		end,
		home
	)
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
Camps.start()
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
	local near, chased = Army.danger(player, Config.Danger)
	local speed
	if Camps.carriedBy(player) then
		speed = if chased then Config.CarrySpeed else Config.CarryFree
	else
		speed = if near then Config.WalkSpeed else Config.RunSpeed
	end
	if human.WalkSpeed ~= speed then
		human.WalkSpeed = speed
	end
end

local second, paceAt = 0, 0
while true do
	local dt = math.min(task.wait(Config.Tick), 0.3)
	Army.readLeaders()
	Army.step(dt)
	Camps.step()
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
		local camp = Camps.carriedBy(player)
		if camp and atHome(player, session, 0) then
			deliver(player, session, camp)
		end
		for id, at in session.down do
			if os.clock() >= at then
				session.down[id] = nil
				muster(player, session)
			end
		end
		if tick then
			session.budget = 40
			local income = Rules.income(session.profile)
			if income > 0 or next(session.down) then
				session.profile.coins += income
				session.dirty = true
			end
		end
		if session.dirty then
			session.dirty = false
			push(player, session)
		end
	end
end
