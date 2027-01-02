--!strict
-- What a player's own attacks do: the plain hit, the two moves of their class and the finishing
-- move. Clients only say which one and where they aim; range, waiting time, power and damage are
-- decided here. Clients draw it (client/Show.luau) from the "Move" and "Ult" messages.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Ground = require(ReplicatedStorage.Shared.Ground)
local Powers = require(ReplicatedStorage.Shared.Powers)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Wire = require(ReplicatedStorage.Shared.Wire)
local Army = require(script.Parent.Army)
local Camps = require(script.Parent.Camps)

export type State = {
	noGainUntil: number, -- a finishing move does not charge the next one
	sent: number, -- the power the player was last told
	grow: number, -- the Giant's size, 0 to 1
	grewAt: number,
	size: number, -- the scale the character has now
	readyAt: { [string]: number },
	energy: number, -- as it was at energyAt
	energyAt: number,
	hand: Powers.Hand,
	safeUntil: number, -- nothing hurts during a finishing move
	dodgeUntil: number, -- nor during a dash cut
	quick: boolean, -- testers: no waiting, power always full
	safe: boolean, -- testers: never hurt
	armour: number, -- the share of the damage that the class lets through
	wallUntil: number, -- the Tank's iron wall stands
	freshUntil: number, -- just started: at peace with other players
	swing: Rules.Swing?, -- the last plain hit with a weapon in the hand
	restUntil: number, -- no clash before then
	combo: number, -- which hit of the row the last plain hit was: see Rules.comboNext
	comboAt: number,
	armyLeft: number, -- what the clones of others may still take at `armyAt`: see Rules.armyDamage
	armyAt: number,
	blockAt: number?, -- blocking since then
	blockRest: number, -- before then a block is never perfect
	guard: number, -- what the block can still take, 0 to 1
	plain: number, -- what a plain sword hit does to a guard, for Rules.arenaDamage
	arena: number?, -- in the arena: how full the finishing move is there
	brokenUntil: number,
	dashAt: number,
	slideUntil: number,
	counterUntil: number,
	streak: number, -- hits in a row
	streakAt: number,
	thrown: number, -- how often other players threw them in a row
	thrownAt: number,
	tellAt: number?,
}

local Fight = {}
Fight.landing = nil :: Player? -- whose own blow is landing right now
Fight.states = {} :: { [Player]: State }
-- Set by the game: takes the health of a player hit by another one.
Fight.onRivalHit = function(_player: Player, _damage: number, _by: Player, _ult: boolean?) end

function Fight.new(): State
	return {
		noGainUntil = 0,
		sent = -1,
		grow = 0,
		grewAt = 0,
		size = 1,
		readyAt = {},
		energy = Powers.Energy.most,
		energyAt = 0,
		hand = "empty", -- nothing in the hands until the player asks (owner, 2027-01-01)
		safeUntil = 0,
		dodgeUntil = 0,
		quick = false,
		safe = false,
		armour = 1,
		wallUntil = 0,
		freshUntil = 0,
		armyLeft = 0,
		armyAt = 0,
		swing = nil,
		restUntil = 0,
		combo = 0,
		comboAt = 0,
		blockAt = nil,
		blockRest = 0,
		guard = 1,
		plain = 1,
		arena = nil,
		brokenUntil = 0,
		dashAt = 0,
		slideUntil = 0,
		counterUntil = 0,
		streak = 0,
		streakAt = 0,
		thrown = 0,
		thrownAt = 0,
	}
end

function Fight.isSafe(fight: State): boolean
	return fight.safe or os.clock() < math.max(fight.safeUntil, fight.dodgeUntil, fight.slideUntil)
end

-- A flat unit vector out of whatever a client sent, or nil.
local function flat(value: any): Vector3?
	if
		typeof(value) ~= "Vector3"
		or value ~= value
		or math.abs(value.X) + math.abs(value.Z) > 1e6
	then
		return nil
	end
	local way = Vector3.new(value.X, 0, value.Z)
	return if way.Magnitude > 0.01 then way.Unit else nil
end

local function mayFight(player: Player, fight: State): boolean
	local leader = Army.leaders[player]
	return leader ~= nil
		and leader.alive
		and not leader.boat
		and os.clock() >= fight.safeUntil - 0.2 -- not in the middle of a finishing move
		and os.clock() >= fight.brokenUntil -- nor with a broken guard
end

-- Takes the energy for a dash or a move, or says no. A little less than it costs is enough: the
-- player's screen counts for itself and may be a moment ahead.
local function pay(fight: State, cost: number): boolean
	local now = os.clock()
	local left = Rules.energy(fight.energy, now - fight.energyAt)
	if not fight.quick then
		if left < cost - 3 then
			return false
		end
		left = math.max(0, left - cost)
	end
	fight.energy, fight.energyAt = left, now
	return true
end

-- Starts the wait of something, or says no. With a cost it is only started when there is energy for it.
-- Slightly early requests are fine: the client's clock and the network are not exact.
local function ready(fight: State, name: string, wait: number, cost: number?): boolean
	local now = os.clock()
	if not fight.quick and now < (fight.readyAt[name] or 0) then
		return false
	elseif cost and not pay(fight, cost) then
		return false
	end
	fight.readyAt[name] = now + wait * 0.9
	return true
