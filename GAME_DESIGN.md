# Clone Army: design

**In one sentence:** clone yourself, lead your copies into a camp, and run home with what you find.

## The loop (one to three minutes)

1. **Clone.** Press E at the machine. Your copies wear your avatar. The starting coins buy exactly three.
2. **March.** Walk to a camp. Its sign shows what is frozen inside before you fight.
3. **Smash.** Swing your sword beside your clones. Orders: follow, charge, retreat.
4. **Carry.** Grab the frozen pod. You are slow and cannot fight, chasers come, your clones cover you.
5. **Grow.** At home the pod opens and that clone joins you. Spend coins, try a harder camp.

Long goals: five camp levels, Archer and Tank unlocks, five mutations, the beasts of the crater.

## Kept from the old folder's ideas

- Clones are copies of the player's avatar.
- A clone fights or works. Workers earn coins but are not there to protect you.
- Raids are walked in the shared world, and the prize is carried home by hand.
- Clones beaten in battle are back after ten seconds.
- One mutation per clone, one visible multiplier (income, health or damage; speed stays the same), no hidden rolls.

## Left out of this first version

Raiding other players, trading, gems, barracks buffs, anything for Robux. Stealing from
players is the strongest next step, once the loop is fun against camps.

## Looks (picked by the owner, 2026-12-22)

| | Default, in the game | Later, as cosmetics |
| --- | --- | --- |
| Clone machine | Bubble tube | Giant photocopier, clone toaster, gumball machine |
| What you carry | Cage | Glass tube, ice block, glowing egg |

Camps change with their level: 1 and 2 are war camps, 3 and 4 stone forts, 5 is the copy factory with
the boss. Each style is a function in `STYLES` in `Valley.luau`, chosen by `style` in `Config.Camps`.
Units ignore walls, so every style has a door at the back for the chasers and an open front, and the
floor arrow leads through that front.

Clones are exact copies of the avatar; guards are shadow copies. Cosmetics change looks; strength
stays the same. Each machine is one builder in `Valley.luau` that provides `Tray` and `Out`; each pod
is one builder in `Camps.luau`. How players get cosmetics is not decided. Sheets: `options/`.

## Look (owner, 2026-12-28; replaces the rugged, textured look)

"Everything being roughly textured was not exactly what I had in mind." The look stays close to basic
Roblox: block builds in the classic Roblox colours, like the owner's scrap game.

