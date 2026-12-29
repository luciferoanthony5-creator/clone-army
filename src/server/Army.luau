--!strict
-- Every clone and guard as plain data, moved ten times a second. There are no Humanoids on the
-- server: clients draw the units from the packets sent here (see shared/Wire). Units live in x/z
-- only, so they cannot fall or get stuck; clients put them on the ground (see shared/Ground).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Wire = require(ReplicatedStorage.Shared.Wire)

export type Unit = {
	id: number,
	owner: Player?, -- nil for guards
	cloneId: number?,
	kind: string,
	mut: string,
	level: number, -- camp level of a guard, 0 for clones
	boss: boolean,
	beast: string?, -- which of Config.Beasts
	busy: number?, -- a beast stands still for its big move until then
	-- a beast on its way during a big move: between two moments from one spot to another
	slide: { x: number, z: number, toX: number, toZ: number, from: number, till: number }?,
	nextMove: number?,
	moves: number?,
	scale: number,
	hp: number,
	maxHp: number,
	damage: number,
	range: number,
	rate: number,
	speed: number,
	row: number,
	x: number,
	z: number,
	cool: number,
	hits: number,
	working: boolean,
	aboard: boolean?, -- on the deck of its owner's boat
	turn: number?, -- the way the owner's home faces, for workers
	target: Unit?,
	camp: any,
	postX: number,
	postZ: number,
	chase: Player?, -- a chaser runs after this player only
	sent: string,
	sentAt: number,
	dead: boolean,
}

export type Leader = {
	player: Player,
	x: number,
	z: number,
	dirX: number,
	dirZ: number,
	order: string,
	alive: boolean,
	boat: CFrame?, -- the deck they are on; no fighting there
}

local Army = {}

Army.units = {} :: { [number]: Unit }
Army.leaders = {} :: { [Player]: Leader }
-- Set by the game: called when a unit is knocked out, and when a guard hits a player.
Army.onKnockedOut = function(_unit: Unit, _by: Player?) end
Army.onPlayerHit = function(_player: Player, _damage: number, _by: Unit?) end
-- A beast has someone to fight: returns whether it starts a big move.
Army.onBeastTurn = function(_unit: Unit, _x: number, _z: number): boolean
	return false
end
Army.onDamage = function(_unit: Unit, _by: Player?) end

local nextId = 0
local unitsRemote, goneRemote, moveRemote

function Army.start()
	unitsRemote, goneRemote, moveRemote = Wire.get("Units"), Wire.get("Gone"), Wire.get("Move")
end

local function describe(unit: Unit): any
	return {
		id = unit.id,
		owner = if unit.owner then unit.owner.UserId else 0,
		kind = unit.kind,
		mut = unit.mut,
		level = unit.level,
		boss = unit.boss,
		beast = unit.beast,
		scale = unit.scale,
		x = unit.x,
		z = unit.z,
		working = unit.working,
		turn = unit.turn,
		chase = unit.chase ~= nil,
	}
end

function Army.add(fields: any): Unit
	repeat
		nextId = nextId % 65000 + 1
	until not Army.units[nextId]
	local kind = (Config.Kinds :: any)[fields.kind]
	local unit = {
		id = nextId,
		mut = "Normal",
		level = 0,
		boss = false,
		scale = 1,
		range = kind.range,
		rate = kind.rate,
		speed = kind.speed,
		row = kind.row,
		cool = math.random() * 0.4,
		hits = 0,
		working = false,
		postX = fields.x,
		postZ = fields.z,
		maxHp = fields.hp,
		sent = "",
		sentAt = 0,
		dead = false,
	}
	for key, value in fields do
		(unit :: any)[key] = value
	end
	Army.units[nextId] = unit :: any
	unitsRemote:FireAllClients({ describe(unit :: any) })
	return unit :: any
end

function Army.remove(unit: Unit, why: string)
	if unit.dead then
		return
	end
	unit.dead = true
	Army.units[unit.id] = nil
	goneRemote:FireAllClients(unit.id, why)
end