end

-- How a blow treats those it hits.
-- push: studs away from the player, or a way. heavy: they stop for a blink on the player's screen.
-- throw: the last of a row. launch: up into the air. lift: only those who are up there already.
-- spike: down from there. hurl: the first of them is grabbed and thrown that way.
-- counter: after a perfect block or dodge.
type Blow = {
	push: (Vector3 | number)?,
	heavy: boolean?,
	throw: boolean?,
	launch: number?,
	lift: number?,
	spike: boolean?,
	hurl: Vector3?,
	counter: boolean?,
}

local solid = RaycastParams.new()
solid.FilterType = Enum.RaycastFilterType.Include
solid.RespectCanCollide = true

-- Moves a thrown guard, up to the first wall. Returns whether it hit one.
local function fling(unit: Army.Unit, way: Vector3): boolean
	if way.Magnitude < 4 then
		unit.x += way.X
		unit.z += way.Z
		return false
	end
	solid.FilterDescendantsInstances = { workspace:FindFirstChild("Map") :: Instance }
	local from = Ground.point(unit.x, unit.z, 3 + Army.heightOf(unit))
	local hit = workspace:Raycast(from, way, solid)
	local far = if hit then math.max(hit.Distance - 1.5, 0) else way.Magnitude
	unit.x += way.Unit.X * far
	unit.z += way.Unit.Z * far
	return hit ~= nil
end

local function strike(player: Player, units: { Army.Unit }, damage: number, blow: Blow): boolean
	local hits: { any }, arcs: { any }, guards = {}, {}, false
	local leader, fight = Army.leaders[player], Fight.states[player]
	local now, air = os.clock(), Powers.Air
	Fight.landing = player
	local function hurt(unit: Army.Unit, amount: number, more: any)
		more.id, more.x, more.z = unit.id, unit.x, unit.z
		more.up, more.big = Army.heightOf(unit), unit.boss
		more.damage, more.kill = math.round(amount), unit.hp <= amount
		table.insert(hits, more)
		Army.hurt(unit, amount, player)
	end
	for _, unit in units do
		guards = guards or not unit.owner
		local more: any = { counter = blow.counter }
		local amount = damage * (if unit.owner then 1 else Config.Hero)
		if not unit.owner and math.random() < Powers.Crit.chance then
			amount *= Powers.Crit.mult
			more.crit = true
		end
		if unit.brokenUntil and now < unit.brokenUntil then
			amount *= Powers.Broken.mult
		end
		local crowd: { Army.Unit } = {}
		if not unit.boss then
			local high = Army.heightOf(unit)
			local out = blow.push or 0
			if typeof(out) == "number" then
				local way = Vector3.new(unit.x - leader.x, 0, unit.z - leader.z)
				out = if way.Magnitude > 0.1 then way.Unit * out else Vector3.zero
			end
			if blow.hurl and unit == units[1] and high > 0.5 then
				out = blow.hurl
				amount *= air.hurlMult
				more.hurl = true
			end
			more.wall = fling(unit, out :: Vector3)
			if (out :: Vector3).Magnitude > 6 then -- whoever stands where it lands is hit too
				for _, other in Army.units do
					if
						other ~= unit
						and not other.boss
						and not other.owner
						and not unit.owner
						and Army.distance(other.x, other.z, unit.x, unit.z) < 3.5
						and not table.find(units, other)
					then
						table.insert(crowd, other)
					end
				end
			end
			if high < 0.5 then
				unit.airHits = 0
			end
			local tough = if unit.kind == "Tank" then 0.85 else 1
			local count = unit.airHits or 0
			if high > 0.5 and (blow.spike or count >= air.most) then
				unit.airHits = count + 1
				table.insert(
					arcs,
					Army.launch(unit, air.spike, if count < air.most then air.bounce else 0)
				)
				more.spike = true
			elseif high > 0.5 and (blow.lift or blow.launch) then
				unit.airHits = count + 1
				table.insert(arcs, Army.launch(unit, blow.lift or air.lift))
			elseif blow.launch and high <= 0.5 then
				table.insert(arcs, Army.launch(unit, blow.launch * tough))
				more.launch = true
			end
		end
		hurt(unit, amount, more)
		if more.wall or #crowd > 0 then
			if not unit.dead then
				unit.busy = math.max(unit.busy or 0, now + 1)
				hurt(unit, amount * Powers.Crash, { crash = true })
			end
			for _, other in crowd do
				other.busy = math.max(other.busy or 0, now + 0.6)
				hurt(other, amount * Powers.Crash, { crash = true })
			end
		end
	end
	Fight.landing = nil
	if #arcs > 0 then
		Wire.get("Fx"):FireAllClients("Arcs", arcs)
	end
	if #hits > 0 then
		if fight then
			fight.streak = if now - fight.streakAt > Powers.Streak.keep then 1 else fight.streak + 1
			fight.streakAt = now
		end
		Wire.get("Fx")
			:FireClient(player, "Hits", hits, if blow.throw then "throw" else blow.heavy == true)
	end
	return guards -- only these charge the finishing move: a fight between players pays nothing
