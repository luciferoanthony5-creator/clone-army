--!strict
-- Teaches the fighting tricks one at a time, in the middle of a fight, and only those the player has
-- not used yet. A trick counts as known once it has come out; then its tip never shows again this visit.
local UserInputService = game:GetService("UserInputService")

local Hud = require(script.Parent.Hud)

local Tips = {}
Tips.armed = false -- has a weapon to draw
local EVERY = 16 -- seconds between two tips
type Tip = { key: string, keys: string, pad: string, touch: string }
local LIST: { Tip } = {
	{
		key = "weapon",
		keys = "Press 1 to draw your weapon: it hits harder and you learn its moves",
		pad = "Press the left stick to draw your weapon: it hits harder and you learn its moves",
		touch = "Tap the weapon button to draw it: it hits harder and you learn its moves",
	},
	{
		key = "heavy",
		keys = "Hold the mouse button for a heavy hit",
		pad = "Hold R2 for a heavy hit",
		touch = "Hold a finger on the screen for a heavy hit",
	},
	{
		key = "up",
		keys = "Walk back on the fourth hit to throw them up",
		pad = "Walk back on the fourth hit to throw them up",
		touch = "Walk back on the fourth hit to throw them up",
	},
	{
		key = "Flip",
		keys = "Press Space again in the air to flip higher",
		pad = "Press A again in the air to flip higher",
		touch = "Tap jump again in the air to flip higher",
	},
	{
		key = "block",
		keys = "Hold C to block. Just before a red flash lands is best",
		pad = "Hold X to block. Just before a red flash lands is best",
		touch = "Hold the shield to block. Just before a red flash lands is best",
	},
	{
		key = "air",
		keys = "Throw them up, jump after them and keep hitting",
		pad = "Throw them up, jump after them and keep hitting",
		touch = "Throw them up, jump after them and keep hitting",
	},
	{
		key = "slam",
		keys = "Hit from high in the air to slam down",
		pad = "Hit from high in the air to slam down",
		touch = "Hit from high in the air to slam down",
	},
	{
		key = "dash",
		keys = "Hit right after a dash (Shift) to strike through",
		pad = "Hit right after a dash (L1) to strike through",
		touch = "Hit right after a dash to strike through",
	},
	{
		key = "stab",
		keys = "Walk forward on the fourth hit to stab far",
		pad = "Walk forward on the fourth hit to stab far",
		touch = "Walk forward on the fourth hit to stab far",
	},
	{
		key = "lock",
		keys = "Press X to stay on one enemy",
		pad = "Press the right stick to stay on one enemy",
		touch = "",
	},
}
local known: { [string]: boolean } = {}
local index, nextAt = 0, 0

function Tips.used(key: string)
	known[key] = true
end

-- Called for every hit that lands: tips come only in the middle of a fight.
function Tips.fight()
	local now = os.clock()
	if nextAt == 0 then
		nextAt = now + 5 -- first a few plain hits
	end
	if now < nextAt then
		return
	end
	for _ = 1, #LIST do
		index = index % #LIST + 1
		local tip = LIST[index]
		local input = UserInputService.PreferredInput
		local words = if input == Enum.PreferredInput.Touch
			then tip.touch
			elseif input == Enum.PreferredInput.Gamepad then tip.pad
			else tip.keys
		if not known[tip.key] and words ~= "" and (Tips.armed or tip.key ~= "weapon") then
			nextAt = now + EVERY
			Hud.say(words, Color3.fromRGB(150, 240, 255), 5)
			return
		end
	end
	nextAt = now + EVERY -- knows them all for now
end

return Tips