function Army.sendAll(player: Player)
	local list = {}
	for _, unit in Army.units do
		table.insert(list, describe(unit))
	end
	unitsRemote:FireClient(player, list)
end

function Army.hurt(unit: Unit, damage: number, by: Player?)
	if unit.dead then
		return
	end
	unit.hp -= damage
	Army.onDamage(unit, by)
	if unit.hp <= 0 then
		Army.remove(unit, "ko")
		Army.onKnockedOut(unit, by)
	end
end

local function distance(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end
Army.distance = distance

local function reach(unit: Unit, target: Unit): number
	return unit.range * math.max(1, unit.scale * 0.8) + (target.scale - 1) * 2
end

-- Walks toward a point and reports whether it got within `near` studs of it.
local function walk(
	unit: Unit,
	x: number,
	z: number,
	near: number,
	dt: number,
	boost: number?
): boolean
	local far = distance(unit.x, unit.z, x, z)
	if far <= near then
		return true
	end
	local step = math.min(far - near * 0.9, unit.speed * (boost or 1) * dt)
	unit.x += (x - unit.x) / far * step
	unit.z += (z - unit.z) / far * step
	return false
end

local function spread(list: { Unit }, gap: number)
	for a = 1, #list do
		for b = a + 1, #list do
			local one, two = list[a], list[b]
			local far = distance(one.x, one.z, two.x, two.z)
			local want = gap * (one.scale + two.scale) / 2
			if far < want then
				local push = (want - far) * 0.25
				local dx = if far > 0.01 then (one.x - two.x) / far else math.cos(a + b)
				local dz = if far > 0.01 then (one.z - two.z) / far else math.sin(a + b)
				one.x += dx * push
				one.z += dz * push
				two.x -= dx * push
				two.z -= dz * push
			end
		end
	end
end

local function nearest(unit: Unit, list: { Unit }, cx: number, cz: number, within: number): Unit?
	local best, bestFar = nil, math.huge
	for _, other in list do
		if
			not other.dead
			and distance(other.x, other.z, cx, cz) <= within + (other.scale - 1) * 3
		then
			local far = distance(unit.x, unit.z, other.x, other.z)
			if far < bestFar then
				best, bestFar = other, far
			end
		end
	end
	return best
end

local function fight(unit: Unit, target: Unit, dt: number)
	if walk(unit, target.x, target.z, reach(unit, target), dt) and unit.cool <= 0 then
		unit.cool = unit.rate
		unit.hits += 1
		Army.hurt(target, unit.damage, unit.owner)
	end
end

-- A clone's place in the formation: tanks beside the leader, brawlers behind, archers last.
function Army.place(leader: Leader, index: number, row: number, inRow: number): (number, number)
	local wide = math.min(inRow, 6)
	local column = (index - 1) % 6
	local back = 5 + row * 5 + ((index - 1) // 6) * 4
	local side = (column - (wide - 1) / 2) * 4
	if row == 0 then -- split to both sides so tanks never block the camera
		side += if side >= 0 then 5 else -5
		back = -3
	end
	return leader.x - leader.dirX * back - leader.dirZ * side,
		leader.z - leader.dirZ * back + leader.dirX * side
end

-- At sea the clones stand on deck and wait. Every screen puts them on the same spots.
local function stepDeck(boat: CFrame, squad: { Unit })
	table.sort(squad, function(a, b)
		return a.id < b.id
	end)
	for index, unit in squad do
		local spot = boat * Rules.deckSpot(index)
		unit.aboard, unit.target = true, nil
		unit.x, unit.z = spot.X, spot.Z
	end
end

local function stepSquad(leader: Leader, squad: { Unit }, guards: { Unit }, dt: number)
	if leader.boat then
		return stepDeck(leader.boat, squad)
	end
	local rows: { [number]: { Unit } } = {}
	for _, unit in squad do
		rows[unit.row] = rows[unit.row] or {}
		table.insert(rows[unit.row], unit)
	end
	local within = if leader.order == "charge" then Config.ChargeRange else Config.FollowRange
	for row, list in rows do
		table.sort(list, function(a, b)
			return a.id < b.id
		end)
		for index, unit in list do
			unit.aboard = nil
			unit.cool -= dt
			local target = unit.target
			if leader.order == "retreat" or not leader.alive then
				target = nil
			elseif
				not target
				or target.dead
				or distance(target.x, target.z, leader.x, leader.z) > within + 12
			then
				target = nearest(unit, guards, leader.x, leader.z, within)
			end
			unit.target = target
			if target then
				fight(unit, target, dt)
			else
				local x, z = Army.place(leader, index, row, #list)
				local far = distance(unit.x, unit.z, x, z)
				-- stragglers and freshly healed clones sprint to catch up
				walk(unit, x, z, 0.8, dt, if far > 40 then 2.6 elseif far > 10 then 1.8 else 1.05)
			end
		end
	end
	spread(squad, 2.8)
end

local function stepGuard(unit: Unit, clones: { Unit }, dt: number)
	unit.cool -= dt
	local slide = unit.slide
	if slide then
		local share = math.clamp((os.clock() - slide.from) / (slide.till - slide.from), 0, 1)
		unit.x = slide.x + (slide.toX - slide.x) * share
		unit.z = slide.z + (slide.toZ - slide.z) * share
		if share == 1 then
			unit.slide = nil
		end
	end
	if unit.busy and os.clock() < unit.busy then
		return
	end
	local campX, campZ = unit.camp.x, unit.camp.z
	local target: Unit? = nil
	local prey: Leader? = nil
	local bestFar = math.huge
	if unit.chase then
		local leader = Army.leaders[unit.chase]
		if leader and leader.boat then -- it stops at the shore, and gives up when they are far out
			if distance(unit.x, unit.z, leader.x, leader.z) > 150 then
				Army.remove(unit, "left")
			end
			return
		end
		if leader and leader.alive then
			prey = leader
			bestFar = distance(unit.x, unit.z, leader.x, leader.z)
		end
		-- a clone standing in the way is fought first, which is how an army covers a carrier
		for _, clone in clones do
			local far = distance(unit.x, unit.z, clone.x, clone.z)
			if not clone.dead and far < 7 and far < bestFar then
				target, prey, bestFar = clone, nil, far
			end
		end
	else
		for _, clone in clones do
			local far = distance(unit.x, unit.z, clone.x, clone.z)
			if
				not clone.dead
				and far < bestFar
				and far < Config.CampAggro
				and distance(clone.x, clone.z, campX, campZ) < Config.CampLeash
			then
				target, bestFar = clone, far
			end
		end
		for _, leader in Army.leaders do
			local far = distance(unit.x, unit.z, leader.x, leader.z) + 4 -- clones shield their leader
			if
				leader.alive
				and not leader.boat
				and far < bestFar
				and far < Config.CampAggro
				and distance(leader.x, leader.z, campX, campZ) < Config.CampLeash
			then
				target, prey, bestFar = nil, leader, far
			end
		end
	end
	unit.target = target
	local foe: any = target or prey
	if unit.beast and foe and Army.onBeastTurn(unit, foe.x, foe.z) then
		return
	end
	if target then
		fight(unit, target, dt)
	elseif prey then
		if
			walk(unit, prey.x, prey.z, unit.range * math.max(1, unit.scale * 0.8), dt)
			and unit.cool <= 0
		then
			unit.cool = unit.rate
			unit.hits += 1
			Army.onPlayerHit(prey.player, unit.damage, unit)
		end
	else
		walk(unit, unit.postX, unit.postZ, 0.5, dt)
		unit.hp = math.min(unit.maxHp, unit.hp + unit.maxHp * 0.1 * dt)
	end
end

local function send(now: number)
	local list = {}
	for _, unit in Army.units do
		local state = string.format(
			"%.1f %.1f %.2f %d",
			unit.x,
			unit.z,
			unit.hp / unit.maxHp,
			unit.hits
		) .. (if unit.aboard then "b" else "")
		if state ~= unit.sent or now - unit.sentAt > 3 then
			unit.sent = state
			unit.sentAt = now + math.random() -- spreads the refreshes of standing units
			table.insert(list, {
				id = unit.id,
				x = unit.x,
				z = unit.z,
				hp = unit.hp / unit.maxHp,
				anim = if unit.aboard then 2 elseif unit.working then 1 else 0,
				hits = unit.hits,
			})
			if #list == Wire.PerPacket then
				moveRemote:FireAllClients(Wire.pack(list))
				list = {}
			end
		end
	end
	if #list > 0 then
		moveRemote:FireAllClients(Wire.pack(list))
	end
end

function Army.readLeaders()
	for player, leader in Army.leaders do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local human = character and character:FindFirstChildOfClass("Humanoid")
		leader.alive = root ~= nil and human ~= nil and human.Health > 0
		if root and leader.alive then
			local dx, dz = root.Position.X - leader.x, root.Position.Z - leader.z
			local far = math.sqrt(dx * dx + dz * dz)
			if far > 0.6 and far < 20 then -- turn the formation smoothly toward the walking direction
				local x, z = leader.dirX * 0.8 + dx / far * 0.2, leader.dirZ * 0.8 + dz / far * 0.2
				local long = math.sqrt(x * x + z * z)
				if long > 0.05 then
					leader.dirX, leader.dirZ = x / long, z / long
				end
			end
			leader.x, leader.z = root.Position.X, root.Position.Z
		end
	end
end

function Army.step(dt: number)
	local guards, clones, fighters = {}, {}, {}
	for _, unit in Army.units do
		if unit.owner then
			if not unit.working then
				clones[unit.owner] = clones[unit.owner] or {}
				table.insert(clones[unit.owner], unit)
				table.insert(fighters, unit)
			end
		else
			table.insert(guards, unit)
		end
	end
	for player, squad in clones do
		local leader = Army.leaders[player]
		if leader then
			stepSquad(leader, squad, guards, dt)
		end
	end
	local awake: { [any]: { Unit } } = {}
	for _, unit in guards do
		if not unit.dead then
			-- a camp nobody is near costs nothing
			local near = unit.chase ~= nil or unit.hp < unit.maxHp
			for _, leader in Army.leaders do
				near = near or distance(leader.x, leader.z, unit.camp.x, unit.camp.z) < 170
			end
			if near then
				stepGuard(unit, fighters, dt)
				awake[unit.camp] = awake[unit.camp] or {}
				table.insert(awake[unit.camp], unit)
			end
		end
	end
	for _, list in awake do
		spread(list, 3)
	end
	send(os.clock())
end

-- The guards for whom `test` holds; it gets their place and how much wider than a person they are.
function Army.inside(test: (number, number, number) -> boolean): { Unit }
	local found = {}
	for _, unit in Army.units do
		if not unit.owner and test(unit.x, unit.z, (unit.scale - 1) * 3) then
			table.insert(found, unit)
		end
	end
	return found
end

-- Whether a guard is near a player, or still running after them.
function Army.danger(player: Player, within: number): (boolean, boolean)
	local leader, near = Army.leaders[player], false
	for _, unit in Army.units do
		if not unit.owner then
			if unit.chase == player then
				return true, true
			end
			near = near or distance(unit.x, unit.z, leader.x, leader.z) < within
		end
	end
	return near, false
end

-- Guards in front of a swinging player.
function Army.inFront(player: Player, dirX: number, dirZ: number, range: number): { Unit }
	local leader = Army.leaders[player]
	local found = {}
	if leader then
		for _, unit in Army.units do
			if not unit.owner then
				local dx, dz = unit.x - leader.x, unit.z - leader.z
				local far = math.sqrt(dx * dx + dz * dz)
				if
					far <= range + (unit.scale - 1) * 3
					and (far < 4 or (dx * dirX + dz * dirZ) / far > 0.25)
				then
					table.insert(found, unit)
				end
			end
		end
	end
	return found
end

Players.PlayerRemoving:Connect(function(player)
	Army.leaders[player] = nil
	for _, unit in Army.units do
		if unit.owner == player or unit.chase == player then
			Army.remove(unit, "left")
		end
	end
end)

return Army
