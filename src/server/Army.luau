--!strict
-- Every clone and guard as plain data, moved ten times a second. There are no Humanoids on the
-- server: clients draw the units from the packets sent here (see shared/Wire). Units live in x/z
-- only, so they cannot fall or get stuck; clients put them on the ground (see shared/Ground).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Ground = require(ReplicatedStorage.Shared.Ground)
local Powers = require(ReplicatedStorage.Shared.Powers)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Wire = require(ReplicatedStorage.Shared.Wire)

export type Unit = {
	id: number,
	owner: Player?, -- nil for guards
	cloneId: number?,
	kind: string,
	mut: string,
	level: number, -- camp level of a guard, 0 for clones
	folk: string?, -- whose guard it is: "Raider", "Troll" and so on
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
	heal: number?, -- a guard: health it gets back each second of a fight
	hurtFrom: number?, -- a guard: since when, and when last, it is being hit
	hurtAt: number?,
	range: number,
	rate: number,
	speed: number,
	row: number,
	x: number,
	z: number,
	cool: number,
	hits: number,
	working: boolean,
	way: Vector3?, -- the next point of a long march (see March)
	aboard: boolean?, -- on the deck of its owner's boat
	dryX: number?, -- a clone: where it last stood on land, since nobody walks through the sea
	dryZ: number?,
	lost: number?, -- seconds it has been cut off from home and from its player by the sea
	turn: number?, -- the way the owner's home faces, for workers
	target: Unit?,
	camp: any,
	postX: number,
	postZ: number,
	chase: Player?, -- a chaser runs after this player only
	sent: string,
	sentAt: number,
	dead: boolean,
	arc: Rules.Arc?, -- thrown into the air
	airHits: number?, -- how often it was hit up there
	wind: number?, -- its weapon is raised: it strikes then
	part: number?, -- a boss: how many parts of its bar are left
	brokenUntil: number?, -- it reels after losing one
}

