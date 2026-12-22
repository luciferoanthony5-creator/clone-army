-- Measures when each sound-board sound is first heard and how loud it is (Play mode, about 10 s).
local ids = {1836039989,1836080007,1836712987,1838591168,1839431807,1839885864,1841134066,1841221346,1842130722,1842331985,1844278029,1845725180,1846883624,1846901578,1846942471,1847237409,1848132656,9042409054,9042819203,9043602056,9046171148,9113161406,9113161728,9113163332,9113166206,9113263444,9113263647,9113263649,9113263968,9113480915,9113480917,9113525391,9113849011,9113849435,9113849445,9113849492,9113917088,9113917328,9114013719,9114349888,9114360486,9114360647,9114384420,9114590269,9114591515,9114592102,9114592510,9114858605,9114863539,9116915273,9117261163,9117848644,9118113825,9118114086,9119072660,9119072674,9119198140,9119198150,9119577515,9119746751,9119747120,9119747138,9120974378,9125369608,9125508215,9125776474,9125905021,94590027038118}
local out, sounds = {}, {}
for _, id in ids do
	local s = Instance.new("Sound") s.SoundId = "rbxassetid://" .. id s.Volume = 0.02 s.Parent = game.SoundService
	sounds[id] = { s = s, first = nil, peak = 0 }
end
local by = os.clock() + 12
repeat task.wait(0.2) local ready = true for _, e in sounds do ready = ready and e.s.IsLoaded end until ready or os.clock() > by
for _, e in sounds do e.s:Play() end
local stop = os.clock() + 5
while os.clock() < stop do
	game["Run Service"].Heartbeat:Wait()
	for _, e in sounds do
		local loud = e.s.PlaybackLoudness
		if loud > 25 and not e.first then e.first = e.s.TimePosition end
		if e.s.TimePosition < 3 then e.peak = math.max(e.peak, loud) end
	end
end
for id, e in sounds do table.insert(out, string.format("%d %.2f %d %.1f", id, e.first or -1, e.peak, e.s.TimeLength)) e.s:Destroy() end
return table.concat(out, "\n")
