--!strict
-- Tools for playtesters: every mechanic can be reached at once. The menu (client/TestMenu.luau) and
-- the chat commands ("/coins 5000") both end in Tester.run. In the live game only the
-- owner and named testers can use it: see Config.isTester.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Config = require(ReplicatedStorage.Shared.Config)
local Journey = require(ReplicatedStorage.Shared.Journey)
local Powers = require(ReplicatedStorage.Shared.Powers)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Army = require(script.Parent.Army)
local Camps = require(script.Parent.Camps)
local Dungeon = require(script.Parent.Dungeon)
local Land = require(script.Parent.Land)
local Valley = require(script.Parent.Valley)

local Tester = {}
local lending = false -- everybody on this server has everything: see Tester.lend
local game_: any = nil -- what the main script lends: session, tell, muster, open, dress

-- The key of a table a tester means: "gloop" finds "King Gloop", "black" finds "BlackSun".
local function find(list: { [any]: any }, word: string?): any
	local wanted = string.gsub(string.lower(word or ""), "%W", "")
	if wanted == "" then
		return nil
	end
	for key, value in list do
		for _, name in { key, value, if type(value) == "table" then value.name else nil } :: { any } do
			if
				type(name) == "string"
				and string.find(string.gsub(string.lower(name), "%W", ""), wanted, 1, true)
			then
				return key
			end
		end
	end
	return nil
end

local function nearestCamp(player: Player, test: (Camps.Camp) -> boolean): Camps.Camp?
	local leader = Army.leaders[player]
	local best, least = nil, math.huge
	for _, camp in Camps.list do
		local far = Army.distance(camp.x, camp.z, leader.x, leader.z)
		if test(camp) and far < least then
			best, least = camp, far
		end
	end
	return best
end

local function goCamp(player: Player, camp: Camps.Camp)
	local outside = camp.frame * CFrame.new(0, 0, Rules.campRadius(camp.level) + 26)
	Dungeon.goTo(player, outside.Position, outside.LookVector)
end

local function refreshClones(player: Player, session: any)
	for id, unit in session.units do -- made again with their new strength
		Army.remove(unit, "swap")
		session.units[id] = nil
	end
	session.down = {}
	game_.muster(player, session)
end

local function fillArmy(profile: Rules.Profile, mut: string)
	local kinds = { "Brawler", "Archer", "Tank" }
	profile.clones = {}
	for index = 1, Rules.room(profile) do
		Rules.addClone(profile, kinds[index % 3 + 1], mut)
	end
end