end

-- Whether another player can hurt this one now.
local function exposed(player: Player): boolean
	local leader, fight = Army.leaders[player], Fight.states[player]
	return leader ~= nil
		and fight ~= nil
		and leader.alive
		and not leader.boat
		and not Fight.isSafe(fight)
		and os.clock() > fight.freshUntil
		and not Rules.inTown(leader.x, leader.z)
		-- a cage cannot be lost in the arena: whoever carries one only looks on
		and not (Rules.inArena(leader.x, leader.z) and Camps.carriedBy(player) ~= nil)
end

Army.onCloneHit = function(rival, damage, by)
	local human = rival.Character and rival.Character:FindFirstChildOfClass("Humanoid")
	if human and exposed(rival) then
		Army.engage(by, rival)
		local fight, now = Fight.states[rival], os.clock()
		local taken, left =
			Rules.armyDamage(damage, human.MaxHealth, fight.armyLeft, fight.armyAt, now)
		if taken >= 1 then -- otherwise the army has done all it may for now
			fight.armyLeft, fight.armyAt = left, now
			Fight.onRivalHit(rival, taken, by)
		end
	end
end

-- The other players for whom `test` holds and who may be hurt: nobody in the town or on a boat,
-- nobody who has just started, and nothing at all from someone who stands in the town.
local function rivals(player: Player, test: (number, number, number) -> boolean): { Player }
	local found = {}
	local me = Army.leaders[player]
	if not me or me.boat or Rules.inTown(me.x, me.z) then
		return found
	end
	local inside = Rules.inArena(me.x, me.z)
	for other, leader in Army.leaders do
		local fight = Fight.states[other]
		if
			other ~= player
			and fight
			and exposed(other)
			and Rules.inArena(leader.x, leader.z) == inside -- nobody hits over the wall of the arena
			and test(leader.x, leader.z, 1)
		then
			table.insert(found, other)
		end
	end
	return found
end

-- throw: the way they fly. up: and how fast up.
local function strikeRivals(
	player: Player,
	list: { Player },
	damage: number,
	ult: boolean?,
	throw: Vector3?,
	up: number?
)
	local hits, now = {}, os.clock()
	local mine = Fight.states[player]
	for _, other in list do
		local human = other.Character and other.Character:FindFirstChildOfClass("Humanoid")
		local leader = Army.leaders[other]
		if human and leader then
			local taken = if mine and mine.arena
				then Rules.arenaDamage(damage, mine.plain, human.MaxHealth, ult)
				else Rules.duelDamage(damage, human.MaxHealth, ult)
			table.insert(hits, {
				user = other.UserId,
				x = leader.x,
				z = leader.z,
				up = leader.up,
				damage = math.round(taken),
				kill = taken >= human.Health,
			})
			Army.engage(player, other)
			local theirs = Fight.states[other]
			if throw and not theirs.blockAt and now > theirs.thrownAt then
				-- thrown again and again they break free: nobody is kept in the air for ever
				theirs.thrown = if now - theirs.thrownAt > 3 then 1 else theirs.thrown + 1
				theirs.thrownAt = now
				if theirs.thrown >= Powers.Air.rivals then
					theirs.thrown = 0
					theirs.thrownAt = now + Powers.Air.free
				end
				Wire.get("Fx"):FireAllClients(
					"Thrown",
					{ user = other.UserId, dx = throw.X, dz = throw.Z, up = up }
				)
			end
			Fight.onRivalHit(other, taken, player, ult)
		end
	end
	if #hits > 0 then
		if mine and mine.arena and not ult then
			mine.arena = math.min(100, mine.arena + Config.Arena.charge)
		end
		Wire.get("Fx"):FireClient(player, "Hits", hits)
	end
end

-- Two weapons meet: sparks for everyone near, and those who swung are pushed apart.
local function clash(a: Player, x: number, z: number, b: Player?)
	local leader = Army.leaders[a]
	Wire.get("Fx"):FireAllClients("Clash", {
		x = (leader.x + x) / 2,
		z = (leader.z + z) / 2,
		users = { a.UserId, if b then b.UserId else nil },
	})
end

-- A guard's blow at a player who is swinging at it: the weapons meet and nobody is hurt.
function Fight.parries(player: Player, unit: Army.Unit): boolean
	local fight, now = Fight.states[player], os.clock()
	if
		not fight
		or now < fight.restUntil
		or unit.boss
		or unit.kind == "Archer"
		or not Rules.meets(fight.swing, unit.x, unit.z, now)
	then
		return false
	end
	fight.restUntil = now + Config.Clash.restGuard
	fight.swing = nil
	clash(player, unit.x, unit.z)
	local leader = Army.leaders[player]
	local way = flat(Vector3.new(unit.x - leader.x, 0, unit.z - leader.z)) or Vector3.zAxis
	unit.x += way.X * 3
	unit.z += way.Z * 3
	unit.cool += 0.4
	return true
end

