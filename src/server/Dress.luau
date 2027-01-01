--!strict
-- Puts the body of a player class on a character, and the Wizard's staff in its hand.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Outfit = require(ReplicatedStorage.Shared.Outfit)
local Powers = require(ReplicatedStorage.Shared.Powers)

local Dress = {}

local function model(name: string): MeshPart
	local source = (ReplicatedStorage :: any).PeopleModels:FindFirstChild(name) :: MeshPart?
	assert(source, `no model {name}: run scripts/import-people.js`)
	return source:Clone()
end

local function loose(part: BasePart)
	part.Anchored, part.Massless = false, true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
end

-- The avatar under the class body: there, moving, and not seen.
local function hide(each: Instance)
	if each:IsA("Accessory") then
		for _, part in each:GetDescendants() do
			if part:IsA("BasePart") then
				part.Transparency = 1
			end
		end
	elseif each:IsA("BasePart") and each.Name ~= "Outfit" then
		each.Transparency = 1
		for _, picture in each:GetChildren() do
			if picture:IsA("Decal") then
				picture.Transparency = 1
			end
		end
	end
end

local function weld(on: BasePart, part: BasePart, at: CFrame)
	local made = Instance.new("Weld")
	made.Name = "Hang"
	made.Part0, made.Part1, made.C0 = on, part, at
	part.CFrame = on.CFrame * at
	made.Parent = part
end

-- `sword`: the level of the weapon, which decides the staff.
function Dress.put(character: Model, style: string, sword: number)
	if not character:WaitForChild("HumanoidRootPart", 5) then
		return
	end
	character:WaitForChild("RightHand", 1)
	local hips = Outfit.hips(character)
	if not hips then
		return
	end
	for _, name in { "Outfit", "Gear" } do
		local old = character:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local body = model(Powers.Styles[style].body)
	local own = (body:GetAttribute("Scale") :: number?) or 1
	if own ~= 1 then -- a model scales the joints too
		local whole = Instance.new("Model")
		body.Parent = whole
		whole:ScaleTo(own)
		body.Parent = nil
		whole:Destroy()
	end
	body.Name = "Outfit"
	for _, each in body:GetDescendants() do
		if each:IsA("Bone") then -- Roblox would take a joint called Head for the avatar's own
			each.Name = Outfit.Bone .. each.Name
		end
	end
	loose(body)
	weld(hips, body, Outfit.offset(character, body) or CFrame.identity)
	CollectionService:AddTag(body, Outfit.Tag)
	body.Parent = character
	for _, each in character:GetChildren() do
		if each.Name ~= "HumanoidRootPart" then
			hide(each)
		end
	end
	if not character:GetAttribute("Dressed") then
		character:SetAttribute("Dressed", true)
		character.ChildAdded:Connect(function(each) -- hats and hair can come later
			if each:IsA("Accessory") then
				hide(each)
			end
		end)
	end
	local hand = (
		character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	) :: BasePart?
	if style ~= "Wizard" or not hand then
		return
	end
	local gear = Instance.new("Model")
	gear.Name = "Gear"
	local staffs = Config.Staffs
	local name = staffs.names[math.min(#staffs.names, sword // staffs.each + 1)]
	for _, piece in { name, name .. "_glow" } do -- not every design glows
		if (ReplicatedStorage :: any).PeopleModels:FindFirstChild(piece) then
			local part = model(piece)
			local scale = 0.7
			part.Size *= scale
			loose(part)
			if piece ~= name then
				part.Material = Enum.Material.Neon
			end
			-- where it lies in the closed hand; client/Wear.luau keeps it there
			local grip = CFrame.Angles(math.rad(-40), 0, math.rad(-14))
				* CFrame.new(0, 0.6, 0)
				* CFrame.new(part:GetAttribute("Middle") :: Vector3 * scale)
			part:SetAttribute("Grip", grip)
			weld(hand, part, grip)
			part.Parent = gear
		end
	end
	gear.Parent = character
end

return Dress
