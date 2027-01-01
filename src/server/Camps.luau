--!strict
-- Camps and their frozen pods. A camp goes: guarded -> open (guards beaten, pod can be grabbed)
-- -> carried (on a player's back, chasers after them) -> either taken home or dropped -> reset.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Ground = require(ReplicatedStorage.Shared.Ground)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Army = require(script.Parent.Army)
local Valley = require(script.Parent.Valley)

export type Camp = {
	model: Model,
	level: number,
	x: number,
	z: number,
	frame: CFrame, -- its middle; +Z is the open front
	state: string, -- "guarded" | "open" | "carried" | "dropped" | "empty"
	guards: number,
	fighters: { [Player]: boolean },
	hitAt: { [Player]: number }, -- when each player, or a clone of theirs, last hit a guard: see Army
	kind: string,
	mut: string,
	pod: Model?,
	carrier: Player?,
	dropped: Player?, -- whose crate lies on the ground
	hitsLeft: number,
	safeUntil: number,
	beast: number?, -- which of Config.Beasts lives here
	at: number, -- when the state times out
	run: any, -- the raid its crate belongs to: see Dungeon
}

local Camps = {}
Camps.list = {} :: { Camp }
Camps.gates = {} :: { [string]: Model } -- places of beasts that wait behind a gate: see Dungeon
Camps.onCleared = function(_camp: Camp, _player: Player) end
Camps.onGrabbed = function(_camp: Camp, _player: Player) end
Camps.onDropped = function(_camp: Camp, _player: Player) end

local random = Random.new()

local function pick(list: { any }): any
	return list[random:NextInteger(1, #list)]
end

local function block(
	model: Model,
	name: string,
	size: Vector3,
	at: CFrame,
	color: Color3,
	material: Enum.Material?,
	see: number?
): Part
	local made = Instance.new("Part")
	made.Name = name
	made.Size = size
	made.CFrame = at
	made.Color = color
	made.Material = material or Enum.Material.SmoothPlastic
	made.Transparency = see or 0
	made.CanCollide = false
	made.CanTouch = false
	made.Massless = true
	made.Anchored = true
	made.Parent = model
	return made
end

function Camps.podName(camp: Camp): string
	local mult = (Config.Mutations :: any)[camp.mut].mult
	return if mult == 1 then camp.kind else `{camp.mut} {camp.kind} x{mult}`
end

local function makePod(camp: Camp): Model
	local model = Instance.new("Model")
	model.Name = "FrozenPod"
	model:SetAttribute("Mut", camp.mut)
	local color = (Config.Mutations :: any)[camp.mut].color
	-- a wooden cage with a gold lock, the owner's pick from options/pods.png
	local wood, bar = Color3.fromRGB(142, 98, 60), Color3.fromRGB(150, 160, 185)
	local base = block(model, "Base", Vector3.new(4.4, 0.6, 4.4), CFrame.new(0, 0.3, 0), wood)
	block(model, "Roof", Vector3.new(4.4, 0.6, 4.4), CFrame.new(0, 6.5, 0), wood)
	for turn = 0, 3 do
		local side = CFrame.Angles(0, turn * math.pi / 2, 0)
		local post = wood:Lerp(Color3.new(), 0.2)
		block(model, "Post", Vector3.new(0.6, 5.7, 0.6), side * CFrame.new(1.9, 3.4, 1.9), post)
		for each = -1, 1 do
			local at = side * CFrame.new(each * 0.85, 3.4, 1.95)
			block(model, "Bar", Vector3.new(0.2, 5.7, 0.2), at, bar, Enum.Material.Metal)
		end
	end
	local gold = Color3.fromRGB(255, 200, 50)
	block(model, "Lock", Vector3.new(1, 1.1, 0.4), CFrame.new(0, 3, -2.1), gold)
	block(
		model,
		"Legs",
		Vector3.new(1.3, 1.5, 0.7),
		CFrame.new(0, 1.7, 0),
		color:Lerp(Color3.new(), 0.3)
	)
	block(model, "Body", Vector3.new(1.4, 1.5, 0.8), CFrame.new(0, 3.2, 0), color)
	block(
		model,
		"Arms",
		Vector3.new(2.6, 1.4, 0.7),
		CFrame.new(0, 3.2, 0),
		color:Lerp(Color3.new(), 0.15)
	)
	block(
		model,
		"Head",
		Vector3.new(0.95, 0.95, 0.95),
		CFrame.new(0, 4.5, 0),
		color:Lerp(Color3.new(1, 1, 1), 0.25)
	)
	if camp.mut ~= "Normal" then
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 14
		light.Brightness = 2
		light.Parent = base
	end
	model.PrimaryPart = base
	local label = Valley.label(base, "Title", 9, UDim2.fromScale(13, 2.6), Camps.podName(camp))
	label.TextColor3 = color
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Grab"
	prompt.ActionText = "Grab"
	prompt.ObjectText = "Caged clone"
	prompt.HoldDuration = 0.5
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = base
	prompt.Triggered:Connect(function(player)
		Camps.grab(camp, player)
	end)
	model.Parent = workspace
	return model
end

local function setPrompt(camp: Camp, on: boolean)
	local prompt = camp.pod and camp.pod:FindFirstChild("Grab", true)
	if prompt then
		(prompt :: ProximityPrompt).Enabled = on
	end
end

local function stand(camp: Camp)
	local under = camp.model:FindFirstChild("Pod") :: BasePart
	if camp.pod then
		camp.pod:PivotTo(under.CFrame * CFrame.new(0, under.Size.Y / 2 + 0.4, 0))
	end
end

local function setSign(camp: Camp, note: string?)
	local sign = camp.model:FindFirstChild("Sign")
	local label = sign and sign:FindFirstChild("Text", true) :: TextLabel?
	if label then
		label.Text = `LEVEL {camp.level}: {if camp.beast
			then Config.Beasts[camp.beast]
			else (Config.Camps :: any)[camp.level].name}\n{note or "Inside: " .. Camps.podName(camp)}`
		label.TextColor3 = (Config.Mutations :: any)[camp.mut].color
	end
end

function Camps.setState(camp: Camp, state: string, seconds: number?)
	camp.state = state
	camp.at = if seconds then os.clock() + seconds else math.huge
	camp.model:SetAttribute("State", state)
end

function Camps.beastOf(camp: Camp): string?
	return if camp.beast then Config.Beasts[camp.beast] else nil
end

local function guard(camp: Camp, x: number, z: number, extra: any?): Army.Unit
	local info = (Config.Camps :: any)[camp.level]
	local own = camp.beast and (Config.BeastGuards :: any)[Config.Beasts[camp.beast]]
	local kind = pick(if own then own.kinds else info.kinds)
	local stats = Rules.guardStats(camp.level, if own then own.like else kind, Camps.beastOf(camp))
	local fields = {
		kind = kind,
		folk = if own then own.folk else info.folk,
		level = camp.level,
		camp = camp,
		x = x,
		z = z,
		hp = stats.hp,
		damage = stats.damage,
		heal = stats.heal,
		speed = Config.GuardSpeed,
	}
	for key, value in extra or {} do
		(fields :: any)[key] = value
	end
	return Army.add(fields)
end

function Camps.fill(camp: Camp)
	local info = (Config.Camps :: any)[camp.level]
	if camp.pod then
		camp.pod:Destroy()
	end
	camp.fighters, camp.hitAt = {}, {}
	camp.carrier, camp.dropped = nil, nil
	camp.kind = pick(info.kinds)
	if info.boss then
		camp.beast = table.find(Config.Beasts, camp.model:GetAttribute("Beast") :: string)
	end
	local beast = Camps.beastOf(camp)
	camp.mut = pick(beast and Config.BeastPower[beast].pods or info.pods)
	camp.pod = makePod(camp)
	stand(camp)
	setSign(camp)
	camp.guards = 0
	local own = camp.beast and (Config.BeastGuards :: any)[Config.Beasts[camp.beast]]
	for index = 1, info.guards do
		if own then
			local side = if index % 2 == 0 then 1 else -1
			local angle = math.rad(own.angles[math.ceil(index / 2)])
			local at = camp.frame
				* CFrame.new(math.sin(angle) * own.apart * side, 0, math.cos(angle) * own.apart) -- the front is at +Z
			guard(camp, at.X, at.Z)
		else
			local angle = math.pi * 2 * index / info.guards
			guard(
				camp,
				camp.x + math.cos(angle) * (8 + camp.level),
				camp.z + math.sin(angle) * (8 + camp.level)
			)
		end
		camp.guards += 1
	end
	if beast then
		local stats = Rules.bossStats(beast)
		local at = camp.frame * CFrame.new(0, 0, 6)
		guard(camp, at.X, at.Z, {
			kind = "Brawler",
			boss = true,
			beast = beast,
			scale = info.boss.scale,
			hp = stats.hp,
			damage = stats.damage,
			heal = stats.heal,
			rate = 1.6,
		})
		camp.guards += 1
	end
	Camps.setState(camp, "guarded")
end

-- Sends the guards away and fills the camp again.
function Camps.refill(camp: Camp)
	if camp.carrier then
		Camps.drop(camp.carrier)
	end
	for _, unit in table.clone(Army.units) do
		if unit.camp == camp then
			Army.remove(unit, "swap")
		end
	end
	Camps.fill(camp)
end

function Camps.start()
	for _, model in (Valley.get():FindFirstChild("Camps") :: Instance):GetChildren() do
		local at = (model :: Model):GetPivot()
		model:SetAttribute("At", at) -- clients need it before the parts stream in
		local behind = model:GetAttribute("Beast") :: string?
		if behind and Config.Dungeons[behind] then
			Camps.gates[behind] = model :: Model
			model:SetAttribute("State", "gate")
			continue
		end
		local camp: Camp = {
			model = model :: Model,
			level = model:GetAttribute("Level") :: number,
			x = at.X,
			z = at.Z,
			frame = at,
			state = "empty",
			guards = 0,
			fighters = {},
			hitAt = {},
			kind = "Brawler",
			mut = "Normal",
			hitsLeft = 0,
			safeUntil = 0,
			at = math.huge,
		} :: any
		table.insert(Camps.list, camp)
		Camps.fill(camp)
	end
end

-- A crate without a camp, ready to be grabbed: what a beast in a raid leaves behind.
function Camps.crate(fields: any): Camp
	local camp: Camp = {
		x = fields.frame.X,
		z = fields.frame.Z,
		state = "open",
		guards = 0,
		hitAt = {},
		kind = "Brawler",
		hitsLeft = 0,
		safeUntil = 0,
		at = math.huge,
	} :: any
	for key, value in fields do
		(camp :: any)[key] = value
	end
	camp.pod = makePod(camp)
	stand(camp)
	setPrompt(camp, true)
	table.insert(Camps.list, camp)
	return camp
end

-- Takes such a crate away again.
function Camps.forget(camp: Camp)
	if camp.carrier then
		Camps.drop(camp.carrier)
	end
	for _, unit in table.clone(Army.units) do
		if unit.camp == camp then
			Army.remove(unit, "left")
		end
	end
	if camp.pod then
		camp.pod:Destroy()
		camp.pod = nil
	end
	local index = table.find(Camps.list, camp)
	if index then
		table.remove(Camps.list, index)
	end
end

function Camps.knockedOut(unit: Army.Unit)
	local camp = unit.camp
	if unit.chase or camp.state ~= "guarded" then
		return
	end
	camp.guards -= 1
	if camp.guards <= 0 then
		Camps.setState(camp, "open", 60)
		setPrompt(camp, true)
		setSign(camp, "CLEARED! Grab the crate")
		for player in camp.fighters do
			Camps.onCleared(camp, player)
		end
	end
end

function Camps.carriedBy(player: Player): Camp?
	for _, camp in Camps.list do
		if camp.carrier == player then
			return camp
		end
	end
	return nil
end

-- Those who chase the crate of a camp give up.
local function callOff(camp: Camp)
	for _, unit in table.clone(Army.units) do
		if unit.camp == camp and unit.chase then
			Army.remove(unit, "left")
		end
	end
end

-- Whether a crate on the ground must not be taken from this player: see init.server.
Camps.isKept = function(_player: Player): boolean
	return false
end

function Camps.grab(camp: Camp, player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local human = character and character:FindFirstChildOfClass("Humanoid")
	if not camp.pod or not root or not human or human.Health <= 0 or Camps.carriedBy(player) then
		return
	end
	if camp.state ~= "open" and camp.state ~= "dropped" then
		return
	end
	-- at the camp it belongs to those who fought for it; on the ground to whoever is first (owner, 2027-01-01)
	local owner = camp.dropped
	if camp.state == "open" and not camp.fighters[player] then
		return
	elseif camp.state == "dropped" and owner and owner ~= player and Camps.isKept(owner) then
		return
	end
	camp.carrier = player
	camp.hitsLeft = Config.CarryHits
	camp.safeUntil = os.clock() + 1.5
	setPrompt(camp, false)
	local base = camp.pod.PrimaryPart :: BasePart
	camp.pod:ScaleTo(0.6)
	-- lies across the back like a rucksack, clear of the camera
	camp.pod:PivotTo(root.CFrame * CFrame.new(0, -0.6, 1.9) * CFrame.Angles(math.rad(12), 0, 0))
	for _, each in camp.pod:GetChildren() do
		if each:IsA("BasePart") then
			if each ~= base then
				local weld = Instance.new("WeldConstraint")
				weld.Name = "Carry"
				weld.Part0, weld.Part1 = base, each
				weld.Parent = each
			end
			each.Anchored = false
		end
	end
	local weld = Instance.new("WeldConstraint")
	weld.Name = "Carry"
	weld.Part0, weld.Part1 = root, base
	weld.Parent = base
	human.WalkSpeed = Config.CarrySpeed
	local first = camp.state == "open"
	camp.dropped = nil
	Camps.setState(camp, "carried")
	setSign(camp, "CRATE TAKEN!")
	if first then
		for index = 1, Config.Chasers do
			local at = camp.frame * CFrame.new((index - 2) * 6, 0, -46)
			guard(
				camp,
				at.X,
				at.Z,
				{ kind = "Brawler", chase = player, speed = Config.ChaserSpeed } -- never archers: nobody could outrun those
			)
		end
	else -- the guards go after whoever has it now
		for _, unit in Army.units do
			if unit.camp == camp and unit.chase then
				unit.chase = player
			end
		end
	end
	Camps.onGrabbed(camp, player)
end

function Camps.drop(player: Player)
	local camp = Camps.carriedBy(player)
	if not camp or not camp.pod then
		return
	end
	camp.carrier = nil
	local at = camp.pod:GetPivot().Position
	for _, each in camp.pod:GetDescendants() do
		if each:IsA("WeldConstraint") then
			each:Destroy()
		elseif each:IsA("BasePart") then
			each.Anchored = true
		end
	end
	camp.pod:ScaleTo(1)
	camp.pod:PivotTo(CFrame.new(Ground.point(at.X, at.Z, 0.4)))
	Camps.setState(camp, "dropped", Config.DropSeconds)
	setPrompt(camp, true)
	camp.dropped = player
	local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if human then
		human.WalkSpeed = Config.WalkSpeed
	end
	Camps.onDropped(camp, player)
end

-- A hit on a carrier; enough of them knock the pod loose.
function Camps.carrierHit(player: Player)
	local camp = Camps.carriedBy(player)
	if camp and os.clock() >= camp.safeUntil then
		camp.safeUntil = os.clock() + 1 -- three chasers at once still only count as one hit
		camp.hitsLeft -= 1
		if camp.hitsLeft <= 0 then
			Camps.drop(player)
		end
	end
end

-- The pod reached home: the camp gives it up and refills later.
function Camps.finish(camp: Camp): (string, string)
	local player = camp.carrier
	if player then
		callOff(camp)
		local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if human then
			human.WalkSpeed = Config.WalkSpeed
		end
	end
	camp.carrier = nil
	if camp.pod then
		camp.pod:Destroy()
		camp.pod = nil
	end
	setSign(camp, "Guards are coming back...")
	Camps.setState(camp, "empty", Config.CampReset)
	return camp.kind, camp.mut
end

function Camps.step()
	for _, camp in table.clone(Camps.list) do
		if os.clock() >= camp.at then
			if camp.state == "dropped" then -- slides back to its stand, still up for grabs
				callOff(camp)
				camp.dropped = nil
				stand(camp)
				Camps.setState(camp, "open", if camp.run then nil else Config.CampReset)
			elseif camp.state == "open" or camp.state == "empty" then
				Camps.fill(camp)
			end
		end
	end
end

return Camps