-- Every class, move and finishing move, every upgrade, the highest level and a full army.
local function giveAll(profile: Rules.Profile)
	profile.coins += 1000000
	profile.best = #Config.Camps
	profile.xp = Rules.xpFor(Config.Level.most)
	for name, upgrade in Config.Upgrades :: any do
		profile.levels[name] = upgrade.max
	end
	for name, ult in Powers.Ults do
		if not ult.style then
			profile.ults[name] = true
		end
	end
	for name in Powers.Styles do
		profile.classes[name] = true
		profile.mastery[name] = Powers.Mastery.hits[#Powers.Mastery.hits]
	end
	profile.step, profile.taught = "done", true -- no first steps to be shown
	fillArmy(profile, "Galaxy")
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local made = {}
	for key, each in value do
		made[key] = deepCopy(each)
	end
	return made
end

-- Lends a player everything. From here on the game works on a copy, so their real save stays exactly as it
-- was: nothing lent can get into it, and nothing earned meanwhile either. Only the sound sliders are shared.
function Tester.lend(session: any)
	if not session.own then
		local copy = deepCopy(session.profile)
		copy.volume = session.profile.volume
		session.own, session.profile = session.profile, copy
		giveAll(copy)
	end
end

function Tester.takeBack(session: any)
	if session.own then
		session.profile, session.own = session.own, nil
	end
end

-- Someone joins: they get everything too while it is lent. Called before their clones are made.
function Tester.joined(player: Player, session: any)
	if lending then
		Tester.lend(session)
		player:SetAttribute("Lent", true)
	end
end

local function setLending(on: boolean)
	lending = on
	for player, session in game_.sessions do
		if on then
			Tester.lend(session)
		else
			Tester.takeBack(session)
		end
		player:SetAttribute("Lent", on or nil)
		game_.dress(player, session)
		refreshClones(player, session)
		session.dirty = true
		game_.tell(
			player,
			"Say",
			if on
				then "Everybody has everything for now! Your own save waits unchanged"
				else "Everybody is back to their own save"
		)
	end
end

type Command = { use: string, help: string, run: (Player, any, { string }) -> string? }
local COMMANDS: { [string]: Command } = {
	give = {
		use = "/give all",
		help = "everything at once",
		run = function(player, session)
			giveAll(session.profile)
			game_.dress(player, session) -- the staff may be another one now
			refreshClones(player, session)
			return "You have everything!"
		end,
	},
	everyone = {
		use = "/everyone",
		help = "lends everything to everybody here, until they leave (again: off). Saves stay as they are",
		run = function()
			setLending(not lending)
			return ""
		end,
	},
	coins = {
		use = "/coins 5000",
		help = "adds coins",
		run = function(_, session, words)
			local amount = math.clamp(math.floor(tonumber(words[1]) or 10000), 0, 1e9)
			if words[1] == "0" then
				session.profile.coins = 0
				return "No coins"
			end
			session.profile.coins += amount
			return `+{amount} coins`
		end,
	},
	unlock = {
		use = "/unlock",
		help = "all clone types, weapons and finishing moves",
		run = function(player, session)
			session.profile.best = #Config.Camps
			for name in Powers.Styles do
				session.profile.classes[name] = true
			end
			game_.dress(player, session)
			for name, ult in Powers.Ults do
				if not ult.style then
					session.profile.ults[name] = true
				end
			end
			return "Weapons, clones and finishing moves unlocked"
		end,
	},
	level = {
		use = "/level 10",
		help = "your own level, 1 to the most",
		run = function(_, session, words)
			local level = math.clamp(math.floor(tonumber(words[1]) or 10), 1, Config.Level.most)
			session.profile.xp = Rules.xpFor(level)
			return `Level {level}`
		end,
	},
	mastery = {
		use = "/mastery 3",
		help = "how well you handle every weapon, 1 to the most",
		run = function(_, session, words)
			local steps = Powers.Mastery.hits
			local level = math.clamp(math.floor(tonumber(words[1]) or #steps), 1, #steps)
			for name in Powers.Styles do
				session.profile.mastery[name] = steps[level]
			end
			return `Mastery {level}`
		end,
	},
	upgrades = {
		use = "/upgrades 5",
		help = "sets every upgrade to a level, or the most",
		run = function(player, session, words)
			for name, upgrade in Config.Upgrades :: any do
				local level = math.floor(tonumber(words[1]) or 99)
				if level > 0 then -- the small steps of the first minutes do not count
					level += #(upgrade.first or {})
				end
				session.profile.levels[name] = math.clamp(level, 0, upgrade.max)
			end
			game_.dress(player, session) -- the staff may be another one now
			refreshClones(player, session)
			return "Upgrades set"
		end,
	},
	ready = {
		use = "/ready 5",
		help = "as the path wants you for a camp level; /ready 5 1: with 1 soldier, /ready 5 0: alone",
		run = function(player, session, words)
			local level = math.clamp(math.floor(tonumber(words[1]) or 1), 1, #Config.Camps)
			local profile = session.profile
			profile.best = level - 1
			profile.xp = Rules.xpFor(({ 1, 3, 6, 10, 17 })[level])
			for name in Config.Upgrades :: any do
				profile.levels[name] = 0
			end
			for each = 1, level do
				for _, need in (Journey.chapter(each) :: Journey.Chapter).ready do
					profile.levels[need.upgrade] = need.level
				end
			end
			if level > 1 then
				profile.step, profile.taught = "done", true
				Rules.giveStyle(profile, "Sword")
			end
			local most = if level == 1 then 0 else math.min(Config.Party, Rules.room(profile))
			local pods = if level == 1 then { "Normal" } else (Config.Camps :: any)[level - 1].pods
			local kinds = {}
			for _, kind in { "Brawler", "Archer", "Tank" } do
				if Rules.unlocked(profile, kind) then
					table.insert(kinds, kind)
				end
			end
			profile.clones = {}
			for index = 1, math.clamp(math.floor(tonumber(words[2]) or most), 0, most) do
				Rules.addClone(
					profile,
					kinds[index % #kinds + 1],
					pods[(index // #kinds) % #pods + 1]
				)
			end
			game_.dress(player, session)
			refreshClones(player, session)
			return `Ready for level {level} with {#profile.clones} fighters`
		end,
	},
	army = {
		use = "/army lava",
		help = "fills every place with clones of one mutation",
		run = function(player, session, words)
			local mut = find(Config.Mutations :: any, words[1]) or "Normal"
			fillArmy(session.profile, mut)
			refreshClones(player, session)
			return `A full {mut} army`
		end,
	},
	style = {
		use = "/style wizard",
		help = "sword, archer, giant, tank or wizard",
		run = function(player, session, words)
			local name = find(Powers.Styles, words[1])
			if not name then
				return nil
			end
			session.profile.best =
				math.max(session.profile.best, Journey.levelOf("class", name) or 0)
			Rules.giveStyle(session.profile, name)
			game_.dress(player, session)
			return Powers.Styles[name].name
		end,
	},
	ult = {
		use = "/ult black sun",
		help = "gives and picks a finishing move",
		run = function(_, session, words)
			local name = find(Powers.Ults, table.concat(words))
			if not name then
				return nil
			end
			session.profile.ults[name] = true
			session.profile.ult = name
			session.profile.power = 100
			return Powers.Ults[name].name .. " is ready"
		end,
	},
	power = {
		use = "/power",
		help = "fills the finishing move",
		run = function(_, session)
			session.profile.power = 100
			return "Power is full"
		end,
	},
	nowait = {
		use = "/nowait",
		help = "moves without waiting, power always full (again: off)",
		run = function(player, session)
			session.fight.quick = not session.fight.quick
			player:SetAttribute("NoWait", session.fight.quick)
			return if session.fight.quick then "No waiting: ON" else "No waiting: OFF"
		end,
	},
	god = {
		use = "/god",
		help = "nothing hurts you (again: off)",
		run = function(player, session)
			session.fight.safe = not session.fight.safe
			player:SetAttribute("God", session.fight.safe)
			return if session.fight.safe then "Nothing hurts you: ON" else "Nothing hurts you: OFF"
		end,
	},
	cage = {
		use = "/cage galaxy tank",
		help = "opens a cage with any mutation and clone type",
		run = function(player, session, words)
			local mut = find(Config.Mutations :: any, words[1]) or "Golden"
			local kind = find({ Brawler = true, Archer = true, Tank = true }, words[2]) or "Brawler"
			game_.open(player, session, kind, mut)
			return ""
		end,
	},
	egg = {
		use = "/egg",
		help = "a free egg",
		run = function(player, session)
			session.profile.coins += Config.Egg.price
			game_.egg(player, session)
			return ""
		end,
	},
	quest = {
		use = "/quest",
		help = "starts the first quest again",
		run = function(player, session)
			session.profile.best = math.max(session.profile.best, 1)
			session.profile.step = "first"
			Rules.startQuest(session.profile)
			game_.tell(player, "Quest", { done = false })
			return ""
		end,
	},
	go = {
		use = "/go 3",
		help = "town, arena, or the nearest guarded camp of a level",
		run = function(player, _, words)
			if words[1] == "arena" then
				local gate = Valley.arenaGate()
				Dungeon.goTo(player, gate.Position, gate.LookVector)
				return "Arena"
			end
			local level = tonumber(words[1])
			if not level then
				Dungeon.goTo(player, Land.townFrame() * Config.Arrive, Land.townFrame().LookVector)
				return "Town"
			end
			local camp = nearestCamp(player, function(each)
				return each.level == level and each.state == "guarded"
			end) or nearestCamp(player, function(each)
				return each.level == level
			end)
			if not camp then
				return nil
			end
			if camp.state ~= "guarded" then
				Camps.refill(camp)
			end
			goCamp(player, camp)
			return `Level {level} camp`
		end,
	},
	boss = {
		use = "/boss gloop",
		help = "kaboom, gloop or bonejaw: goes to that boss",
		run = function(player, _, words)
			local which = find(Config.Beasts, words[1])
			local camp = nearestCamp(player, function(each)
				return each.beast ~= nil and each.beast == which
			end)
			if not which or not camp then
				return nil
			end
			Camps.refill(camp)
			goCamp(player, camp)
			return Config.Beasts[which] .. " is waiting"
		end,
	},
	raid = {
		use = "/raid",
		help = "starts King Gloop's raid at once, /raid 5 in its fifth room; /raid next: beats the room you are in; /raid gate: to his gate",
		run = function(player, session, words)
			local run = Dungeon.of(player)
			if words[1] == "gate" then
				local gate = Dungeon.gates[1]
				Dungeon.goTo(player, gate.at, Vector3.xAxis)
				session.profile.keys = math.max(session.profile.keys, Config.Raid.first)
				return "At the gate, with enough eggs"
			elseif words[1] == "next" then
				for _, unit in table.clone(Army.units) do
					if run and unit.camp and unit.camp.run == run then
						Army.hurt(unit, unit.hp, player)
					end
				end
				return "Room beaten"
			elseif run then
				Dungeon.leave(player, true)
				return "Out again"
			end
			return if Dungeon.begin("King Gloop", { player }, tonumber(words[1]))
				then "Good luck"
				else "Every raid is full"
		end,
	},
	clear = {
		use = "/clear",
		help = "beats every guard of the nearest camp",
		run = function(player)
			local camp = nearestCamp(player, function(each)
				return each.state == "guarded"
			end)
			if camp then
				camp.fighters[player] = true
				for _, unit in table.clone(Army.units) do
					if unit.camp == camp then
						Army.hurt(unit, math.huge, player)
					end
				end
			end
			return "Camp cleared"
		end,
	},
	refill = {
		use = "/refill",
		help = "brings the guards of every camp back",
		run = function()
			for _, camp in Camps.list do
				if camp.state ~= "guarded" then
					Camps.refill(camp)
				end
			end
			return "All camps are guarded again"
		end,
	},
	reset = {
		use = "/reset",
		help = "starts over as a new player",
		run = function(player, session)
			Camps.drop(player)
			local volume = session.profile.volume
			for key, value in Rules.newProfile() :: any do
				session.profile[key] = value
			end
			session.profile.volume = volume
			session.fight.hand = "empty"
			game_.dress(player, session)
			session.fight.quick, session.fight.safe = false, false
			player:SetAttribute("NoWait", nil)
			player:SetAttribute("God", nil)
			refreshClones(player, session)
			return "You are a new player"
		end,
	},
}
COMMANDS.commands = {
	use = "/commands",
	help = "this list",
	run = function(player)
		local lines = {}
		for _, command in COMMANDS do
			table.insert(lines, `{command.use}  -  {command.help}`)
		end
		table.sort(lines)
		game_.tell(player, "TestHelp", lines)
		return ""
	end,
}

-- Runs one line, with or without its slash. Refuses everyone who is not a tester.
function Tester.run(player: Player, session: any, line: string)
	if not Config.isTester(player) then
		return
	end
	local words = string.split(string.gsub(string.gsub(line, "^%s*/?", ""), "%s+", " "), " ")
	local command = COMMANDS[string.lower(table.remove(words, 1) :: string)]
	if not command then
		game_.tell(player, "No", "Unknown command. Try /commands")
		return
	end
	local answer = command.run(player, session, words)
	session.dirty = true
	if answer == nil then
		game_.tell(player, "No", "Use it like this: " .. command.use)
	elseif answer ~= "" then
		game_.tell(player, "Say", answer)
	end
end

function Tester.start(tools: any)
	game_ = tools
	Players.PlayerRemoving:Connect(function(gone) -- without a tester nobody could end it
		if not lending then
			return
		end
		for _, player in Players:GetPlayers() do
			if player ~= gone and Config.isTester(player) then
				return
			end
		end
		game_.sessions[gone] = nil
		setLending(false)
	end)
	local folder = Instance.new("Folder")
	folder.Name = "TestCommands"
	for name in COMMANDS do
		local made = Instance.new("TextChatCommand")
		made.Name = name
		made.PrimaryAlias = "/" .. name
		made.AutocompleteVisible = Config.isTest() -- live players are not shown them
		made.Triggered:Connect(function(source: TextSource, text: string)
			local player = game:GetService("Players"):GetPlayerByUserId(source.UserId)
			local session = player and tools.session(player)
			if player and session then
				Tester.run(player, session, text)
			end
		end)
		made.Parent = folder
	end
	folder.Parent = TextChatService
end

return Tester
