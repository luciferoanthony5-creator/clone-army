// Finds this game among the open Studios, so no script ever touches another project that is
// open in a second one. `run(tool, args)` calls the bridge. A fresh bridge can miss a Studio
// for a moment, so it asks again for a while (a busy Studio does not answer either).
const PLACE = 109896577977666; // "Grow a Clone Army"
module.exports = function studioId(run) {
	for (let attempt = 0; attempt < 30; attempt++) {
		if (attempt) Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, 700);
		const found = JSON.parse(run("list_roblox_studios", {})).studios.find((s) => s.placeId === PLACE && s.mode);
		if (found) return found;
	}
	throw new Error("Grow a Clone Army is not open in a connected Studio");
};
