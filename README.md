# Clone Army

Clone yourself, march your copies into an enemy camp, and carry the frozen clone inside it home
while the guards chase you. A Roblox game, separate from the scrap rocket game in `C:\dev\roblox-dev\scrap`.

| Folder | What is in it |
| --- | --- |
| `src/shared` | `Config` (every number and sound), `Rules` (prices, slots, goals), `Paths` (the way the floor arrow shows), `Ground` (how high the ground is), `Wire` (network) |
| `src/server` | `init` (the game), `Army` (moves all units), `Camps` (guards and pods), `Beasts` (the bosses' big moves), `Valley` (homes, camps, signs, scenery), `Land` (the shape of the island),  `Data` (saves), `Tests` |
| `src/client` | `init` (input, arrow, effects), `Units` (draws the clones), `Beasts` (the bosses and their big moves), `Hud`, `Sounds`, `SoundBoard` |
| `art` | Blender scripts for the design sheets and home scene, and the UI mockups (`ui/shots.js`); all draw into `options/` |
| `scripts` | Studio tools |

## Working on it

The place is "Grow a Clone Army" on Roblox, place id 109896577977666. The scripts only talk to a
Studio that has it open.

    node scripts/studio-sync.js                 send the code to the open place (Edit mode)
    node scripts/upload-image.js art/ui/icons.png "UI icons"   upload the icons; the id goes in Theme.luau
    node scripts/import-models.js               upload the home models that art/export.py wrote
    node scripts/import-models.js beasts        upload the bosses that art/beasts.py wrote (uploaded now: 95520891428214)
    node scripts/studio-sync.js --dress         put those models on the homes and trees
    blender --background --factory-startup --python art/thumbnail.py -- thumbnail   (or icon) the store pictures, into options/
    node scripts/st.js lua Edit scripts/test.luau      rule tests
    node scripts/st.js lua Client scripts/bot.luau     a scripted player, in Play mode
    blender --background --factory-startup --python art/maps.py -- rings       map ideas (also steps, islands), into options/.map
    blender --background --factory-startup --python art/styles.py -- sword     fighting style ideas, into options/.map
    node scripts/check.mjs                      format and lint
    powershell scripts/publish.ps1              publish to live players (stop Play and save the place first; not tried in this game yet)

`studio-sync.js` refuses any place that is not marked as Clone Army. `--new-place` sets up an empty
place; `--rebuild-map` replaces the map and the terrain, including edits made in Studio;
follow it with `--dress`.

In Play mode in Studio, **B** opens the sound board.
