# Clone Army

Clone yourself, march your copies into an enemy camp, and carry the frozen clone inside it home
while the guards chase you. A Roblox game, separate from the scrap rocket game in `C:\dev\roblox-dev\scrap`.

| Folder | What is in it |
| --- | --- |
| `src/shared` | `Config` (every number), `SoundList` (every sound and song, with other choices), `Powers` (styles, moves, finishing moves), `Layout` (the map, written by `scripts/layout.py`), `Rules` (prices, slots, goals), `Paths` (the way the floor arrow shows), `Ground` (how high the ground is), `Wire` (network) |
| `src/server` | `init` (the game), `Army` (moves all units), `Camps` (guards and pods), `Beasts` (the bosses' big moves), `Fight` (styles and moves), `Boats` (docks and boats; `src/client/Boat` steers them), `Tester` (test commands), `Valley` (homes, town, camps, bridges, signs, scenery), `Land` (the shape of the ground), `Look` (materials, colours and light of the map), `Sculpt` (puts the models of camps, plants and shops on it),  `Data` (saves), `Tests` |
| `src/client` | `init` (input, arrow, effects), `Units` (draws the clones), `Beasts` (the bosses and their big moves), `Show` (moves and finishing films), `Body` (how the player's body moves in an attack), `Vfx`, `Theme` (the look), `Battle` (attack buttons), `PowerWindows` (moves), `TestMenu`, `Hud`, `Sounds`, `SoundBoard` |
| `art` | Blender scripts for the design sheets and home scene, and the UI mockups (`ui/shots.js`); all draw into `options/` |
| `scripts` | Studio tools |

## Working on it

The place is "Grow a Clone Army" on Roblox, place id 109896577977666. The scripts only talk to a
Studio that has it open.

    node scripts/studio-sync.js                 send the code to the open place (Edit mode)
    node scripts/upload-image.js art/ui/icons.png "UI icons"   upload the icons; the id goes in Theme.luau (same for patterns.py and shapes.js)
    python scripts/layout.py                    plan the map into src/shared/Layout.luau and options/map/outline.png, then --rebuild-map --dress --docks --look --sculpt
    node scripts/steps.js play "wait 6000" "shot hud"   many Studio steps over one connection; also phones: "device iphone_7"
    node scripts/import-models.js               upload the home models that art/export.py wrote
    node scripts/import-models.js beasts        upload the bosses that art/beasts.py wrote (uploaded now: 78888427673621)
    node scripts/import-models.js gear          upload the weapons that art/export_gear.py wrote (uploaded now: 102974709730187); Config.Gear says which are worn
    python art/sun.py                           paint the Black Sun's crown, then upload-image.js; the ids go in Show.luau
    node scripts/studio-sync.js --dress         put those models on the homes and trees
    blender --background --factory-startup --python art/thumbnail.py -- thumbnail   (or icon) the store pictures, into options/
    node scripts/test.js      rule tests
    node scripts/st.js lua Client scripts/bot.luau     a scripted player, in Play mode (tour.luau tries everything a tester can, bosses.luau fights the bosses)
    node scripts/steps.js … "record ults 34 @scripts/ults.luau"   films all finishing moves; with a simulated phone the whole picture is seen
    blender --background --factory-startup --python art/maps.py -- rings       map ideas (also steps, islands), into options/.map
    blender --background --factory-startup --python art/styles.py -- sword     fighting style ideas, into options/.map
    node scripts/check.mjs                      format and lint
    powershell scripts/publish.ps1              publish to live players (stop Play and save the place first)

`studio-sync.js` refuses any place that is not marked as Clone Army. `--new-place` sets up an empty
place; `--rebuild-map` replaces the map and the terrain, including edits made in Studio;
follow it with `--dress --docks --look --sculpt` in the same call.

In a test version, **B** opens the sound board: four choices for every sound and song.
`art/gear.py` draws the weapon and stand designs into `options/`.

## Testing in the live game

The owner sees the Test button in the live game too; nobody else does. Add user ids to `Config.Testers`
to let others in. Testers play on a separate test save there.

## A version for playtesters

Publish the open place as a new, private experience (Studio: File, Publish to Roblox As, new
experience). It shows the Test button by itself, because it is not the live place, and has its own saves.
