--!strict
-- Loads and saves each player's profile with the vendored ProfileStore, which handles session
-- locking, retries and the shutdown save. Studio uses its in-memory mock, so testing never
-- touches real saves.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local ProfileStore = require(script.Parent.Vendor.ProfileStore) :: any

local Data = {}

local sessions: { [Player]: any } = {}
local stores: { [string]: any } = {}

function Data.load(player: Player): Rules.Profile?
	local saves = if Config.isTester(player) then "CloneArmy_test" else "CloneArmy_v1"
	-- Studio only: SlowSave on ServerScriptService, in seconds, loads saves as slowly as the live game can
	local slow = ServerScriptService:GetAttribute("SlowSave")
	if RunService:IsStudio() and type(slow) == "number" then
		task.wait(slow)
	end
	local store = stores[saves]
	if not store then
		store = ProfileStore.New(saves, Rules.newProfile())
		if RunService:IsStudio() then
			store = store.Mock
		end
		stores[saves] = store
	end
	local session = store:StartSessionAsync("Player_" .. player.UserId, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})
	if not session then
		player:Kick("Your save could not be loaded. Please join again.")
		return nil
	end
	session:AddUserId(player.UserId)
	Rules.rescale(session.Data)
	Rules.keepClasses(session.Data)
	Rules.keepWeapons(session.Data)
	Rules.startXp(session.Data)
	Rules.startMastery(session.Data)
	Rules.refund(session.Data)
	session:Reconcile()
	Rules.repair(session.Data)
	Rules.fitParty(session.Data)
	-- Studio only: DebugBest on ServerScriptService starts players with that camp level beaten and
	-- the army someone usually has by then: that camp's pods, and one upgrade step per level.
	local best = ServerScriptService:GetAttribute("DebugBest")
	if RunService:IsStudio() and best then
		local profile: Rules.Profile = session.Data
		profile.best = best
		for name in profile.levels do
			profile.levels[name] = best + #((Config.Upgrades :: any)[name].first or {})
		end
		local kinds, pods = { "Brawler", "Archer", "Tank" }, (Config.Camps :: any)[best].pods
		for index = 1, Config.Party do
			local kind = kinds[index % 3 + 1]
			local known = if Rules.unlocked(profile, kind) then kind else "Brawler"
			Rules.addClone(profile, known, pods[index % #pods + 1])
		end
	end
	session.OnSessionEnd:Connect(function()
		sessions[player] = nil
		player:Kick("Your save was opened somewhere else. Please join again.")
	end)
	if player.Parent ~= Players then
		session:EndSession()
		return nil
	end
	sessions[player] = session
	return session.Data
end

function Data.close(player: Player)
	local session = sessions[player]
	if session then
		sessions[player] = nil
		session:EndSession()
	end
end

return Data
