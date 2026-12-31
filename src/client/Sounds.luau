--!strict
-- Plays the sounds of SoundList by name and fades between the songs for home, battle and a boss.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Config = require(ReplicatedStorage.Shared.Config)
local SoundList = require(ReplicatedStorage.Shared.SoundList)

local Sounds = {}
local pool: { [string]: Sound } = {}
local lastAt: { [string]: number } = {}

-- Every sound plays through one of these groups, so its own Volume stays its place in the mix and
-- the player's slider scales the whole group.
local groups: { [string]: SoundGroup } = {}
for _, name in { "Music", "Effects" } do
	local group = Instance.new("SoundGroup")
	group.Name = name
	group.Volume = 1
	group.Parent = SoundService
	groups[name] = group
end

function Sounds.setVolume(name: string, volume: number)
	groups[name].Volume = volume
end

-- Sounds the game did not make itself, such as Roblox's footsteps, count as effects.
local function adopt(instance: Instance)
	if instance:IsA("Sound") and not instance.SoundGroup then
		instance.SoundGroup = groups.Effects
	end
end
workspace.DescendantAdded:Connect(adopt)
for _, instance in workspace:GetDescendants() do
	adopt(instance)
end

-- A number is an uploaded sound; a string is one that comes with Roblox.
local function address(id: any): string
	return if type(id) == "number" then "rbxassetid://" .. id else id
end

-- Which option of each sound plays. Only the sound board changes it.
Sounds.choice = {} :: { [string]: number }

-- Ends a cut sound softly instead of with a click.
local function fade(sound: Sound, after: number, still: () -> boolean)
	task.delay(math.max(after - 0.15, 0.05), function()
		if sound.Parent and still() then
			TweenService:Create(sound, TweenInfo.new(0.15), { Volume = 0 }):Play()
		end
	end)
end

-- With a position the sound comes from there; `gap` keeps a crowd from stacking one sound;
-- `pitch` 1 is the usual one.
function Sounds.play(name: string, at: Vector3?, gap: number?, pitch: number?)
	local row = SoundList.byName[name]
	local layers = row and row.options[Sounds.choice[name] or 1]
	local now = os.clock()
	if not layers or now - (lastAt[name] or 0) < (gap or 0.04) then
		return
	end
	lastAt[name] = now
	local shift = (0.96 + math.random() * 0.08) * (pitch or 1) -- one shift for all layers, so tunes stay in tune
	for index, layer in layers do
		task.delay(layer[4], function()
			local speed = layer[3] * shift
			local trim = Config.SoundTrim[layer[1]] or { 0, 0.7 }
			if at then
				local spot = Instance.new("Attachment")
				spot.WorldPosition = at
				spot.Parent = workspace.Terrain
				local sound = Instance.new("Sound")
				sound.SoundId = address(layer[1])
				sound.Volume = layer[2] * trim[2]
				sound.TimePosition = trim[1]
				sound.PlaybackSpeed = speed
				sound.RollOffMaxDistance = 140
				sound.SoundGroup = groups.Effects
				sound.Parent = spot
				sound:Play()
				if layer[5] then
					fade(sound, layer[5], function()
						return true
					end)
				end
				task.delay(layer[5] or 5, spot.Destroy, spot)
				return
			end
			local key = name .. index
			local sound = pool[key]
			if not sound then
				sound = Instance.new("Sound")
				sound.Name = key
				sound.SoundGroup = groups.Effects
				sound.Parent = SoundService
				pool[key] = sound
			end
			sound.SoundId = address(layer[1])
			sound.Volume = layer[2] * trim[2]
			sound.TimePosition = trim[1]
			sound.PlaybackSpeed = speed
			sound:Play()
			sound.TimePosition = trim[1]
			if layer[5] then
				fade(sound, layer[5], function()
					return lastAt[name] == now
				end)
				task.delay(layer[5], function()
					if lastAt[name] == now then -- not started again meanwhile
						sound:Stop()
					end
				end)
			end
		end)
	end
end

local songs: { [string]: Sound } = {}
local current = ""

-- While the sound board is open it says what plays: a song, or "Quiet".
Sounds.hold = nil :: string?

-- The songs of a place change: the next call of Sounds.music starts them.
function Sounds.changeSong(name: string)
	if songs[name] then
		songs[name]:Destroy()
		songs[name] = nil
	end
	current = ""
end

function Sounds.music(name: string)
	name = Sounds.hold or name
	if name == current then
		return
	end
	current = name
	for _, row in SoundList.Music do
		local key, list = row.name, row.options[Sounds.choice[row.name] or 1]
		if not songs[key] then
			local song = Instance.new("Sound")
			song.Name = "Music" .. key
			song.Volume = 0
			song.SoundGroup = groups.Music
			song.Parent = SoundService
			local turn = 0
			local function nextSong()
				if songs[key] and songs[key] ~= song then
					return -- another song took its place
				end
				turn = turn % #list + 1
				song.SoundId = "rbxassetid://" .. list[turn]
				song.Looped = #list == 1
				song:SetAttribute("Loud", 0.22 * (Config.SoundTrim[list[turn]] or { 0, 1 })[2])
				if current == key then
					song.Volume = song:GetAttribute("Loud") :: number
				end
				song:Play()
			end
			song.Ended:Connect(nextSong)
			nextSong()
			song.Volume = 0
			songs[key] = song
		end
		local loud = if key == name then songs[key]:GetAttribute("Loud") else 0
		TweenService:Create(songs[key], TweenInfo.new(1.5), { Volume = loud }):Play()
	end
end

return Sounds
