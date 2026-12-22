-- Runs the rule checks in Edit mode: node scripts/st.js lua Edit scripts/test.luau
local copy = game.ServerScriptService.Server.Tests:Clone()
copy.Parent = game.ServerStorage
local ok, report = pcall(function()
	return require(copy).run()
end)
copy:Destroy()
return report
