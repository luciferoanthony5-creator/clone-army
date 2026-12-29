--!strict
-- Puts the owner's approved models (art/models: camps, boss places, plants, shops, signs) on the
-- map that Valley built. What Valley makes carries the game: floors, prompts, labels and frames.
-- The models are what is seen, and what one bumps into. Can be run again at any time, from Studio:
--   node scripts/studio-sync.js --sculpt      after --rebuild-map, --dress and --look
-- Models: ReplicatedStorage.PeopleModels, put there by scripts/import-people.js. Their front is -Z
-- and their origin the middle of the floor.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)

local Sculpt = {}

local TURN = CFrame.Angles(0, math.pi, 0)
-- the radius each place was modelled with; the camp's own radius scales it
local CAMPS: { [string]: { name: string, radius: number } } = {
	RaiderTents = { name = "raider_tents", radius = 23 },
	LogFort = { name = "log_fort", radius = 26 },
	RockTowers = { name = "rock_towers", radius = 28 },
	TrollTents = { name = "troll_tents", radius = 30 },
	VolcanoThrone = { name = "volcano_throne", radius = 35 },
	JungleRuin = { name = "jungle_ruin", radius = 35 },
	FrozenBowl = { name = "frozen_bowl", radius = 35 },
}

function Sculpt.has(name: string): boolean
	local all = ReplicatedStorage:FindFirstChild("PeopleModels")
	return all ~= nil and all:FindFirstChild(name) ~= nil
end

-- A copy of a model with its origin at `at`, its front the way `at` looks.
function Sculpt.put(parent: Instance, name: string, at: CFrame, scale: number?): MeshPart
	local source = (ReplicatedStorage :: any).PeopleModels:FindFirstChild(name) :: MeshPart?
	assert(source, `no model {name}: run scripts/import-people.js`)
	local copy, by = source:Clone(), scale or 1
	copy.Name = "Look"
	copy.Size *= by
	copy.CFrame = at * CFrame.new(copy:GetAttribute("Middle") :: Vector3 * by)
	copy.Anchored = true
	copy.Parent = parent
	return copy
end

-- A model with its glowing pieces. `solid`: people and cameras meet its real shape.
function Sculpt.whole(parent: Instance, name: string, at: CFrame, scale: number?, solid: boolean?)
	local body = Sculpt.put(parent, name, at, scale)
	body.CanCollide, body.CanQuery = solid == true, solid == true
	if Sculpt.has(name .. "_glow") then
		local glow = Sculpt.put(parent, name .. "_glow", at, scale)
		glow.Material, glow.CastShadow = Enum.Material.Neon, false
	end
end

local function clear(from: Instance)
	for _, each in from:GetDescendants() do
		if each.Name == "Look" then
			each:Destroy()
		end
	end
end

local function hide(part: Instance?)
	if part and part:IsA("BasePart") then
		part.Transparency, part.CastShadow = 1, false
	end
end

local function camp(model: Model)
	clear(model)
	local style = model:GetAttribute("Style") :: string
	local info = CAMPS[style]
	assert(info, `no model for the camp style {style}`)
	local at = model:GetPivot() * TURN -- a camp's front is +Z
	local radius = Rules.campRadius(model:GetAttribute("Level") :: number)
	local scale = radius / info.radius
	Sculpt.put(model, info.name .. "_floor", at * CFrame.new(0, 0.35, 0), scale)
	Sculpt.whole(model, info.name, at * CFrame.new(0, 0.35, 0), scale, true)
	-- the sign stands before the wall and looks at who comes
	local post = model:FindFirstChild("Sign") :: BasePart
	hide(post)
	post.CanCollide = false
	local foot = post.CFrame * CFrame.new(0, -post.Size.Y / 2, 0)
	Sculpt.whole(model, "sign_" .. info.name, foot * TURN, 1.2)
end

function Sculpt.apply(map: Instance): string
	local all = map :: any
	local camps, plants = 0, 0
	for _, model in all.Camps:GetChildren() do
		camp(model)
		camps += 1
	end
	clear(all.Scenery)
	for _, trunk in all.Scenery:GetChildren() do
		local name = trunk:GetAttribute("Look") :: string?
		if name then
			hide(trunk)
			local source = (ReplicatedStorage :: any).PeopleModels[name] :: MeshPart
			local foot = trunk.CFrame * CFrame.new(0, -trunk.Size.Y / 2, 0)
			local look =
				Sculpt.put(all.Scenery, name, foot, trunk:GetAttribute("Tall") / source.Size.Y)
			look.CanCollide, look.CanQuery = false, false
			plants += 1
			if plants % 400 == 0 then
				task.wait()
			end
		end
	end
	local town = map:FindFirstChild("Town")
	if town then
		clear(town)
		for _, name in { "market_stall", "egg_house" } do
			local mark = town:FindFirstChild(name) :: BasePart?
			assert(mark, `the town has no place for {name}`)
			-- its pivot: the round floor itself lies on its side
			Sculpt.whole(town, name, mark:GetPivot(), mark:GetAttribute("Scale") :: number, true)
		end
	end
	return `{camps} camps, {plants} plants, {#Config.Places} places`
end

return Sculpt
