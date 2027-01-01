--!strict
-- Brings a player's shield from the arm to the front of the body for a block, upright, and looking where the
-- player looks, whatever the arm does. The Swordsman's is only seen then.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Gear = require(game:GetService("ReplicatedStorage").Shared.Gear)
local Body = require(script.Parent.Body)

local Guard = {}

-- How the shield lies on the arm, at size 1, as the server hung it.
local rests: { [BasePart]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
local raised: { [BasePart]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function hold(character: Model)
	local part = Gear.shield(character)
	local up = Body.guard(character)
	if not part or (up <= 0 and not raised[part]) then
		return
	end
	local weld = part:FindFirstChild("Hang") :: Weld?
	local arm = weld and weld.Part0
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not weld or not arm or not root then
		return
	end
	local size = character:GetScale()
	local rest = rests[part]
	if not rest then
		rest = CFrame.new(weld.C0.Position / size) * weld.C0.Rotation
		rests[part] = rest
	end
	local from = CFrame.new(rest.Position * size) * rest.Rotation
	if up > 0 then
		local front = root.CFrame.Rotation + arm.Position + root.CFrame.LookVector * 0.75 * size
		weld.C0 = from:Lerp(arm.CFrame:ToObjectSpace(front), up)
	else
		weld.C0 = from
	end
	raised[part] = up > 0
	if part:GetAttribute("Hidden") then
		part.Transparency = 1 - math.min(1, up * 2)
	end
end

function Guard.start()
	RunService.PreRender:Connect(function()
		for _, player in Players:GetPlayers() do
			if player.Character then
				hold(player.Character)
			end
		end
	end)
end

return Guard
