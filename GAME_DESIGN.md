# Clone Army: design

**In one sentence:** clone yourself, lead your copies into a camp, and run home with what you find.

## The loop (one to three minutes)

1. **Clone.** Press E at the machine. Your copies wear the class that fights the way they do. The starting coins buy exactly two, and the first camp takes both.
2. **March.** Walk to a camp. Its sign shows what is frozen inside before you fight.
3. **Smash.** Fight beside your clones. Orders: follow, charge, retreat.
   - **Charge** is the only order in which clones fight: guards, and the player you are fighting.
   - **Follow** keeps them beside you without fighting. **Retreat** sends them home over roads and bridges, where
     they wait at the gate (owner, 2026-12-28).
4. **Carry.** Grab the frozen pod. You are slow and cannot fight, chasers come, your clones cover you.
5. **Grow.** At home the pod opens and that clone joins you. Spend coins, try a harder camp.

**The first minutes, one thing at a time** (owner, 2026-12-28 and 2027-01-01): clone twice; beat a camp with both and take its cage
home; put the third clone, from the cage, to work, because workers earn the coins; quest: beat 3 camps; its reward buys an egg, and the
arrow leads to it.

**Starting strength** (owner, 2026-12-28): a new player is weak, 5 damage a hit and 100 health, and reaches 14 and
200 after about five minutes. The first five sword steps and four health steps are cheap for that; the later
ones are as before. Saves from before keep their strength.

## The path (2026-12-31, asked for by the owner: one thought-out order, classes and progression together)

`src/shared/Journey.luau` is the only place that says what unlocks when. One chapter for each camp level:

| Beat | You get | Have these first (advice, never a lock) |
| --- | --- | --- |
| start | bare fists, Brawler clones | |
| 1 Raider Tents | Long Sword and Long Bow in the shop, Archer clones | |
| 2 Log Fort | Giant Strength in the shop | hits 3, workers 1, health 4, army 1, clones 1 |
| 3 Rock Towers | War Hammer in the shop, Tank clones | workers 2, army 2, clones 2, hits 5, health 5 |
| 4 Troll Tents | Magic Staff in the shop | workers 3, army 4, clones 3, hits 7, health 7 |
| 5 Beast Crater | Black Sun | workers 4, army 6, clones 5, hits 9, health 9 |

- Every level gives something; a weapon and the clones that fight like it come together.
- After the first egg the ribbon names one next step at a time (`Rules.nextStep`): an upgrade, or the camp. After
  the crater: an army of Galaxy clones, then every upgrade. The arrow still leads only to the first cage and egg.
- The Path window (J) shows all of it as stepping stones.
- The Wizard moved from level 3 to level 4. Saves that had it keep it (`Rules.keepClasses`).
- How long it all takes: `progression.xlsx`, made by `scripts/pace.py` from the real rules.

## How hard it is (owner, 2027-01-01)

What the owner set:
- **The first camp cannot be beaten without the tutorial clones.** A player starts with coins for 2 and has room for 5 fighters.
- **Each next level takes better gear**, not one upgrade for one fight, but always rising.
- **Old Kaboom in the crater is the last fight**, just impossible without the largest army. A few other players can stand in for it.
- **A boat costs money, a new one for each crossing.** A player alone can swim over; clones only come by boat.