-- A plain hit on players counts a moment later, so that a swing against it can still meet it.
local function swingAtRivals(
	player: Player,
	fight: State,
	swing: Rules.Swing,
	damage: number,
	single: boolean,
	throw: Vector3?,
	up: number?
)
	task.delay(Config.Clash.wait, function()
		local me, now = Army.leaders[player], os.clock()
		if not me or not me.alive then
			return
		end
		local list = rivals(player, function(x, z, extra)
			return Rules.meets({
				at = now,
				x = me.x,
				z = me.z,
				dx = swing.dx,
				dz = swing.dz,
				reach = swing.reach - 3 + extra,
			}, x, z, now)
		end)
		if not single then
			for index = #list, 1, -1 do -- a blade does not meet someone far above
				if math.abs(Army.leaders[list[index]].up - me.up) > Powers.Air.reach then
					table.remove(list, index)
				end
			end
		end
		table.sort(list, function(a, b)
			local one, two = Army.leaders[a], Army.leaders[b]
			return Army.distance(one.x, one.z, me.x, me.z) < Army.distance(two.x, two.z, me.x, me.z)
		end)
		if single then
			list = { list[1] }
		elseif fight.swing ~= swing then
			return -- this swing has met another weapon already
		end
		for _, other in list do
			local theirs = Fight.states[other]
			if
				not single
				and now > math.max(fight.restUntil, theirs.restUntil)
				and Rules.meets(theirs.swing, me.x, me.z, now)
			then
				fight.restUntil, theirs.restUntil = now + Config.Clash.rest, now + Config.Clash.rest
				fight.swing, theirs.swing = nil, nil
				local leader = Army.leaders[other]
				Army.engage(player, other)
				clash(player, leader.x, leader.z, other)
				return
			end
		end
		strikeRivals(player, list, damage, nil, throw, up)
	end)
end

-- Fills the finishing move a little.
function Fight.charge(profile: Rules.Profile, fight: State, power: number)
	if os.clock() > fight.noGainUntil then
		profile.power = math.min(100, profile.power + power)
	end
end

local function gain(profile: Rules.Profile, fight: State, power: number)
	local row = Powers.Streak
	local share = math.min(fight.streak, row.most) / row.most
	Fight.charge(profile, fight, power * (1 + row.gain * share))
	if profile.style == "Giant" then
		fight.grow = math.min(1, fight.grow + Powers.Grow.hit)
		fight.grewAt = os.clock()
	end
end

