--!strict
-- What crosses the network. Unit positions are packed into buffers, 8 bytes per unit, so a
-- full server costs a few KB/s instead of replicating hundreds of Humanoids.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Wire = {}

-- client -> server
--   Act: ("Ready") | ("Clone", kind) | ("Upgrade", name) | ("Job", id, job) | ("Sell", id)
--        | ("Order", "follow"|"charge"|"retreat") | ("Swing", direction, kind of Powers.Hits?) | ("Drop")
--        | ("Volume", "Music"|"Effects"|"Shake", 0 to 1) | ("Move", 1|2, direction, aim) | ("Ult", direction)
--        | ("Block", on) | ("Pose", name, direction): the others see a flip, a roll and so on
--        | ("Dash", direction, slide?, air?) | ("Hand", Powers.Hand) | ("BuyStyle", name) | ("Style", name) | ("PickUlt", name) | ("Test", command) (test versions only)
-- server -> client
--   State: (profile summary)       Units: (added: {info})      Gone: (id, why)
--   Fx: (name, data)               Move (unreliable): buffer
local RELIABLE = { "Act", "State", "Units", "Gone", "Fx" }

function Wire.get(name: string): any
	local folder: Instance
	if RunService:IsServer() then
		local found = ReplicatedStorage:FindFirstChild("Remotes")
		if not found then
			local made = Instance.new("Folder")
			made.Name = "Remotes"
			for _, each in RELIABLE do
				local remote = Instance.new("RemoteEvent")
				remote.Name = each
				remote.Parent = made
			end
			local move = Instance.new("UnreliableRemoteEvent")
			move.Name = "Move"
			move.Parent = made
			made.Parent = ReplicatedStorage
			found = made
		end
		folder = found :: Instance
	else
		folder = ReplicatedStorage:WaitForChild("Remotes")
	end
	return folder:WaitForChild(name)
end

Wire.Bytes = 8
Wire.PerPacket = 100 -- stays under the unreliable remote's size limit
local SCALE = 12 -- a position fits 16 bits up to 2730 studs from the middle

export type Moved = { id: number, x: number, z: number, hp: number, anim: number, hits: number }

-- anim: 0 stand/walk, 1 working, 2 on the deck of its owner's boat. hits: counts attacks modulo 16, so a lost packet only skips one.
function Wire.pack(list: { Moved }): buffer
	local packed = buffer.create(#list * Wire.Bytes)
	for index, unit in list do
		local at = (index - 1) * Wire.Bytes
		buffer.writeu16(packed, at, unit.id)
		buffer.writei16(packed, at + 2, math.clamp(math.round(unit.x * SCALE), -32768, 32767))
		buffer.writei16(packed, at + 4, math.clamp(math.round(unit.z * SCALE), -32768, 32767))
		buffer.writeu8(packed, at + 6, math.clamp(math.ceil(unit.hp * 255), 0, 255))
		buffer.writeu8(packed, at + 7, unit.anim * 16 + unit.hits % 16)
	end
	return packed
end

function Wire.unpack(packed: buffer): { Moved }
	local list = {}
	for at = 0, buffer.len(packed) - Wire.Bytes, Wire.Bytes do
		local flags = buffer.readu8(packed, at + 7)
		table.insert(list, {
			id = buffer.readu16(packed, at),
			x = buffer.readi16(packed, at + 2) / SCALE,
			z = buffer.readi16(packed, at + 4) / SCALE,
			hp = buffer.readu8(packed, at + 6) / 255,
			anim = flags // 16,
			hits = flags % 16,
		})
	end
	return list
end

return Wire