export type Leader = {
	player: Player,
	x: number,
	z: number,
	dirX: number,
	dirZ: number,
	order: string,
	alive: boolean,
	gate: CFrame?, -- before their home, looking out: where retreating clones wait
	carrying: boolean?, -- a cage: the clones stay close
	rival: Player?, -- the player they fight with
	rivalUntil: number?,
	boat: CFrame?, -- the deck they are on; no fighting there
	deck: CFrame?, -- of their boat, also while they are not on it
	up: number, -- how high the feet are over the ground
	peak: number, -- the highest of the jump they are in, or just came down from
	peakAt: number,
	high: number?, -- the height at the last look, and for how many looks it has not changed
	still: number?,
	look: Vector3?, -- where they face
	tally: { [Unit]: number }?, -- what their clones have done since they were last told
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
-- A clone that the sea keeps from its player and from home has waited long enough.
Army.onLost = function(_unit: Unit) end
-- A guard wins back more than is done to it: these players hit it, with clones of theirs or without.
Army.onTooStrong = function(_player: Player, _unit: Unit) end
-- A boss loses a part of its bar.
Army.onBroken = function(_unit: Unit, _left: number) end

-- A clone hits the player its owner fights with.
Army.onCloneHit = function(_rival: Player, _damage: number, _by: Player) end

-- Two players fight: for a while their clones may join in, if they are told to charge.
function Army.engage(a: Player, b: Player)
	for _, pair in { { a, b }, { b, a } } do
		local leader = Army.leaders[pair[1]]
		if leader then
			leader.rival, leader.rivalUntil = pair[2], os.clock() + Config.Duel.lasts
			pair[1]:SetAttribute("Rival", pair[2].UserId) -- for the screens: whom to aim at
		end
	end
end

-- The other player of a running fight, when both are out in the open.
local function rivalOf(leader: Leader): Leader?
	local other = leader.rival and Army.leaders[leader.rival]
	return if other
			and other.alive
			and not other.boat
			and not Rules.inTown(other.x, other.z)
			and not Rules.inTown(leader.x, leader.z)
			and not Rules.inArena(other.x, other.z)
			and not Rules.inArena(leader.x, leader.z)
		then other
		else nil
end

-- Whether a player's attacks hurt this unit: guards, and the charging clones of the one they fight.
function Army.hostile(player: Player, unit: Unit): boolean
	if not unit.owner then
		return true
	end
	local leader = Army.leaders[player]
	local other = leader and rivalOf(leader)
	return other ~= nil
		and other.player == unit.owner
		and other.order == "charge"
		and not unit.working
end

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
		folk = unit.folk,
		boss = unit.boss,
		beast = unit.beast,
		scale = unit.scale,
		x = unit.x,
		z = unit.z,
		working = unit.working,
		maxHp = unit.maxHp,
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
	if by and unit.camp then
		local now = os.clock()
		unit.camp.hitAt[by] = now
		if now - (unit.hurtAt or 0) > 4 then
			unit.hurtFrom = now
		end
		unit.hurtAt = now
	end
	Army.onDamage(unit, by)
	if unit.boss and unit.hp > 0 then
		local parts = Powers.Broken.parts
		local left = math.ceil(unit.hp / unit.maxHp * parts)
		if left < (unit.part or parts) then
			local now = os.clock()
			unit.brokenUntil = now + Powers.Broken.seconds
			unit.busy = math.max(unit.busy or 0, unit.brokenUntil :: number)
			unit.nextMove = math.max(unit.nextMove or 0, unit.brokenUntil :: number) + 0.5
			unit.wind = nil
			Army.onBroken(unit, left)
		end
		unit.part = left
	end
	if unit.hp <= 0 then
		Army.remove(unit, "ko")
		Army.onKnockedOut(unit, by)
	end
end

local function distance(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end
Army.distance = distance

function Army.heightOf(unit: Unit): number
	return Rules.arcHeight(unit.arc, os.clock())
end

-- Throws a unit up, or on from where it is in the air. Returns what the screens need to draw it.
function Army.launch(unit: Unit, speed: number, bounce: number?): any
	local now = os.clock()
	local arc: Rules.Arc =
		{ at = now, from = Rules.arcHeight(unit.arc, now), speed = speed, bounce = bounce or 0 }
	unit.arc, unit.wind = arc, nil
	unit.busy = math.max(unit.busy or 0, now + Rules.arcTime(arc) + Powers.Air.rise)
	return { id = unit.id, from = arc.from, speed = speed, bounce = arc.bounce }
end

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
		local leader = unit.owner and Army.leaders[unit.owner]
		if leader then
			local tally = leader.tally or {}
			leader.tally = tally
			tally[target] = (tally[target] or 0) + unit.damage
		end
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
		unit.aboard, unit.target, unit.dryX, unit.lost = true, nil, nil, nil
		unit.x, unit.z = spot.X, spot.Z
	end
end

-- Retreat: they march home and wait before the gate in rows.
local function stepHome(gate: CFrame, squad: { Unit }, dt: number)
	table.sort(squad, function(a, b)
		return a.id < b.id
	end)
	for index, unit in squad do
		unit.aboard, unit.target = nil, nil
		unit.cool -= dt
		if unit.way then
			walk(unit, unit.way.X, unit.way.Z, 1, dt, 1.8)
		else
			local spot = gate * CFrame.new(((index - 1) % 6 - 2.5) * 4, 0, -((index - 1) // 6) * 4)
			walk(unit, spot.X, spot.Z, 0.8, dt, 1.4)
		end
	end
	spread(squad, 2.8)
end

-- Clones join a fight only when told to charge; otherwise they stay with their leader.
local function stepSquad(
	leader: Leader,
	squad: { Unit },
	guards: { Unit },
	others: { [Player]: { Unit } },
	dt: number
)
	if leader.boat then -- it takes along whoever is close; the others go on by land
		local crew, rest = {}, {}
		for _, unit in squad do
			local near = distance(unit.x, unit.z, leader.x, leader.z) < 120
			table.insert(
				if unit.aboard or (near and leader.order ~= "retreat") then crew else rest,
				unit
			)
		end
		stepDeck(leader.boat, crew)
		squad = rest
	else -- they get off with their player, and stay on deck while that one swims or is gone
		local off = leader.alive and Rules.dry(leader.x, leader.z)
		local crew, rest = {}, {}
		for _, unit in squad do
			local near = off and distance(unit.x, unit.z, leader.x, leader.z) < 110
			if unit.aboard and not near then
				if leader.deck then
					table.insert(crew, unit)
				else -- the boat is gone
					unit.lost = math.huge
				end
			else
				if unit.aboard then -- onto the dock, where their player stands
					unit.dryX, unit.dryZ = leader.x, leader.z
				end
				table.insert(rest, unit)
			end
		end
		if leader.deck then
			stepDeck(leader.deck, crew)
		end
		squad = rest
	end
	if leader.order == "retreat" and leader.gate then
		return stepHome(leader.gate, squad, dt)
	end
	local rows: { [number]: { Unit } } = {}
	for _, unit in squad do
		rows[unit.row] = rows[unit.row] or {}
		table.insert(rows[unit.row], unit)
	end
	local within = if leader.carrying then Config.FollowRange else Config.ChargeRange
	local charging = leader.order == "charge" and leader.alive
	local rival = if charging then rivalOf(leader) else nil
	local foes = guards
	if rival and rival.order == "charge" and others[rival.player] then
		foes = table.clone(guards)
		table.move(others[rival.player], 1, #others[rival.player], #foes + 1, foes)
	end
	for row, list in rows do
		table.sort(list, function(a, b)
			return a.id < b.id
		end)
		for index, unit in list do
			unit.aboard = nil
			unit.cool -= dt
			if unit.busy and os.clock() < unit.busy then -- thrown, or caught in a finishing move
				continue
			end
			local target = unit.target
			if not charging then
				target = nil
			elseif
				not target
				or target.dead
				or (target.owner and foes == guards)
				or distance(target.x, target.z, leader.x, leader.z) > within + 12
			then
				target = nearest(unit, foes, leader.x, leader.z, within)
			end
			-- the other player is one more target, for the clones who have nobody nearer
			local far = if rival then distance(unit.x, unit.z, rival.x, rival.z) else math.huge
			if
				rival
				and distance(rival.x, rival.z, leader.x, leader.z) <= within
				and (not target or far < distance(unit.x, unit.z, target.x, target.z))
			then
				unit.target = nil
				if walk(unit, rival.x, rival.z, unit.range, dt) and unit.cool <= 0 then
					unit.cool = unit.rate
					unit.hits += 1
					Army.onCloneHit(rival.player, unit.damage, leader.player)
				end
				continue
			end
			unit.target = target
			if target then
				fight(unit, target, dt)
			else
				local x, z = Army.place(leader, index, row, #list)
				far = distance(unit.x, unit.z, x, z)
				-- stragglers and freshly healed clones sprint to catch up
				if unit.way and (far > 150 or leader.boat) then
					x, z = unit.way.X, unit.way.Z
				end
				walk(unit, x, z, 0.8, dt, if far > 40 then 2.6 elseif far > 10 then 1.8 else 1.05)
			end
		end
	end
	spread(squad, 2.8)
end

-- Clones cross the sea only on a boat (owner, 2027-01-01). Without one they wait at the shore. Those who are cut
-- off on the other side, from home and from their player, are back home after a while.
local function stepShore(leader: Leader, unit: Unit, dt: number)
	if unit.aboard and unit.lost ~= math.huge then
		return
	end
	if Rules.dry(unit.x, unit.z) then
		unit.dryX, unit.dryZ = unit.x, unit.z
	elseif unit.dryX then
		unit.x, unit.z = unit.dryX, unit.dryZ :: number
	end
	local land = Rules.landOf(unit.x, unit.z)
	local cut = (land ~= 0 or not unit.dryX)
		and not leader.boat
		and (leader.order == "retreat" or not unit.dryX or Rules.landOf(leader.x, leader.z) ~= land)
	unit.lost = if unit.lost == math.huge
		then unit.lost
		elseif cut then (unit.lost or 0) + dt
		else nil
	if unit.lost and unit.lost > Config.Lost then
		Army.onLost(unit)
	end
end

-- How many players have hit a guard of this camp just now.
local function fightersAt(camp: any, now: number): number
	local n = 0
	for _, at in camp.hitAt do
		if now - at < 6 then
			n += 1
		end
	end
	return math.max(n, 1)
end

-- The share of its healing a guard has left: see Config.Camps and Config.BossHeal.
local function healing(unit: Unit, clones: { Unit }, now: number): number
	local players, near = fightersAt(unit.camp, now), 0
	for _, clone in clones do
		if
			not clone.dead
			and distance(clone.x, clone.z, unit.camp.x, unit.camp.z) < Config.CampLeash
		then
			near += 1
		end
	end
	if not unit.boss then
		return if players == 1 and near == 0 then Config.AloneHeal else 1 / players
	end
	return Rules.bossHeal(near, players)
end

local function stepGuard(unit: Unit, clones: { Unit }, dt: number)
	unit.cool -= dt
	-- whoever hits too weakly never gets it down, however well they dodge: that takes clones, gear or friends
	if unit.heal and not unit.chase then
		local now = os.clock()
		unit.hp = math.min(unit.maxHp, unit.hp + unit.heal * healing(unit, clones, now) * dt)
		local since = unit.hurtFrom
		if
			since
			and now - (unit.hurtAt or 0) < 1
			and now - since > 8
			and unit.hp > unit.maxHp * 0.6
		then
			unit.hurtFrom = now -- once more after the same time
			for player, at in unit.camp.hitAt do
				if now - at < 2 then
					Army.onTooStrong(player, unit)
				end
			end
		end
	end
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
		-- it raises its weapon first, so the player can see the blow coming and get out of it
		local long, now = unit.range * math.max(1, unit.scale * 0.8), os.clock()
		if unit.wind and now > unit.wind + 0.5 then -- something came between
			unit.wind = nil
		end
		if unit.wind then
			if now >= unit.wind then
				unit.wind = nil
				unit.cool = math.max(unit.rate - Config.Tell, 0.2)
				unit.hits += 1
				local far = distance(unit.x, unit.z, prey.x, prey.z)
				local over = unit.kind ~= "Archer" and prey.up > 7 * unit.scale -- jumped over it
				if far <= long + 4 and not over then
					Army.onPlayerHit(prey.player, unit.damage, unit)
				end
			end
		elseif walk(unit, prey.x, prey.z, long, dt) and unit.cool <= 0 then
			unit.wind = now + Config.Tell
			Wire.get("Fx"):FireClient(prey.player, "Tell", unit.id)
		end
	else
		walk(unit, unit.postX, unit.postZ, 0.5, dt)
		if not unit.camp.run then -- in a raid they stay as hurt as they are
			unit.hp = math.min(unit.maxHp, unit.hp + unit.maxHp * 0.1 * dt)
		end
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
		local character: any = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local human = character and character:FindFirstChildOfClass("Humanoid")
		leader.alive = root ~= nil and human ~= nil and human.Health > 0
		local rival = leader.rival
		if
			rival
			and (
				os.clock() > (leader.rivalUntil or 0)
				or not leader.alive
				or not Army.leaders[rival]
				or not Army.leaders[rival].alive
			)
		then
			leader.rival = nil
			player:SetAttribute("Rival", nil)
		end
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
			leader.look = root.CFrame.LookVector
			-- a standing root is three studs over the ground, a grown one more
			local up = root.Position.Y
				- Ground.at(root.Position.X, root.Position.Z)
				- 3 * character:GetScale()
			-- whoever stands on a tower or a crate is not in the air: only a jump goes over a blow
			leader.still = if math.abs(up - (leader.high or 0)) < 0.15
				then (leader.still or 0) + 1
				else 0
			leader.high = up
			up = if (leader.still :: number) >= 2 then 0 else up
			leader.up = math.max(up, 0)
			local now = os.clock()
			if up > leader.peak or (up < 2 and now - leader.peakAt > 0.7) then
				leader.peak, leader.peakAt = leader.up, now
			elseif up > 2 then
				leader.peakAt = now
			end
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
			stepSquad(leader, squad, guards, clones, dt)
			for _, unit in squad do -- no clones in the arena: they look on from outside
				unit.x, unit.z = Rules.outOfArena(unit.x, unit.z)
				stepShore(leader, unit, dt)
			end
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

-- The enemies of a player for whom `test` holds; it gets their place and how much wider than a person they are.
function Army.inside(player: Player, test: (number, number, number) -> boolean): { Unit }
	local found = {}
	for _, unit in Army.units do
		if Army.hostile(player, unit) and test(unit.x, unit.z, (unit.scale - 1) * 3) then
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
			if Army.hostile(player, unit) then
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