-- A blow of the class's own weapon has landed: the player learns from it.
local function train(player: Player, profile: Rules.Profile, fight: State)
	if fight.hand ~= "weapon" then
		return
	end
	local most = Powers.Mastery.hits[#Powers.Mastery.hits]
	if (profile.mastery[profile.style] or 0) >= most then
		return
	end
	local level = Rules.useWeapon(profile)
	Wire.get("Fx"):FireClient(player, "Mastery", {
		style = profile.style,
		landed = profile.mastery[profile.style],
		level = level, -- only when it is a new one
	})
end

local function damageOf(profile: Rules.Profile, fight: State, mult: number): number
	return Rules.swordDamage(profile) * mult * (1 + fight.grow * Powers.Grow.damage)
end

-- Clones who are told to charge add a blow of their own to the last hit of a row.
local function joinIn(player: Player, foe: Army.Unit)
	local leader = Army.leaders[player]
	if leader.order ~= "charge" or foe.dead or foe.owner then
		return
	end
	local ids = {}
	for _, unit in Army.units do
		if
			unit.owner == player
			and not unit.working
			and not unit.aboard
			and #ids < 3
			and Army.distance(unit.x, unit.z, foe.x, foe.z) < 25
		then
			table.insert(ids, unit.id)
			local angle = #ids * 2.1
			unit.x, unit.z = foe.x + math.cos(angle) * 4.5, foe.z + math.sin(angle) * 4.5
			unit.hits += 1
			unit.cool = unit.rate
			unit.target = foe
			Army.hurt(foe, unit.damage, player)
			if foe.dead then
				break
			end
		end
	end
	if #ids > 0 then
		Wire.get("Fx"):FireClient(player, "Joint", { ids = ids, x = foe.x, z = foe.z })
	end
end

-- A guard thrown at a clone of the player is knocked back to them.
local function passBack(player: Player, foe: Army.Unit)
	task.delay(0.4, function()
		local leader = Army.leaders[player]
		if not leader or leader.order ~= "charge" or foe.dead or foe.boss or foe.owner then
			return
		end
		for _, unit in Army.units do
			if
				unit.owner == player
				and not unit.working
				and not unit.aboard
				and Army.distance(unit.x, unit.z, foe.x, foe.z) < 7
			then
				local way = Vector3.new(leader.x - foe.x, 0, leader.z - foe.z)
				if way.Magnitude > 7 then
					unit.hits += 1
					strike(
						player,
						{ foe },
						unit.damage * 1.5,
						{ push = way.Unit * math.min(way.Magnitude - 5, 10), launch = 16 }
					)
					Wire.get("Fx"):FireClient(player, "Joint", { ids = { unit.id }, pass = true })
				end
				return
			end
		end
	end)
end

-- Whether the special kind of hit a client asks for is possible now; otherwise it is a plain one.
local function kindOf(
	leader: Army.Leader,
	fight: State,
	kind: any,
	last: boolean,
	star: boolean
): string?
	local now = os.clock()
	if type(kind) ~= "string" or not Powers.Hits[kind] then
		return nil
	elseif kind == "slam" then
		return if leader.peak > 5 and now - leader.peakAt < 1.2 then kind else nil
	elseif star then
		return nil
	elseif kind == "up" or kind == "stab" then
		return if last then kind else nil
	elseif kind == "heavy" then
		return if now - fight.comboAt > Powers.Heavy.full * 0.85 then kind else nil
	elseif kind == "dash" then
		return if now - fight.dashAt < 0.7 then kind else nil
	elseif kind == "leap" then
		return if ready(fight, "leap", 1.2) then kind else nil
	end
	-- "air" and "spike": which of them it is follows from the row
	return if leader.peak > 2.5 and now - leader.peakAt < 0.6
		then (if last then "spike" else "air")
		else nil
end

function Fight.swing(
	player: Player,
	profile: Rules.Profile,
	fight: State,
	direction: any,
	asked: any?
)
	local way = flat(direction)
	local attack, look = Powers.plain(profile.style, fight.hand)
	local star = Powers.Styles[look].far == true -- a star or an arrow: no weapon to clash with, and no row of hits
	local begun, combo = os.clock(), Powers.Combo
	if
		not way
		or fight.hand == "empty"
		or not mayFight(player, fight)
		or begun < (fight.readyAt.attack or 0)
	then
		return
	end
	local here = Army.leaders[player]
	local step = if star
		then 1
		else Rules.comboNext(fight.combo, begun - fight.comboAt, attack.cooldown)
	local kind = kindOf(here, fight, asked, step == combo.hits, star)
	local special = if kind then Powers.Hits[kind] else {}
	local inRow = kind == nil or kind == "up" or kind == "stab" or kind == "air" or kind == "spike"
	local wait = if kind and special.wait
		then attack.cooldown * special.wait
		else Rules.comboWait(step, attack.cooldown)
	if not ready(fight, "attack", wait) then
		return
	end
	Fight.block(player, fight, false)
	if inRow then
		fight.combo = step
	end
	fight.comboAt = begun
	local last = inRow and step == combo.hits
	local hit = {
		user = player.UserId,
		style = look,
		dx = way.X,
		dz = way.Z,
		size = fight.size,
		step = step,
		kind = kind,
	}
	for other in Army.leaders do -- the player's own screen shows it already
		if other ~= player then
			Wire.get("Fx"):FireClient(other, "Swing", hit)
		end
	end
	local range = attack.range * (1 + fight.grow * Powers.Grow.size) * (special.reach or 1)
	local swing: Rules.Swing =
		{ at = begun, x = here.x, z = here.z, dx = way.X, dz = way.Z, reach = range }
	fight.swing = if star then nil else swing
	fight.freshUntil = 0
	local counter = begun < fight.counterUntil
	fight.counterUntil = if counter then 0 else fight.counterUntil
	local mult = attack.mult * (special.mult or (if last then combo.last else 1))
	if kind == "slam" then -- the higher, the harder
		mult *= 1 + math.clamp((here.peak - 6) / 20, 0, 0.6)
	end
	local damage = damageOf(profile, fight, mult * (if counter then Powers.Guard.counter else 1))
	local thrown = if special.launch then way * 0.35 elseif last then way else nil
	local function land()
		local leader = Army.leaders[player]
		if not leader or not leader.alive then
			return
		end
		local units
		if special.radius then
			local function touched(x: number, z: number, extra: number): boolean
				return Army.distance(x, z, leader.x, leader.z)
					<= special.radius * fight.size + extra
			end
			units = Army.inside(player, touched)
			strikeRivals(player, rivals(player, touched), damage, nil, way * 0.3, special.launch)
		else
			units = Army.inFront(player, way.X, way.Z, range)
		end
		if not star then
			-- a slam comes with the ground; the height, read ten times a second, may still be the one before
			local high = if kind == "slam" then 0 else leader.up
			for index = #units, 1, -1 do -- too high or too low for the blade, or beside a stab
				local unit = units[index]
				local to = Vector3.new(unit.x - leader.x, 0, unit.z - leader.z)
				if
					math.abs(Army.heightOf(unit) - high) > Powers.Air.reach * unit.scale
					or (special.narrow and to.Magnitude > 4 and to.Unit:Dot(way) < special.narrow)
				then
					table.remove(units, index)
				end
			end
		end
		-- one star is for whoever is nearest, and guards come first
		if not special.radius and (not star or #units == 0) then
			swingAtRivals(player, fight, swing, damage, star, thrown, special.launch)
		end
		if star then
			table.sort(units, function(a, b)
				return Army.distance(a.x, a.z, leader.x, leader.z)
					< Army.distance(b.x, b.z, leader.x, leader.z)
			end)
			units = { units[1] }
		end
		local grabs = kind == "spike" and profile.style == "Giant"
		if grabs then -- whoever is nearest
			table.sort(units, function(a, b)
				return Army.distance(a.x, a.z, leader.x, leader.z)
					< Army.distance(b.x, b.z, leader.x, leader.z)
			end)
		end
		local plain = last and not special.launch and not special.spike
		if
			strike(player, units, damage, {
				push = way * (special.push or (if plain then combo.push else 2)),
				throw = plain,
				heavy = special.launch ~= nil or special.spike or counter,
				launch = special.launch,
				lift = if kind == "air" then Powers.airLift(attack.cooldown) else nil,
				spike = special.spike,
				hurl = if grabs then way * Powers.Air.hurl else nil,
				counter = counter or nil,
			})
		then
			gain(profile, fight, Powers.Gain.attack * wait)
			train(player, profile, fight)
		end
		if last then
			for _, unit in units do
				if not unit.boss and not unit.dead then
					unit.busy = math.max(unit.busy or 0, os.clock() + combo.stun)
					if plain then
						passBack(player, unit)
					end
				end
			end
			if units[1] then
				joinIn(player, units[1])
			end
		end
	end
	if last and kind == nil then
		task.delay(combo.land, land)
	elseif kind == "up" or kind == "heavy" or kind == "stab" then
		task.delay(0.1, land)
	else
		land()
	end
end

-- Blocks: held up, it takes most of a blow from the front; just in time it takes all of it.
function Fight.block(player: Player, fight: State, on: boolean)
	local now = os.clock()
	if not on then
		if fight.blockAt then
			fight.blockAt = nil
			fight.blockRest = now + Powers.Guard.again
			player:SetAttribute("Blocks", nil)
		end
	elseif not fight.blockAt and mayFight(player, fight) then
		fight.blockAt = now
		player:SetAttribute("Blocks", true) -- every screen shows the pose
	end
end

-- What a blow still does to someone who may be blocking or dashing away.
function Fight.defend(
	player: Player,
	damage: number,
	from: any,
	unit: Army.Unit?,
	rival: Player?,
	ult: boolean?
): number
	local fight, leader = Fight.states[player], Army.leaders[player]
	local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not fight or not leader or not human or ult then
		return damage
	end
	local rule, now, fx = Powers.Guard, os.clock(), Wire.get("Fx")
	damage *= fight.armour * (if now < fight.wallUntil then Powers.Moves.IronWall.through else 1)
	if now - fight.dashAt < rule.dodge then
		if fight.counterUntil < now + rule.counterFor - 0.5 then -- once for each dash
			fight.counterUntil = now + rule.counterFor
			for _, each in Army.units do -- those around lose their rhythm
				if
					not each.owner
					and not each.boss
					and Army.distance(each.x, each.z, leader.x, leader.z) < 22
				then
					each.busy = math.max(each.busy or 0, now + 0.8)
				end
			end
			fx:FireAllClients("Dodge", { user = player.UserId })
		end
		return 0
	end
	if not fight.blockAt then
		return damage
	end
	local way = if from then Vector3.new(from.x - leader.x, 0, from.z - leader.z) else Vector3.zero
	if way.Magnitude > 2 and leader.look and way.Unit:Dot(leader.look) < -0.1 then
		return damage -- from behind
	end
	local data = {
		user = player.UserId,
		x = if from then from.x else leader.x,
		z = if from then from.z else leader.z,
	}
	if from and now - fight.blockAt < rule.perfect and fight.blockAt > fight.blockRest then
		fight.counterUntil = now + rule.counterFor
		fight.guard = math.min(1, fight.guard + 0.3)
		if unit and not unit.boss then
			unit.busy = math.max(unit.busy or 0, now + rule.stun)
			fx:FireAllClients("Dizzy", { id = unit.id, seconds = rule.stun })
			if unit.kind == "Archer" then -- the arrow flies back; not in the middle of the army's own turn
				fx:FireAllClients("ArrowBack", { user = player.UserId, id = unit.id })
				task.delay(0.15, function()
					if not unit.dead and Army.units[unit.id] and Army.leaders[player] then
						strike(player, { unit }, damage * rule.back, { heavy = true })
					end
				end)
			end
			fling(unit, if way.Magnitude > 0.1 then way.Unit * 4 else Vector3.zero)
		elseif rival then
			fx:FireAllClients("Thrown", {
				user = rival.UserId,
				dx = if way.Magnitude > 0.1 then way.Unit.X else 0,
				dz = if way.Magnitude > 0.1 then way.Unit.Z else 1,
				soft = true,
			})
		end
		fx:FireAllClients("Perfect", data)
		return 0
	end
	local rest, guard = Rules.blocked(damage, human.MaxHealth, fight.guard, from == nil)
	fight.guard = guard
	if guard <= 0 then
		Fight.block(player, fight, false)
		fight.brokenUntil = now + rule.broken
		fx:FireAllClients("GuardBreak", data)
	else
		fx:FireAllClients("Blocked", {
			user = data.user,
			x = data.x,
			z = data.z,
			left = guard, -- for the bar on the player's own screen
		})
	end
	return rest
end

-- The others see how a player flips, rolls or lands. Only a picture, so nothing is checked but the name;
-- a flip is a jump in the air and costs energy.
local POSES = { Flip = true, Roll = true, Land = true, Kick = true, Dive = true }
function Fight.pose(player: Player, fight: State, name: any, direction: any)
	local way = flat(direction)
	if type(name) ~= "string" or not POSES[name] or not way then
		return
	elseif name == "Flip" and not pay(fight, Powers.Air.energy) then
		return
	end
	for other, leader in Army.leaders do
		local me = Army.leaders[player]
		if other ~= player and Army.distance(leader.x, leader.z, me.x, me.z) < 140 then
			Wire.get("Fx"):FireClient(
				other,
				"Pose",
				{ user = player.UserId, name = name, dx = way.X, dz = way.Z }
			)
		end
	end
end

-- A dash moves only the player's own body; the others get to see it.
-- air: where it began; only the picture depends on it.
function Fight.dash(player: Player, fight: State, direction: any, slide: boolean?, air: boolean?)
	local way = flat(direction)
	if
		not way
		or not mayFight(player, fight)
		or not ready(fight, "dash", Powers.Dash.cooldown, Powers.Dash.energy)
	then
		return
	end
	fight.dashAt = os.clock()
	if slide then -- low on the ground, under every blade
		Fight.block(player, fight, false)
		fight.slideUntil = fight.dashAt + 0.4
	end
	for other in Army.leaders do
		if other ~= player then
			Wire.get("Fx"):FireClient(
				other,
				"Dash",
				{ user = player.UserId, dx = way.X, dz = way.Z, slide = slide, air = air }
			)
		end
	end
end

function Fight.move(
	player: Player,
	profile: Rules.Profile,
	fight: State,
	slot: any,
	direction: any,
	aim: any
)
	local style = Powers.Styles[profile.style]
	local name = if slot == 1 or slot == 2 then style.moves[slot] else nil
	local way = flat(direction)
	-- with an egg on the back: plain hits, blocks and dodges, but nothing big
	if not name or not way or not mayFight(player, fight) or Camps.carriedBy(player) then
		return
	end
	local move = Powers.Moves[name]
	if not fight.quick and not Rules.hasMove(profile, slot) then
		return
	elseif not ready(fight, name, move.cooldown, Rules.moveCost(profile, slot)) then
		return
	end
	fight.freshUntil = 0
	local leader = Army.leaders[player]
	local from = Vector3.new(leader.x, 0, leader.z)
	local size = 1 + fight.grow * Powers.Grow.size
	local at = from
	if move.shape == "front" then
		at = from + way * move.ahead * size
	elseif move.shape == "aim" then
		at = from + way * move.reach * 0.6
		if typeof(aim) == "Vector3" and aim == aim and aim.Magnitude < 1e5 then
			local off = Vector3.new(aim.X - from.X, 0, aim.Z - from.Z)
			at = from + (if off.Magnitude > move.reach then off.Unit * move.reach else off)
		end
	end
	if move.wall then
		fight.wallUntil = os.clock() + move.delay + move.wall
	end
	local radius = move.radius * size
	local prey: Army.Unit? = nil
	if move.shape == "through" then
		local unit = if type(aim) == "number" then Army.units[aim] else nil
		if
			unit
			and Army.hostile(player, unit)
			and not unit.dead
			and Army.distance(unit.x, unit.z, from.X, from.Z) < move.reach + 8
		then
			prey = unit
			fight.dodgeUntil = os.clock() + move.charge + move.times * move.every
			if not unit.boss then -- held in place, so no pass misses
				unit.busy = fight.dodgeUntil
			end
		end
	end
	Wire.get("Fx"):FireAllClients("Move", {
		user = player.UserId,
		move = name,
		x = from.X,
		z = from.Z,
		dx = way.X,
		dz = way.Z,
		atX = at.X,
		atZ = at.Z,
		size = size,
		prey = prey and prey.id,
	})
	if move.shape == "through" then
		local gained = false
		local along = if prey then 0 else move.long
		for pass = 1, if prey then move.times else 1 do
			task.delay(move.charge + (pass - 0.5) * move.every, function()
				if not Army.leaders[player] then
					return
				end
				if prey then
					at = Vector3.new(prey.x, 0, prey.z)
				end
				local function touched(x: number, z: number, extra: number): boolean
					local ox, oz = x - at.X, z - at.Z
					local on = math.clamp(ox * way.X + oz * way.Z, 0, along)
					return Army.distance(ox, oz, way.X * on, way.Z * on) <= radius + extra
				end
				local units = Army.inside(player, touched)
				local mult = if prey then move.mult else move.mult * 3
				strikeRivals(player, rivals(player, touched), damageOf(profile, fight, mult))
				if
					strike(player, units, damageOf(profile, fight, mult), {
						push = 0.2,
						heavy = true,
						lift = Powers.Air.lift * 0.5,
					}) and not gained
				then
					gained = true
					gain(profile, fight, Powers.Gain.move)
					train(player, profile, fight)
				end
			end)
		end
		return
	end
	local times = move.times or 1
	local gained = false
	for each = 0, times - 1 do
		task.delay(move.delay + each * (move.every or 0), function()
			if not Army.leaders[player] then
				return
			end
			if move.shape == "self" then -- stays with the player
				at = Vector3.new(leader.x, 0, leader.z)
			end
			local along = if move.shape == "line" then move.long else 0
			local function touched(x: number, z: number, extra: number): boolean
				local ox, oz = x - at.X, z - at.Z
				local on = math.clamp(ox * way.X + oz * way.Z, 0, along)
				return Army.distance(ox, oz, way.X * on, way.Z * on) <= radius + extra
			end
			local units = Army.inside(player, touched)
			strikeRivals(player, rivals(player, touched), damageOf(profile, fight, move.mult))
			if
				strike(player, units, damageOf(profile, fight, move.mult), {
					push = move.push or 0.6,
					heavy = true,
					launch = move.launch,
					lift = Powers.Air.lift * 0.6,
				}) and not gained
			then
				gained = true
				gain(profile, fight, Powers.Gain.move)
				train(player, profile, fight)
			end
		end)
	end
end

function Fight.ult(player: Player, profile: Rules.Profile, fight: State, direction: any)
	local way = flat(direction)
	local power = fight.arena or profile.power
	if
		not way
		or not mayFight(player, fight)
		or Camps.carriedBy(player)
		or (power < 100 and not fight.quick)
	then
		return
	end
	local ult = Powers.Ult
	local windup, length = Powers.ultTime(profile.ult)
	local leader = Army.leaders[player]
	-- aimed at whoever is nearest ahead, so the moment is about them
	local ahead, near = ult.ahead, 45
	for _, unit in Army.inFront(player, way.X, way.Z, near) do
		local far = Army.distance(unit.x, unit.z, leader.x, leader.z)
		if far < near then
			near = far
			ahead = math.max(far, ult.least)
			way = flat(Vector3.new(unit.x - leader.x, 0, unit.z - leader.z)) or way
		end
	end
	local at = Vector3.new(leader.x, 0, leader.z) + way * ahead
	if fight.arena then
		fight.arena = 0
	else
		profile.power = 0
	end
	fight.freshUntil = 0
	fight.noGainUntil = os.clock() + length + 0.5
	fight.safeUntil = os.clock() + length
	local function touched(x: number, z: number, extra: number): boolean
		return Army.distance(x, z, at.X, at.Z) <= ult.radius + extra
	end
	local function caught()
		return Army.inside(player, touched)
	end
	local foes = {}
	for _, unit in caught() do -- everyone in it stops and stares
		unit.busy = os.clock() + windup + 0.2
		if #foes < 14 then
			table.insert(foes, { x = unit.x, z = unit.z })
		end
	end
	Wire.get("Fx"):FireAllClients("Ult", {
		user = player.UserId,
		ult = profile.ult,
		x = at.X,
		z = at.Z,
		dx = way.X,
		dz = way.Z,
		fx = leader.x,
		fz = leader.z,
		foes = foes,
	})
	local damage = Rules.swordDamage(profile) * ult.mult
	task.delay(windup, function()
		if Army.leaders[player] then
			strikeRivals(player, rivals(player, touched), damage, true)
			strike(player, caught(), damage, { push = 6 })
		end
	end)
end

-- Every tick: tells the player their power and lets a Giant shrink again.
function Fight.step(player: Player, profile: Rules.Profile, fight: State, dt: number)
	local me = Army.leaders[player]
	fight.plain = Rules.swordDamage(profile)
	if me and me.alive and Rules.inArena(me.x, me.z) then
		if not fight.arena then
			fight.arena = 0
			Wire.get("Fx"):FireClient(player, "Say", "Arena: no familiars, nothing to win or lose")
		end
	else
		fight.arena = nil
	end
	if fight.quick then
		if fight.arena then
			fight.arena = 100
		else
			profile.power = 100
		end
	end
	if fight.blockAt and not Army.leaders[player].alive then
		Fight.block(player, fight, false)
	end
	if not fight.blockAt then
		fight.guard = math.min(1, fight.guard + Powers.Guard.refill * dt)
	end
	local leader = Army.leaders[player]
	fight.tellAt = (fight.tellAt or 0) + dt
	if leader and leader.tally and fight.tellAt > 0.5 then -- what the clones did, for the small numbers
		fight.tellAt = 0
		local list = {}
		for unit, damage in leader.tally do
			table.insert(
				list,
				{ id = unit.id, x = unit.x, z = unit.z, damage = math.round(damage) }
			)
			if #list >= 6 then
				break
			end
		end
		leader.tally = nil
		Wire.get("Fx"):FireClient(player, "Clones", list)
	end
	local power = fight.arena or profile.power
	if power ~= fight.sent then
		fight.sent = power
		Wire.get("Fx"):FireClient(player, "Power", power)
	end
	fight.armour = Powers.Styles[profile.style].armour or 1
	if profile.style ~= "Giant" then
		fight.grow = 0
	elseif os.clock() - fight.grewAt > Powers.Grow.hold then
		fight.grow = math.max(0, fight.grow - Powers.Grow.fade * dt)
	end
	local character = player.Character
	local human = character and character:FindFirstChildOfClass("Humanoid")
	local size = if Camps.carriedBy(player)
		then fight.size -- the cage on the back must not change size on the way
		else (Powers.Styles[profile.style].tall or 1)
			* (1 + math.round(fight.grow * 6) / 6 * Powers.Grow.size)
	if character and human and human.Health > 0 and math.abs(size - fight.size) > 0.01 then
		fight.size = size
		character:ScaleTo(size)
	end
end

return Fight
