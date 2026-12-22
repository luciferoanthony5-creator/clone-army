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

-- With a position the sound comes from there; `gap` keeps a crowd from stacking one sound.
function Sounds.play(name: string, at: Vector3?, gap: number?)
	local layers = Config.Sounds[name]
	local now = os.clock()
	if not layers or now - (lastAt[name] or 0) < (gap or 0.04) then
		return
	end
	lastAt[name] = now
	for index, layer in layers do
		task.delay(layer[4], function()
			local pitch = layer[3] * (0.94 + math.random() * 0.12)
			local trim = Config.SoundTrim[layer[1]] or { 0, 0.7 }
			if at then
				local spot = Instance.new("Attachment")
				spot.WorldPosition = at
				spot.Parent = workspace.Terrain
				local sound = Instance.new("Sound")
				sound.SoundId = "rbxassetid://" .. layer[1]
				sound.Volume = layer[2] * trim[2]
				sound.TimePosition = trim[1]
				sound.PlaybackSpeed = pitch
				sound.RollOffMaxDistance = 140
				sound.Parent = spot
				sound:Play()
				task.delay(5, spot.Destroy, spot)
				return
			end
			local key = name .. index
			local sound = pool[key]
			if not sound then
				sound = Instance.new("Sound")
				sound.Name = key
				sound.SoundId = "rbxassetid://" .. layer[1]
				sound.Parent = SoundService
				pool[key] = sound
			end
			sound.Volume = layer[2] * trim[2]
			sound.TimePosition = trim[1]
			sound.PlaybackSpeed = pitch
			sound:Play()
			sound.TimePosition = trim[1]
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
	for key, id in Config.Music :: any do
		if not songs[key] then
			local song = Instance.new("Sound")
			song.Name = "Music" .. key
			song.SoundId = "rbxassetid://" .. id
			song.Looped = true
			song.Volume = 0
			song.Parent = SoundService
			song:Play()
			songs[key] = song
		end
		TweenService
			:Create(songs[key], TweenInfo.new(1.5), { Volume = if key == name then 0.22 else 0 })
			:Play()
	end
end

return Sounds
