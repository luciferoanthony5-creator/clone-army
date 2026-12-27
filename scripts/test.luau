-- Runs the rule checks in Edit mode: node scripts/test.js
-- PART and PARTS are filled in there; the walk test is the only long one, so it is what gets split.
local PART, PARTS = 1, 1
local copy = game.ServerScriptService.Server.Tests:Clone()
copy.Parent = game.ServerStorage
local ok, report = pcall(function()
	local tests = require(copy)
	tests.Part, tests.Parts = PART, PARTS
	return tests.run(if PART > 1 then "the arrow leads" else nil)
end)
copy:Destroy()
return report
