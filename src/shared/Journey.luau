--!strict
-- The order in which a player gets everything: one chapter for each camp level, from the first clone
-- to the crater. This is the only place that says what unlocks when. Rules asks it what a player has,
-- the Journey window and the guide show it, scripts/pace.luau measures how long it takes.
local Config = require(script.Parent.Config)
local Powers = require(script.Parent.Powers)

-- A class is not given but put in the shop: see Rules.buyStyle.
-- kind: "class" (Powers.Styles), "clone" (Config.Kinds) or "ult" (Powers.Ults)
export type Unlock = { kind: string, name: string }
export type Need = { upgrade: string, level: number }
export type Chapter = {
	level: number, -- the camp level to beat; 0 is the start
	unlocks: { Unlock },
	-- the upgrades to have before that camp, in the order in which they help most: advice, never a lock
	ready: { Need },
}

local Journey = {}

local function class(name: string): Unlock
	return { kind = "class", name = name }
end
local function clone(name: string): Unlock
	return { kind = "clone", name = name }
end
local function need(upgrade: string, level: number): Need
	return { upgrade = upgrade, level = level }
end

-- A class and the clones that fight like it come together, a class of its own in between.
Journey.Chapters = {
	{ level = 0, unlocks = { clone("Brawler") }, ready = {} }, -- with bare fists
	{ level = 1, unlocks = { class("Sword"), class("Archer"), clone("Archer") }, ready = {} },
	{
		level = 2,
		unlocks = { class("Giant") },
		ready = {
			need("Sword", 3),
			need("Work", 1),
			need("Health", 4),
			need("Army", 1),
			need("Training", 1),
		},
	},
	{
		level = 3,
		unlocks = { class("Tank"), clone("Tank") },
		ready = {
			need("Work", 2),
			need("Army", 2),
			need("Training", 2),
			need("Sword", 5),
			need("Health", 5),
		},
	},
	{
		level = 4,
		unlocks = { class("Wizard") },
		ready = {
			need("Work", 3),
			need("Army", 4),
			need("Training", 3),
			need("Sword", 7),
			need("Health", 7),
		},
	},
	{
		level = 5,
		unlocks = { { kind = "ult", name = "BlackSun" } },
		ready = {
			need("Work", 4),
			need("Army", 5),
			need("Training", 5),
			need("Sword", 9),
			need("Health", 9),
		},
	},
} :: { Chapter }

local levels: { [string]: number } = {}
for _, chapter in Journey.Chapters do
	for _, unlock in chapter.unlocks do
		levels[unlock.kind .. unlock.name] = chapter.level
	end
end

-- The camp level that gives it, or nil for what the journey does not give.
function Journey.levelOf(kind: string, name: string): number?
	return levels[kind .. name]
end

function Journey.chapter(level: number): Chapter?
	return Journey.Chapters[level + 1]
end

function Journey.nameOf(unlock: Unlock): string
	if unlock.kind == "class" then
		return Powers.Styles[unlock.name].weapon
	elseif unlock.kind == "ult" then
		return Powers.Ults[unlock.name].name
	end
	return unlock.name .. " clones"
end

-- "Magic Staff" or "Long Sword, Long Bow and Archer clones"
function Journey.words(level: number): string
	local names = {}
	for _, unlock in (Journey.chapter(level) :: Chapter).unlocks do
		table.insert(names, Journey.nameOf(unlock))
	end
	local last = table.remove(names) :: string
	return if #names > 0 then `{table.concat(names, ", ")} and {last}` else last
end

-- The first upgrade that is still missing for a chapter.
function Journey.missing(levelsNow: { [string]: number }, level: number): Need?
	local chapter = Journey.chapter(level)
	for _, each in if chapter then chapter.ready else {} do
		if (levelsNow[each.upgrade] or 0) < each.level then
			return each
		end
	end
	return nil
end

function Journey.campName(level: number): string
	return Config.Camps[level].name
end

return Journey
