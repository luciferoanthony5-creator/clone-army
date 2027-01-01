--!strict
-- Puts the weapon of a player class on a character. The player keeps their own Roblox avatar (the owner's
-- choice, 2026-12-31): the class shows in the weapon and in the moves, never in the body.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Gear = require(ReplicatedStorage.Shared.Gear)

local Dress = {}

local function limb(character: Model, name: string): BasePart?
	return (
		character:FindFirstChild(name) or character:FindFirstChild(Gear.Blocky[name])
	) :: BasePart?
end

local function add(gear: Model, character: Model, name: string, held: Gear.Held, fists: boolean)
	local source = (ReplicatedStorage :: any).PeopleModels:FindFirstChild(name) :: MeshPart?
	assert(source, `no model {name}: run scripts/import-people.js`)
	local on = limb(character, held.on)
	if not on then
		return
	end
	local part = source:Clone()
	local size = held.size * character:GetScale()
	part.Size *= size
	part.Anchored, part.Massless = false, true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	if string.find(name, "_glow$") then
		part.Material = Enum.Material.Neon
	end
	if held.hidden then
		part.Transparency = 1
		part:SetAttribute("Hidden", true)
	end
	local weld = Instance.new("Weld")
	weld.Name = "Hang"
	weld.Part0, weld.Part1 = on, part
	local middle = CFrame.new(part:GetAttribute("Middle") :: Vector3 * size)
	local chest = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	if fists and held.back and chest then
		weld.Part0 = chest :: BasePart
		weld.C0 = Gear.back(held, character:GetScale()) * middle
	else
		weld.C0 = Gear.grip(on, held, character:GetScale()) * middle
	end
	part.CFrame = (weld.Part0 :: BasePart).CFrame * weld.C0
	weld.Parent = part
	if held.shield then
		part.Name = Gear.Shield
	end
	part.Parent = gear
end

-- `style`: nil for bare hands. `sword`: the level of the weapon, which decides the Wizard's staff. `fists`: the weapon is on the back.
function Dress.put(character: Model, style: string?, sword: number, fists: boolean)
	if not character:WaitForChild("HumanoidRootPart", 5) then
		return
	end
	character:WaitForChild("RightHand", 1)
	local old = character:FindFirstChild("Gear")
	if old then
		old:Destroy()
	end
	local gear = Instance.new("Model")
	gear.Name = "Gear"
	for _, held in if style then Gear.Styles[style] else {} do
		local name = held.model
		if name == "staff" then
			local staffs = Config.Staffs
			name = staffs.names[math.min(#staffs.names, sword // staffs.each + 1)]
		end
		add(gear, character, name, held, fists)
		if (ReplicatedStorage :: any).PeopleModels:FindFirstChild(name .. "_glow") then
			add(gear, character, name .. "_glow", held, fists)
		end
	end
	gear.Parent = character
end

return Dress
