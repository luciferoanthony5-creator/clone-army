# Playtest of 2026-12-27

Heard on a voice call, so single words may be off.

## Done
- Black Sun: longer, bigger build-up, painted crown, its own sounds.
- Sound picks from the sound board are in the game; rejected sounds have new choices.
- Music: home, walking the island, near a camp, near a boss.
- Weapon, fist, staff and hat models are in the game; Big Fist drops the fist model.
- Heavy landings (Stomp, Big Fist, Giant You), after a reel the owner sent: growing shadow, faster and faster fall, a squash, a dust ring, everyone near hops.

## Still to do
- [ ] Every finishing move: a bigger, more intense build-up.
- [ ] The player's body moves in the finishing moves too (Giant You above all). Done for the six moves on Q and E.
- [x] Dash Cut: sword held up to charge, dash through the enemy, then many cuts appear on the enemy (shing, shing, shing).
- [ ] The passes of Dash Cut and the swing need the owner's eye in motion; Claude only measured them and saw still pictures.
- [ ] Sky Cut: many separate sword sounds, one after the other.
- [x] Removed Candy Crash, Thunder Drum, Clone Wave and Bubble Pop, and with them the loot boxes. Eggs do that job; Black Sun is the prize for beating the crater.
- [ ] Whole outfits for sword hero (armour), giant and wizard. Giant: a larger body rather than giant fists.
- [ ] Magic Ring: more falling lines, more intense.
- [ ] Egg opening: a bigger show. The owner may bring reference games.
- [x] Wind-Up Rex is gone; Bonejaw, a horned tyrant of bone and basalt, takes his place.
- [ ] Gift sounds: the owner chooses them later.

### Said while playing, 2026-12-28 (not live yet; publishing does not wait for the owner's word)
- [x] The sword follows its slash; Dash Cut goes back and forth through one enemy; no raised hands.
- [x] The arrow no longer stops at the base entrance.
- [x] After the first cage: a quest, its reward buys an egg, the guide comes back for that egg, then stays quiet. Level 2 camps are harder.
- [x] The guide shows how to make a strong worker a fighter.
- [x] More player health, and an upgrade for it.
- [x] Finishing moves are one glide of the camera with a performance of the whole body, no cuts.
- [x] The giant really punches.
- [ ] Classes: Swordsman, Tank, Archer, Wizard, Giant, each with its own look. No giant fists and no wizard hat.
- [x] Clones fight with their whole bodies, with slashes and sparks (not yet seen close up).
- [ ] Enemies that look different from each other; camps, boss places, signs, winter trees, clone looks: the owner picks from pictures.
- [ ] Boss places need a rework (choices are on the picking page).
- [x] Each boss walks on planted feet and has its own attacks.
- [x] The owner finished this playtest. Next: the owner picks models, they are built, then the release.
- [x] "Too toy like": real materials, earthier colours and lower sun on the whole map; every model sheet redrawn. (Replaced by the next line.)
- [ ] Rough texture on everything was not what the owner meant. New look: see "Look" in `GAME_DESIGN.md`; close to basic Roblox colours and blocks, gear stays, eggs and shops more colourful. Sheets redrawn and the map restyled in Studio (saved, not published). The owner is sending reels and Roblox screenshots for it.
- [x] The owner's picks from the picking page, 2026-12-28:
  - Classes: 1 Knight, 2 Steel Guard, 3 Forest Hood, 5 Mountain Man, 9 Crystal Sage
  - Clone looks: 2 Golden Statue, 4 Lava Cracked Rock, 5 Galaxy Starlight, 6 Slimy Mushroom, 8 Frozen Yeti
  - Enemies: 1 Raiders, 4 Frost Trolls, 5 Magma Golems, 6 Dark Knights
  - Bosses: 1 Old Kaboom, 2 King Gloop, 3 Bonejaw. Boss places: 1 Volcano Throne, 4 Jungle Ruin, 5 Frozen Bowl
  - Weapons: bows 1 Hunter, 2 Bone; shields 5 Knight, 6 Moss Rock, 7 Iron and Wood; staffs 9 Storm Claw, 10 Raw Crystal, 11 Horned Skull, 12 Ember Root
  - Camps: 1 Raider Tents, 3 Rock Towers, 4 Troll Tents, 6 Log Fort. Signs: 1 Wood Planks. Trees: all nine
  - Eggs: 1 Stripes, 3 Lava Hatcher, 4 Star. Shop: 5 Market Stall. Egg shop: 8 Egg House
- [ ] The models still need to be better, and faces closer to Roblox faces. A fresh session ("clone2") designs the picked subjects anew, without the reels or the old pictures, close to the scrap game's look (`art/models/`, `options/models/`). It shows them in Blender or as PNGs, not as an HTML page. They go into the game once the owner has seen them; the release waits for that.

### Map (owner, 2026-12-28: "a journey")
Green land with homes and shops in the west, level 1 camps to the east, then mountains with passes, and larger obstacles (sea, lake, trails) instead of rings. Drawing: `options/map/outline.png`.
- [x] The first version was a rectangle with bridges over the sea. The owner wanted it more open, with boats, a vaster sea and King Gloop in his own jungle, and approved outline 4.
- [x] Built: two lands with natural coasts and islands, wider lands, free boats, 2 to 3 minutes from home to the far end.
- [x] The town counter sells all three upgrades (the goods stood too close together).
- [ ] The owner's look at it in the game. The boss places, shops and boat are plain blocks until the models come.

### Feel (reel tips 7 to 12, sent by the owner through clone2, 2026-12-28)
- [x] Hitstop: enemies hit by a heavy move freeze for a blink (0.08 s). Bosses do not. Off for players who asked for less motion.
- [x] Impact flash: once when a boss falls, as in the finishing moves.
- [x] Shake, bloom and colour correction were there already. Clashing blades by raycast: left out, too costly with whole armies.
- [ ] The owner's feel of it.
- [x] Players fight players everywhere but in the shop hub, and weapons clash wherever a player fights, never between clones and guards (owner, 2026-12-28). Tested with two players in Studio.
- [x] Decided by the owner: no reward, no record and no parties for fights between players. Clones join any fight of their player, only on Charge.
- [x] Retreat sends the clones home; Follow keeps them close.
- [x] The first quest is one thing: beat 3 camps. The guide shows how to put a clone to work, and leads to the egg after the quest.
- [ ] The owner's ear for the clash sound (sound board, "Two weapons clash").
- [ ] Too strong at the start: a new player now has 5 sword damage and 100 health, and should reach the old start (14 and 200) after about five minutes. Measured: a scripted player that never pauses gets there in 3:00. Waits for the owner's feel.
- [ ] Clones came back too quickly: now after 30 seconds instead of 10. In the scripted run at most 2 of 5 were out. Waits for the owner's feel.
- [x] Player 2 died too fast to an army: all clones together take at most 8% of a player's health a second. Tested with 18 Galaxy clones.

## Not tested yet
Bosses, carrying a cage home, home upgrades, volume sliders, phone, gamepad.
