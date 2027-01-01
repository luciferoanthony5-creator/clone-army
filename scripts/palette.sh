#!/bin/bash
# Photographs the game under the recipes of src/server/Look.luau, in Edit mode: bash scripts/palette.sh Calm Gold ...
# Nothing is saved; afterwards the map wears the chosen recipe again. Pictures: $TEMP/clone-shots/look-<recipe>-<place>.png
steps=()
wear() { echo "edit local copy = game.ServerScriptService.Server:Clone() copy.Parent = game.ServerStorage local ok, answer = pcall(function() return require(copy.Look).apply(workspace.Map$1) end) copy:Destroy() return answer"; }
for name in "$@"; do
	steps+=("$(wear ", \"$name\"")" "wait 300" "shot warm 2023,49,192 2083,41,170" "wait 1500"
		"shot look-$name-arena -1812,17,2 -1784,9,70" "shot look-$name-woods -476,39,-255 -460,31,-194"
		"shot look-$name-canyon 148,41,-202 199,33,-241" "shot look-$name-snow 1754,75,79 1812,67,107"
		"shot look-$name-crater 2023,49,192 2083,41,170" "shot look-$name-town -1878,26,-26 -1950,10,4")
done
steps+=("$(wear "")")
node "$(dirname "$0")/steps.js" "${steps[@]}"
