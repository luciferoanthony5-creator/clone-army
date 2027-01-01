# Clone Army

Clone yourself, march your copies into an enemy camp, and carry the frozen clone inside it home
while the guards chase you. A Roblox game, separate from the scrap rocket game in `C:\dev\roblox-dev\scrap`.

| Folder | What is in it |
| --- | --- |
| `src/shared` | `Config` (every number), `SoundList` (every sound and song, with other choices), `Journey` (what unlocks when, in one list), `Powers` (classes, moves, finishing moves), `Gear` (what each class carries and how it lies in the hand), `Layout` (the map, written by `scripts/layout.py`), `Rules` (prices, slots, goals), `Paths` (the way the floor arrow shows), `Ground` (how high the ground is), `Wire` (network) |
| `src/server` | `init` (the game), `Army` (moves all units), `Camps` (guards and pods), `Beasts` (the bosses' big moves), `Fight` (hits and moves), `Dress` (puts the weapon of the class on the avatar), `Boats` (docks and boats; `src/client/Boat` steers them), `Tester` (test commands), `Valley` (homes, town, camps, bridges, signs, scenery), `Land` (the shape of the ground), `Look` (colours, surfaces and light of the parts of the map), `Sculpt` (puts the models of camps, plants and shops on it),  `Data` (saves), `Tests` |
| `src/client` | `init` (input, arrow, effects), `Units` (draws the clones), `Beasts` (the bosses and their big moves), `Show` (moves and finishing films), `Body` (how the player's body moves), `Fighter` (keys, aim and which hit comes out), `Leaps` (jumps, flips, landings), `Eye` (camera), `Impact` (what flies when a blow lands), `Numbers`, `Bars` (health bars of others), `Streak` (hit counter), `Tips`, `Vfx`, `Theme` (the look), `Battle` (attack buttons), `PowerWindows` (classes), `ShopWindow` (weapons and upgrades for coins), `PathWindow` (the journey), `Guard` (holds the shield before the body in a block), `TestMenu`, `Hud`, `Sounds`, `Guide` (the arrows on the ground) |
| `art/models` | Blender scripts for the characters, bosses, camps, plants, shops and gear, in the game's look ("Look" in `GAME_DESIGN.md`); `kit.py` has the colours and shapes to start from |
| `art` | The home models, the sword, fists and hat, the store pictures and the UI mockups (`ui/shots.js`). `beasts.py`, `picks.py`, `sheets.py`, `styles.py` and `maps.py` drew earlier ideas and are not the look to follow |
| `scripts` | Studio tools |

## Working on it

The place is "Grow a Clone Army" on Roblox, place id 109896577977666. The scripts only talk to a
Studio that has it open.

    node scripts/studio-sync.js                 send the code to the open place (Edit mode)
    node scripts/upload-image.js art/ui/icons.png "UI icons"   upload the icons; the id goes in Theme.luau (same for patterns.py and shapes.js)
    python scripts/layout.py                    plan the map into src/shared/Layout.luau and options/map/outline.png, then --rebuild-map --dress --docks --look --sculpt
    node scripts/steps.js play "wait 6000" "shot hud"   many Studio steps over one connection; also phones: "device iphone_7"
    node scripts/import-models.js               upload the home models that art/export.py wrote
    node scripts/import-models.js bosses        upload the bosses that art/models/bosses.py wrote
    node scripts/import-people.js new           upload the characters, boats, camps, plants and shops that art/models/light.py, brutes.py and ship.py wrote
    node scripts/import-models.js gear          upload the weapons that art/export_gear.py wrote (uploaded now: 102974709730187); only the fist of "Big fist" is still used
    python art/sun.py                           paint the Black Sun's crown, then upload-image.js; the ids go in Show.luau
    node scripts/studio-sync.js --dress         put those models on the homes and trees
    blender --background --factory-startup --python art/thumbnail.py -- thumbnail   (or icon) the store pictures, into options/
    node scripts/steps.js "client @art/booth.luau" ...                 (Play mode) photos of your own avatar for the store pictures: for each pose two shots, b_<pose>-1 and -0 (attributes Pose and Wall of workspace)
    python art/booth_cut.py <folder>                                    cuts the avatar out of those photos
    blender --background --factory-startup --python art/store.py -- <folder> statue cracked_rock starlight mushroom yeti boss   draws the special clones and the boss, then
    python art/store_paint.py thumbnail <folder> options/store/thumbnail.png                   puts them all on the painted sky (or icon)
    node scripts/test.js      rule tests
    node scripts/st.js lua Client scripts/bot.luau     a scripted player, in Play mode (tour.luau tries everything a tester can, bosses.luau fights the bosses)
    node scripts/steps.js … "record ults 34 @scripts/ults.luau"   films all finishing moves; with a simulated phone the whole picture is seen
    node scripts/steps.js "bot scripts/combo.luau"   the row of four hits, in Play mode (air.luau: air, block and dodge; tour.luau: everything)
    node scripts/steps.js "edit game.ServerScriptService:SetAttribute('SlowSave', 3.5) return 1" play "wait 7000" "test go 3" "wait 2000" "shot late" stop
                                                a save that loads as slowly as in the live game: the guards must still show. Never send
                                                "Ready" by hand in this test, it hides the fault. Set SlowSave to nil afterwards
    node scripts/check.mjs                      format and lint
    node scripts/st.js lua Edit scripts/fights.luau   who beats which camp: the real fight code, many times over (15 s). Run it after any change to
                                                health, damage, healing, prices of the path or clones; TUNE in it tries numbers
    node scripts/steps.js play "wait 4000" "bot scripts/trial.luau 300" stop   the same in real fights in Play
    node scripts/steps.js play "wait 4000" "bot scripts/sea.luau 150" stop   boats, clones at the shore, the way home (PART = "swim": the swim)
    node scripts/steps.js "bot scripts/looks.luau"   measures whether every class shows right on the avatar, in Play mode (15 s); block.luau does the block
    node scripts/steps.js "bot scripts/energy.luau 40"   checks energy, the double jump and mastery (start it in a fresh game)
    node scripts/steps.js "bot scripts/climb.luau 85"   tries to get over the mountains with the double jump and a dash (75 s)
    node scripts/steps.js "edit @scripts/duel.luau"   two stand-in players fight with the real code, in Edit mode (15 s): the arena
    node scripts/steps.js "bot scripts/everyone.luau 50"   "everyone gets everything", and into the arena and back (start it in a fresh game)
    bash scripts/palette.sh Calm Gold           photographs the map under recipes of Look.luau; palette_sheet.py lays them side by side
    node scripts/looks.js [scene ...]           plays the fighting features with real keys, films them and lays the pictures on sheets (FPS=12: more pictures a second; CLOSE=1: only the middle)
    node scripts/steps.js play "wait 5000" "click Menu" "wait 500" "click Shop" "wait 500" "shot shop" stop   presses buttons by their names
    python scripts/pace.py                      progression.xlsx: everything in the game and how long it takes to get (needs openpyxl)
    powershell scripts/publish.ps1              publish to live players (stop Play and save the place first)

`studio-sync.js` refuses any place that is not marked as Clone Army. `--new-place` sets up an empty
place; `--rebuild-map` replaces the map and the terrain, including edits made in Studio;
follow it with `--dress --docks --look --sculpt` in the same call.

The sound board is a tool inside Studio, not in the game: `node scripts/install-soundboard.js`, restart Studio, then Plugins >
Sound board. It plays every sound with all its layers together, also as a fight mixes them.
`art/gear.py` draws the sword, fist, hat and home stand designs into `options/`.

## Before publishing: look at it

Rule tests and the tour do not see a torn arm. After any change to models, poses, effects or the screen, run `looks.luau`
and the scenes of `looks.js` it touches, and look at every sheet: does anything float, tear, point backward, cover the
fight or break the look in `GAME_DESIGN.md`? Look at one class after a class change too, not only the one worn at the start.
On 2026-12-31 torn bodies went live because every automatic check was green.

## Testing in the live game

The owner sees the Test button in the live game too; nobody else does. Add user ids to `Config.Testers`
to let others in. Testers play on a separate test save there.

## A version for playtesters

Publish the open place as a new, private experience (Studio: File, Publish to Roblox As, new
experience). It shows the Test button by itself, because it is not the live place, and has its own saves.
