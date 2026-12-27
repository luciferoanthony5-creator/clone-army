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
- Clones are never lost in battle: they are back after ten seconds.
- One mutation per clone, one visible multiplier (income, health, damage; never speed), no hidden rolls.

## Left out of this first version

Raiding other players, trading, gems, barracks buffs, loot boxes, anything for Robux. Stealing from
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

Clones are exact copies of the avatar; guards are shadow copies. Cosmetics change looks only, never
strength. Each machine is one builder in `Valley.luau` that must provide `Tray` and `Out`; each pod
is one builder in `Camps.luau`. How players get cosmetics is not decided. Sheets: `options/`.

## Why this loop

- Roblox's guide splits a core loop into moment-to-moment play, a repeated action and progression:
  here march, fight and carry, and a growing army.
  <https://create.roblox.com/docs/production/game-design/core-loops>
- New players decide within minutes and learn from arrows, not text. So there is no tutorial, only
  one goal line and one arrow. <https://create.roblox.com/docs/production/game-design/onboarding>
- "Here's Why Roblox Games Blow Up" (AlvinBlox): explainable in one sentence, fun at once, a reason
  to come back. <https://www.youtube.com/watch?v=Y93DRfB-Deo>
- "How to Improve Your Roblox Game Stats FAST" (Tizzy RBLX): every action needs a sound and a visual
  answer; show, don't tell. <https://www.youtube.com/watch?v=HFcegpPPvpI>
- "Command an Army pro guide" (Chrisu): new players stand and watch their units. So the player
  fights, and is the only one who can carry. <https://www.youtube.com/watch?v=fyT3Dj2yK0o>
- "Spending $100,000 for biggest clone army" (MongoBlox): the fun parts of an existing clone tycoon
  are leading the charge and the size of the army, not the buttons.
  <https://www.youtube.com/watch?v=0X7fX29g6h8>
- Hundreds of units: positions simulated on the server, drawn on each client.
  <https://devforum.roblox.com/t/how-we-are-developing-an-rts-game-with-good-performance-for-more-than-200-units/3281168>

## The island

The owner picked "One island, danger in the middle" on 2026-12-27 (options/plan/index.html), with a
roomy outer ring. Like Rise of Kingdoms: homes and camps are scattered, not in lanes, and the land
gets harder toward the middle. A level 1 camp stands 110 to 200 studs from every home; levels 2 and 3
share the second ring (woods and canyon), level 4 is the snow, the boss sits in the crater. Mountain
rings are too steep to climb, so the passes matter, and the arrow always leads through one
(`Paths.guide`). The look is bright and storybook, not realistic. Every number is in `Config`.

## Decided for the next steps

- Players can fight each other everywhere except at home. (Suggested, not decided by the owner: new
  players are protected at first, and the game pays the winner, so nobody loses coins.)
- The crater bosses are our own designs; the owner's reels are for feel only, never to be copied (owner,
  2026-12-27). Old Kaboom (a tortoise with a volcano for a shell), King Gloop (a slime with swallowed
  clones) and Wind-Up Rex (a tin toy dinosaur) take turns. Built: stomp, breath and falling things,
  each marked on the ground before it lands (`Config.BeastMoves`).
- Ultimate attacks, each with its own cutscene, that players can swap. They are unlocked from loot
  boxes in the shop (owner, 2026-12-27). Not decided: coins or Robux. (Suggested: coins only, with the
  odds shown; Roblox requires shown odds for paid boxes and forbids those in some countries.)
  Feel to aim for, from the owner's sword reel: long glowing trails, ground cracks, one freeze
  frame on the hit, rock debris, a sky that changes colour.
- Fighting styles (picked 2026-12-27; pictures in options/plan): Giant (slow and huge, every hit makes
  you grow; Stomp, Big fist; finisher: as tall as a castle, one stomp) and Star Wizard (fights from
  far, draws circles where stars land; Star drop, Magic ring; finisher: the sky falls).
- Every finishing move gets a short camera scene.
- Attack buttons use the "VIP" look: sunburst tiles that pulse, each with its own colour and movement,
  never overlapping. The exact battle button set is not picked yet.
