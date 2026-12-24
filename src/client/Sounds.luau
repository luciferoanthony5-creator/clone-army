--!strict
-- Plays Config.Sounds by name and fades between the home and battle songs.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Config = require(ReplicatedStorage.Shared.Config)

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

-- With a position the sound comes from there; `gap` keeps a crowd from stacking one sound.
function Sounds.play(name: string, at: Vector3?, gap: number?)
	local layers = Config.Sounds[name]
	local now = os.clock()
	if not layers or now - (lastAt[name] or 0) < (gap or 0.04) then
		return
	end
	lastAt[name] = now
	local shift = 0.96 + math.random() * 0.08 -- one shift for all layers, so tunes stay in tune
	for index, layer in layers do
		task.delay(layer[4], function()
			local pitch = layer[3] * shift
			local trim = Config.SoundTrim[layer[1]] or { 0, 0.7 }
			if at then
				local spot = Instance.new("Attachment")
				spot.WorldPosition = at
				spot.Parent = workspace.Terrain
				local sound = Instance.new("Sound")
				sound.SoundId = address(layer[1])
				sound.Volume = layer[2] * trim[2]
				sound.TimePosition = trim[1]
				sound.PlaybackSpeed = pitch
				sound.RollOffMaxDistance = 140
				sound.SoundGroup = groups.Effects
				sound.Parent = spot
				sound:Play()
				task.delay(layer[5] or 5, spot.Destroy, spot)
				return
			end
			local key = name .. index
			local sound = pool[key]
			if not sound then
				sound = Instance.new("Sound")
				sound.Name = key
				sound.SoundGroup = groups.Effects
				sound.SoundId = address(layer[1])
				sound.Parent = SoundService
				pool[key] = sound
			end
			sound.Volume = layer[2] * trim[2]
			sound.TimePosition = trim[1]
			sound.PlaybackSpeed = pitch
			sound:Play()
			sound.TimePosition = trim[1]
			if layer[5] then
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
function Sounds.music(name: string)
	if Players.LocalPlayer:GetAttribute("MusicOff") then
		name = "" -- the sound board is open
	end
	if name == current then
		return
	end
	current = name
	for key, list in Config.Music :: any do
		if not songs[key] then
			local song = Instance.new("Sound")
			song.Name = "Music" .. key
			song.Volume = 0
			song.SoundGroup = groups.Music
			song.Parent = SoundService
			local turn = 0
			local function nextSong()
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