- **Crisp blocks.** Rounded edges and one solid colour per piece. No grain, dirt or dents.
- **Detail is built, not painted on.** Planks, window frames, straps and rivets are pieces (the lesson of
  the owner's modeling reel). Moss, leaves and snow are chunky blocks, not ovals.
- **Surfaces mean something.** Metal shines, glass is clear, only magic, lava and lamps glow.
- **Colours mean something.** Bright blue: clones and the player's side. Gold: rewards. Red eyes and
  dark armour: enemies. Meadow green, woods red and orange, canyon sand, snow white and blue, crater black and lava.
- **Eggs and shops are the most colourful things on the map**, so they are found from far away.
- The gear designs stay as they are; the owner likes them.

`art/picks.py` draws in this look (`clean`, `mat`); `src/server/Look.luau` puts it on the map.

## Why this loop

- Roblox's guide splits a core loop into moment-to-moment play, a repeated action and progression:
  here march, fight and carry, and a growing army.
  <https://create.roblox.com/docs/production/game-design/core-loops>
- New players decide within minutes and learn from arrows, not text. So there is no tutorial, only
  one goal line and one arrow. <https://create.roblox.com/docs/production/game-design/onboarding>
- "Here's Why Roblox Games Blow Up" (AlvinBlox): explainable in one sentence, fun at once, a reason
  to come back. <https://www.youtube.com/watch?v=Y93DRfB-Deo>
- "How to Improve Your Roblox Game Stats FAST" (Tizzy RBLX): every action needs a sound and a visual
  answer; show rather than tell. <https://www.youtube.com/watch?v=HFcegpPPvpI>
- "Command an Army pro guide" (Chrisu): new players stand and watch their units. So the player
  fights, and is the only one who can carry. <https://www.youtube.com/watch?v=fyT3Dj2yK0o>
- "Spending $100,000 for biggest clone army" (MongoBlox): the fun parts of an existing clone tycoon
  are leading the charge and the size of the army, not the buttons.
  <https://www.youtube.com/watch?v=0X7fX29g6h8>
- Hundreds of units: positions simulated on the server, drawn on each client.
  <https://devforum.roblox.com/t/how-we-are-developing-an-rts-game-with-good-performance-for-more-than-200-units/3281168>

## The island

The owner picked "One island, danger in the middle", then asked for it to be bigger, like an open
world: irregular loops with separate centres instead of rings, and scattered camps (2026-12-27).
Eight homes stand on the outer meadow; woods and canyon, then snow, then the crater with the boss lie
further in. Mountain loops are too steep to climb, so the passes matter, and the arrow leads
through one. Players run faster on open roads. `scripts/layout.py` draws the plan into
`src/shared/Island.luau`.

## Fighting (built 2026-12-27)

- Three styles: Sword Hero (from the start), Giant (level 2 camp; every hit makes you grow), Star
  Wizard (level 3 camp; fights from far). Each has two moves; everybody has a dash.
- Finishing moves: one comes with each style, and Black Sun is the prize for beating the crater. All hit equally hard;
  a rarer one is a better show, not a stronger one. Each has its own short film.
- **A finishing move is charged slowly, by playing rather than waiting** (owner, 2026-12-27): hits, moves,
  beaten guards, beaten camps and cages carried home. One camp gives a quarter to a half. The charge
  is saved. Numbers: `Powers.Gain`.
- A finishing film (feel taken from the owner's reel of seven ultimates, 2026-12-27; the ideas are our
  own): the world turns into one glowing two-colour sky, the hero has a white outline and stays in the
  picture, the hit is one blink of negative colours, a star of slivers and a second sky. No blink for
  players who ask their device for less motion.
- There are no loot boxes. Eggs hold clones, cost coins rather than Robux (owner), and show their odds.
- Attack buttons use the "VIP" look (owner's pick).

## Screens (owner, 2026-12-27)

Windows are open instead of large black rectangles: their pieces float over the blurred game, each
shaped like what it is. Moves are hero cards and medals, the
army is clone badges, the test tools are a clipboard. Arcs are concentric (`Theme.plate`).

## Sound (2026-12-27)

Every attack, move, finishing move, boss and action has its own sound; home, island and boss each have
their own music. The sound board (B, or the Test window) has four pads for each: a tap plays it and the
game uses it at once. The owner's picks are option 1, which is what plays now; gift sounds are still to be chosen. Lists:
`src/shared/SoundList.luau`, licensed libraries only.

## Weapons and stands (waiting for the owner's choice)

Designs in `options/gear-*.png`, drawn by `art/gear.py`. The game still has the plain block versions.

## Test version

Studio, and every place other than the live one, has a Test window (T) and chat commands (/commands)
that reach every fight, move, cage and boss. It keeps its own saves. In the live game only the owner and
`Config.Testers` see it.

## Decided for the next steps

- Players can fight each other everywhere except at home. (Suggested, not decided by the owner: new
  players are protected at first, and the game pays the winner, so nobody loses coins.)
- The crater bosses are our own designs; the owner's reels give the feel, and the designs stay
  original (owner, 2026-12-27). Old Kaboom (a tortoise with a volcano for a shell), King Gloop (a slime with swallowed
  clones) and Bonejaw (a horned tyrant in bone and basalt) take turns. No two share an attack; each is
  marked on the ground before it lands (`Config.BeastMoves`).