How it works (Claude's decisions, not yet judged by the owner):
- **Guards win back health during a fight** (`heal` in `Config.Camps`). Whoever hits too weakly never gets one down, however well they
  dodge. Players who fight together share it, and against one player without any clone it is 2.5 times as fast
  (`Config.AloneHeal`), so that no skill makes up for an army. The game says so: "They heal too fast for you alone! Bring your clones".
- **A boss heals less the more stand against it** (`Config.BossHeal`): numbers count, not only strength. A friend counts as 6 clones, so
  4 players without clones can do it.
- **King Gloop (45%) and Bonejaw (75%) are steps on the way**: weaker, with Lava cages. Only Old Kaboom finishes level 5 and has Galaxy cages.
- A boat is 200 coins each way; a level 4 camp pays 1,360. Clones without a boat wait at the shore. Those left across the sea are back home
  after 30 seconds, also on Retreat.
- Nobody can lock themselves out: before the first camp, no upgrade can be bought with the clones' coins, and a save without them gets them.

`scripts/fights.luau` plays every match-up many times with the real fight code. On 2027-01-01, share of fights won:

| Level | Too weak | As the path wants it |
| --- | --- | --- |
| 1 | alone 0%, also for an expert who is never hit | 2 clones 100% |
| 2 | 5 clones without upgrades 0% | 6 clones 90% |
| 3 | gear of level 2: 0% | 8 clones 100% |
| 4 | gear of level 3: 7% | 12 clones 100% |
| 5, the crater | 15 of the best clones 20%, 15 usual ones 0%; alone with everything 0% | 18 clones 50%, better trained 80%, all Lava 100%; 4 players without clones 100% |

## The five classes

**Every weapon is earned** (owner, 2027-01-01: "Work through all the weapons as something you earn and make a shop UI"). A
class comes with its weapon. A beaten camp puts the weapon in the shop, and coins buy it. In code and saves a class is `style`.

| Weapon | Camp to beat | Price |
| --- | --- | --- |
| Long Sword | 1 Raider Tents | 100 |
| Long Bow | 1 Raider Tents | 250 |
| Giant Strength | 2 Log Fort | 500 |
| War Hammer | 3 Rock Towers | 1,200 |
| Magic Staff | 4 Troll Tents | 3,000 |

Claude's decisions, not yet judged by the owner:
- The prices (`price` in `Powers.Styles`): each weapon is paid off around the time of the next camp, see `progression.xlsx`, "Weapons".
- Without a weapon there are no moves and no finishing move; both show up with the first weapon. The ribbon and a "Press here!"
  sign lead to the shop as soon as the sword can be paid.
- The shop (K, in the menu, or at the market stall in town) sells weapons and upgrades, and can be used from anywhere.
- Saves from before keep every weapon they had (`Rules.keepWeapons`).
- The upgrade "Better sword" is called "Stronger hits" now: it helps fists and every weapon.

| Class | Carries | Fights | Moves | Finishing move |
| --- | --- | --- | --- | --- |
| Swordsman | long sword, shield in a block | linked cuts | Dash cut, Cut storm | Sky Cut |
| Archer | long bow | quick arrows from afar | Power shot (through a whole line), Arrow rain | Arrow Storm |
| Giant | nothing, but is larger | slow fists, grows with hits | Stomp, Big fist | Giant You |
| Tank | long hammer, tall shield | slow blows; takes a third less damage | Shield bash, Iron wall (4 s almost nothing gets through) | Shield Fall |
| Wizard | staff | stars from afar | Star drop, Magic ring | Star Fall |

- **Players are their own Roblox avatar** (owner, 2026-12-31, after turning down the class bodies and seven drawn styles).
  A class shows in a long weapon and in its moves: `shared/Gear.luau` says what each carries, `server/Dress.luau` hangs it on.
- No giant fists and no wizard hat (owner). The Giant fights with bare hands and is a quarter taller from the start. The
  Wizard's staff still changes every 4 sword steps.
- Big shields (owner): the Tank wears a tall one on the arm; the Swordsman's is only seen in a block. In a block
  `client/Guard.luau` holds it upright before the body.
- On a touch screen the whole screen is the attack button (owner, 2026-12-31): tap to hit, hold for a heavy hit. A drag
  turns the camera. There is no sword button, and no swipe to dodge: a dash goes where the player walks, so A or D and dash is a
  side dash (owner, 2026-12-31).
- **Everybody starts with just fists** (owner, 2026-12-31 and 2027-01-01): no weapon in the hand or on the back until the first is
  bought. Fists hit for 0.8 of a plain hit (`Powers.Fists`). The Giant has only fists.
- **Hands hold a weapon, fists, or nothing** (owner, 2027-01-01: "the player should be able to hold nothing"). Key 1 or the fist button
  raises the fists, key 2 or the weapon button draws the weapon; the same again puts it away. Empty hands hang loose and cannot hit;
  blocking and dashing still work, and a move draws the weapon.
- **No vibration** on phones or gamepads (owner, 2027-01-01).
- **Levels make stronger** (owner, 2026-12-31): experience from beaten guards, bosses and camps, also by clones. Each level
  adds 2% damage and health, up to level 50 (`Config.Level`). Older saves start at 1 + 3 for each camp level beaten.
- **Only finishing moves have a camera of their own** (owner, 2026-12-31). Everything else gets small shakes, and the
  dash a slightly wider view: no zoom, no push, no tilt, no speed lines (`client/Eye.luau`).
- The way to the goal is a row of flat arrowheads on the ground that move like a conveyor belt (owner, 2026-12-31).

## Kept from the old folder's ideas

- Clones are copies of the player: the same avatar, with a weapon for their kind.
- A clone fights or works. Workers earn coins but are not there to protect you.
- Raids are walked in the shared world, and the prize is carried home by hand.
- Clones beaten in battle are back after 30 seconds (was ten; too quick for the owner, 2026-12-28).
- One mutation per clone, one visible multiplier (income, health or damage; speed stays the same), no hidden rolls.

## Left out of this first version

Raiding other players, trading, gems, barracks buffs, anything for Robux. Stealing from
players is the strongest next step, once the loop is fun against camps.

## Look (owner, 2026-12-29: "I like the game style and theme that we built this session")

Everything new matches the models in `art/models`: a blocky Roblox world in calm light whose detail is built.

- **Blocks with crisp, cut edges.** Edges are slightly bevelled, rocks and monsters have flat facets. Not
  ovals, not candy.
- **One solid colour per piece**, close to the classic Roblox colours (`PAL` in `art/models/kit.py`). No
  textures, grain, dirt or dents.
- **Detail is built from pieces**: planks, straps, rivets, window frames, chunky moss, leaves and snow.
- **People stand on Roblox's new avatar body**: shaped limbs, hands with fingers, a jointed run. Sturdy, normal
  proportions, never tall and lean. Faces are drawn like Roblox faces, flat and without a nose.
- **Everybody bends at the joints.** Trolls and golems have knees and elbows too. Bosses are heavy: feet stay
  planted, the ground gives way and shakes under a step, and the head stays calm.
- **Only magic, lava, ice crystals, lamps and the Dark Knights' red glow.** Metal has a slight shine, glass is clear.
- **Colours mean something.** Bright blue: clones and the player's side. Gold: rewards. Glowing red and
  dark armour: Dark Knights. Meadow green, woods red and orange, canyon sand, snow white and blue, crater black and lava.
- **Eggs and shops are the most colourful things on the map**, so they are found from far away.
- **Our own designs.** Reels give the feel, not the model.

Where it is made: `art/models` holds every model, `src/server/Sculpt.luau` puts camps, plants and shops on the
map, `src/server/Look.luau` gives everything built from parts the same colours and smooth surfaces.

**In the game, all approved on 2026-12-28:**

| | |
| --- | --- |
| Special clones | Golden Statue, Lava Cracked Rock, Galaxy Starlight, Slimy Mushroom, Frozen Yeti; every other clone is an exact copy of the avatar |
| Guards | Raiders, Dark Knights, Frost Trolls, Magma Golems |
| Bosses and places | Old Kaboom in the Volcano Throne, King Gloop in the Jungle Ruin, Bonejaw in the Frozen Bowl |
| Camps | Raider Tents, Log Fort, Rock Towers, Troll Tents, with Wood Planks signs |
| Weapons | bows Hunter and Bone; shields Knight, Moss Rock, Iron and Wood; staffs Storm Claw, Raw Crystal, Horned Skull, Ember Root |
| Town and land | eggs Stripes, Lava Hatcher and Star; Market Stall, Egg House, nine kinds of trees, boat and dock |

The hero's sword, the giant's fists and the hat come from `art/gear.py` (`Config.Gear`). The owner likes them.

Units ignore walls, so every camp has a door at the back for the chasers and an open front, and the floor
arrow leads through that front.

**Machine and cage** (owner, 2026-12-22): the clone machine is a bubble tube, and what you carry is a cage. Later,
as cosmetics: giant photocopier, clone toaster and gumball machine; glass tube, ice block and glowing egg.
Cosmetics change looks; strength stays the same. How players get them is not decided. Each machine is one
builder in `Valley.luau` that provides `Tray` and `Out`; each cage is one builder in `Camps.luau`.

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

## The world (owner, 2026-12-28; replaces the island with its rings)

One journey from west to east over two lands with natural coasts. The picture is `options/map/outline.png`.
The owner approved the shape on 2026-12-28: open world, no rectangle, a vast sea with boats, King Gloop in
his own jungle, a good piece of land for each place.

1. **Green home land.** Eight homes on one side, at least 370 studs apart, round a town with the shop
   (sword, health and training, at home prices) and the egg house. There are no camps between them.
2. **Level 1 camps**, east of the homes on the same green land.
3. **Green Mountains**: three trails, two of them winding.
4. **Autumn Woods**, level 2, with Mirror Lake and a camp on its island.
5. **Red River**: three bridges into the **Red Canyon**, level 3. South of it lies **Gloop's Jungle**
   with King Gloop's ruin.
6. **The Great Sea**, about 800 studs wide, with small islands and three docks on each shore.
7. **Frozen Wall**: three trails up to the **Frozen Peaks**, level 4, with the Ice Lake and Bonejaw's
   Frozen Bowl.
8. **The Crater**, with Old Kaboom's Volcano Throne.

**Guards** (owner, 2026-12-28): Raiders at levels 1 and 2, Dark Knights at level 3 and beside King Gloop
and Bonejaw, Frost Trolls in the Troll Tents of level 4, Magma Golems beside Old Kaboom. The golems come
as fighters, archers and tanks, all as tough as the tanks beside the other bosses.

**Travel time** (owner: 2 to 3 minutes from home to the far end without stopping): the farthest boss is
2:16 from the nearest home and 2:49 from the farthest, boat included. `scripts/layout.py` prints this.

**Boats** are bought at every dock, 200 coins for each crossing (see "How hard it is"). The player steers; the clones stand on deck and a carried cage comes
along. A crossing takes about 15 seconds. The boat keeps off land and docks by itself; a jump beside a dock
steps onto it. Nobody fights at sea. Chasers stop at the shore and give up. A boat is gone once it has
landed on the other side; an empty one at sea after a minute. The arrow leads to the dock and then to the best dock on the other side.

Mountains are too steep to climb. Water can be swum, slowly. The border is an invisible wall out in the
sea. `scripts/layout.py` places everything; `Rules.gapTo` measures the distance to a barrier and
`Rules.shore` to the coast.

## Players against players (owner, 2026-12-28)

Players can fight each other everywhere except in the shop hub; homes are not safe either. Nobody is hurt on a
boat, or for 5 seconds after a start unless they attack first. A hit does 45% of what a guard would take and never more
than 30% of the other's full health (60% for a finishing move), so strong players cannot end a new one in
one hit. Three hits knock a carried cage loose. The clones of both sides join in while their
player has them on Charge, and fight each other too. It is only combat: no reward, no record, no message about who beat whom, no parties (owner).

**The arena** (owner, 2026-12-31): a stone ring beside the town, for fights between players without clones. No score, no coins,
nothing won or lost, no record and no message about who beat whom. Claude's decisions, not yet judged by the owner:
- One walks in. The clones wait outside the wall. Nobody hits over the wall, and whoever carries a cage is left alone.
- Everybody is equally strong inside: a hit takes the same share of the health, whatever the levels (`Config.Arena`).
- The finishing move has a charge of its own there, filled by hits; the one saved up outside is kept.
- Who is beaten comes back before its gate.

**Clashing weapons**, wherever a player fights: two swings that meet within a quarter of a second give sparks and
a ring of metal, hurt nobody and push both players apart. A guard's blow can be met the same way. Not for
clones against guards, archers, bosses or the wizard's stars. Numbers: `Config.Duel`, `Config.Clash`.

## Fighting (built 2026-12-27)

- Five classes: see "The five classes". Each has two moves; everybody has a dash. "Stronger hits" helps every one.
- **Plain hits come in rows of four** (2026-12-30, after the owner's reel of linked sword swings): each swing
  starts where the last one ended, with hips, legs and a step into it. The fourth is a spin (sword) or both
  fists on the ground (Giant); it hits 1.6 times as hard, throws guards and players, and is followed by a longer
  wait, so the damage a second stays as it was. The wizard's stars have no row. Numbers: `Powers.Combo`.
- **Special hits (built 2026-12-31).** The fourth hit is a stab when walking forward and an uppercut when walking back.
  Holding the button gathers a heavy hit. After a dash or out of the open run the first hit is one of its own. Enemies
  thrown up can be followed and hit in the air, each hit a little higher; the fourth throws them down. From high up a
  hit becomes a slam. The server decides all of it; how hard and how far stands in `Powers.Hits` and `Powers.Air`.
- **Defence.** C blocks from the front and takes most of a blow until the guard breaks. A block or a dash just before
  the blow lands takes all of it, and the next hit is a counter. Guards show a red outline 0.35 seconds before they hit.
- What is built and what is still open: `combat-ideas.md`.
- Whoever is hit blinks red, with a red and white star; numbers start white and turn red; a blade leaves a see-through fan.
  Enemies have a name and level over their heads (in a crowd only the nearest) and a bar from green over yellow to red.
  A beaten one glows cyan, with swirls, and ends in sparkles. Two small lines at the top tell the coins and experience.
- A dash on the ground is a long stride with streaks and sand; in the air it has a ring and lines and glides on.
- **One double jump**, and one dash in the air, until the next landing: jumping must not become flying (owner, 2026-12-31). Two
  who fight their way up with hits in the air may get over a boundary; that edge case is fine (owner).
  `scripts/climb.luau` tries to get over the mountains: the green ones and the Frozen Wall hold, the narrow crater rim does not
  (by jumping again off its steep rock).
- **Mastery** (Claude's decision, 2026-12-31, from the plan after the owner's video): hits with a weapon raise its mastery, 1 to 5.
  The second move opens at 3; at 5 moves cost a third less energy. Older saves keep both moves. Numbers: `Powers.Mastery`.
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
- **Energy** (owner, 2026-12-31): dashes, the double jump and the moves on Q and E use it up and the moves keep their waiting times as
  well; hits, blocks and finishing moves are free. It fills up all the time, also in a fight. Numbers: `Powers.Energy`.
- The battle screen is dark red and gold (owner's pick, 2026-12-31: `options/battle-screen/new/final.png`): level, menu,
  coins, then level, health and energy bars in the lower left, the army orders as small diamonds over them (Z, V, B), a
  task bar in the middle and the weapon with its moves at the right. On a phone the bars are in the upper left.

## Screens (owner, 2026-12-27)

All windows are in the dark red and gold of the battle screen, with serif letters, and open from the Menu button.
Their pieces float over the blurred game, each shaped like what it is. Moves are hero cards and medals, the
army is clone badges, the test tools are a clipboard. Arcs are concentric (`Theme.plate`).

## Sound (2026-12-27)

Every attack, move, finishing move, boss and action has its own sound; home, island and boss each have
their own music. The sound board is a tool in Studio with four pads for each (see README): picks made
there are notes for the next change, the game does not switch by itself. The owner's picks are option 1, which is what plays now; gift sounds are still to be chosen. Lists:
`src/shared/SoundList.luau`, licensed libraries only.

## Home stands (waiting for the owner's choice)

The stands at home are still plain blocks. The four ideas in `options/gear-stands.png` are older than the look above;
the chosen one is built in that look.

## The palette: Calm afternoon (owner, 2026-12-31)

The owner found the game a little bright, liked the light in their Blox Fruits video and picked A, "Calm afternoon", from
`options/look/choices.png`: duller grass and earth, a blue sky with clouds, soft shadows. The few strong colours are the players, banners,
rewards and enemies. All looks are recipes in `src/server/Look.luau`; `Look.Now` names the one in use, then `studio-sync.js --look`.
The models keep their colours; only the trees are shaded a little.

## Test version

Studio, and every place other than the live one, has a Test window (T) and chat commands (/commands)
that reach every fight, move, cage and boss. It keeps its own saves. In the live game only the owner and
`Config.Testers` see it.

"EVERYONE gets everything" (owner, 2026-12-31) lends every player on the server all classes, moves, upgrades and the highest
level, also those who join later. It ends when it is pressed again, when a player leaves, or when the last tester leaves. The
game works on a copy meanwhile, so real saves stay as they were; what is earned in that time is not saved either.

## Decided for the next steps

- **Battlegrounds** (owner, 2026-12-30: "I am thinking of shifting the game to a battle grounds type game"): on
  hold (owner, 2026-12-31). The linked hits and the dash serve both kinds of game.
- **ForgeGUI** is worth using on its free plan (owner, 2026-12-31). Tried on 2026-12-30: only pictures are open; sounds, music and 3D models need a
  paid plan, and it has no animations for Roblox characters on any plan. Free pictures may go into the live
  game: its terms set no limit on them and its FAQ gives full commercial rights (read on 2026-12-31). They can
  become public in its catalog.
- The crater bosses are our own designs; the owner's reels give the feel, and the designs stay
  original (owner, 2026-12-27). Old Kaboom (a tortoise with a volcano for a shell), King Gloop (a slime with swallowed
  clones) and Bonejaw (a horned tyrant in bone and basalt) each have their own place. No two share an attack; each is
  marked on the ground before it lands (`Config.BeastMoves`).
- The five player classes are in: see "The five classes" above.
