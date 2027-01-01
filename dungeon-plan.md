# The new loop: camps and dungeons (draft, 2027-01-01)

Not built. The owner asked for this draft on a voice call on 2027-01-01. Once decided it moves into `GAME_DESIGN.md`.

## What the owner said

- "I think the dungeons is a good idea. I think we should lean towards that direction."
- Shrink the clone part; "maybe the main part of the game should be like dungeons and camps".
- "You can do like zero damage to the army camp, and your clones like do all the damage."
- "Most of the balancing should shift away from health and shift towards damage."
- The crate stealing "doesn't make sense to have it in this game as it is now. But I think maybe the game should have that crate
  stealing as important." (Claude takes the crate to be the cage that is carried out of a camp.)
- Earlier the same day: a boss fight that has begun is closed to others, who can load into one of their own. Camps stay open to
  everybody. The three boss places become queues, each to a dungeon that ends with that boss. The game records who took part.

Everything below is Claude's proposal.

## In one sentence

A clone RPG of camps and dungeons. Steal crates from camps, use them to open the land's dungeon, beat its boss and get out with the big crate.

## The loop

| Step | Time | What you do | What you get |
| --- | --- | --- | --- |
| Camp | about 1 minute | a quick open fight; you do at least half of the damage | coins, experience, the next weapon in the shop |
| Steal | 15 to 30 seconds | carry the crate out while the guards chase you | what is inside, or a lock of the dungeon's gate opened |
| Stronger | seconds | spend coins: weapon and harder hits first, health second | the next camp or the dungeon is within reach |
| Dungeon | about 5 minutes | three rooms, the boss, then out with his crate; closed, alone or with friends | a prize that coins cannot buy |
| Next land, or again | | go on, or do the dungeon on a harder level | better prizes, your record |

## Beating a camp

The owner's question (voice, 2027-01-01): how to beat camps, "and who like does the most work". Claude's proposal:

**The player does about 70% of the damage, all soldiers together at most about 30%.** They mostly keep some of the guards busy.

- Today a clone hits for a number of its own, so the clones overtake the player as soon as there are enough of them. New: a soldier's hit is a
  **share of the player's own**, see "Clones". So the split holds from the first camp to the last, and every stronger hit the player buys makes
  the soldiers stronger too.
- A skilled player can beat a camp alone, slower and with more danger. Soldiers make it easier but are never the key to it.

**A camp in three beats**, about a minute:

1. **The guards.** At most two or three go for the player at once, the others circle or fight the soldiers. Every blow shows before it lands.
2. **The captain**, tougher, with one big move that has to be dodged or blocked. When he falls the rest run away, so a bold player can go
   straight for him.
3. **The crate**: grab it, the alarm sounds, get out.

**Each level asks for something else**, so that stronger gear alone does not carry the player through:

| Level | Camp | What it teaches |
| --- | --- | --- |
| 1 | Raider Tents | hit in a row and dodge |
| 2 | Log Fort | archers on the walls: get to them first |
| 3 | Rock Towers | knights behind shields: break them with a heavy hit |
| 4 | Troll Tents | slow, very hard blows: watch, dodge, hit back |

## Crates: what ties it together

**Today** every crate holds a clone and has to go home. With fewer clones it loses its point, and the way is long: from a level 1 camp 13 to 33 seconds
to the nearest home, from level 3 76 to 103, from level 4 more than 160, and there the sea lies between.

**Proposal: crates go forward, not back.**

- **Key crates open the dungeon.** Camps of levels 3 and 4 guard them. They are carried to the gate of the land's dungeon; three open it the first
  time, one each time after that. From the nearest camps that takes 16 to 29 seconds to King Gloop, 13 to 31 to Bonejaw and 14 to 32 to Old Kaboom
  (distances from `Layout.luau`, at the carrying speed once nobody chases; a little longer with guards behind you).
- **Loot crates** at levels 1 and 2 go home as now, a short way: coins, a soldier, or a discount on the next weapon. The sign
  still shows what is inside before the fight.
- **The boss's crate ends every dungeon.** When he falls the place begins to collapse. One player carries the crate and cannot fight, the others
  clear the way; alone, you throw it ahead, fight, and pick it up again. Whoever gets it out opens it for the whole party.
- **Stealing feels like a heist**: the alarm sounds at the grab, chasers come, three hits knock it loose, as today. New: the carrier can throw it,
  to a friend or out of reach.
- **Stealing from other players** (owner, voice, 2027-01-01): "from each other if someone drops it and it's on the ground. And it has like 5 seconds
  before it goes back to the camp." So a crate is never taken out of somebody's hands: it has to be knocked loose, dropped or thrown first.
  Once it lies on the ground anybody can pick it up; after 5 seconds it is back at its camp.
  - Today it lies for 15 seconds (`Config.DropSeconds`), and only those who fought at the camp can pick it up (`Camps.grab`).
  - Today the guards give up when a crate is dropped and do not come back for the next carrier. They have to chase whoever carries it, or a
    thief gets away for free.
  - Claude's additions: back at the camp it belongs again to those who beat the camp; nobody can take a new player's very first crate; in a
    dungeon only the party is there, so nothing can be stolen.
  - This changes the rule of 2026-12-28 that fights between players bring no reward: for a crate on the ground they now do.

## The journey

| Land | Camps | Dungeon | First win |
| --- | --- | --- | --- |
| Green land, woods and canyon | levels 1, 2, 3 | King Gloop, Jungle Ruin | the way over the sea |
| Frozen Peaks | level 4 | Bonejaw, Frozen Bowl | the way into the crater |
| The Crater | none | Old Kaboom, Volcano Throne | Black Sun |

By the calculated times King Gloop falls after 45 minutes today. He should come right after level 3, at about 15 to 20 minutes, so that
everybody who likes the camps sees a dungeon in the first session.

## A dungeon

- **Queue.** Walk into a ring at the boss place. It waits 15 seconds for others, up to 4 players; "Start now" skips that. Then it is closed.
- **Three rooms, each another task**, so that it is not a fourth camp:
  1. A crowd: many weak enemies. Sweeping hits are best.
  2. A guard captain with two archers on ledges: block, dodge, get to the archers.
  3. A trap room in the boss's own style (Gloop: slime that rises; Bonejaw: ice that breaks; Kaboom: lava that falls).
- **The boss**, with the moves he has now.
- **The way out** with his crate, about 30 seconds, while the place collapses.
- **Falling**: each player gets up twice, at the last door. If all are down at once, the run is over and everybody is back at the queue. What was
  earned in the rooms is kept.
- **Strength goes by the number of players**: more health for each one more, never more damage for a single blow.
- **Harder levels**: each win opens the next, 1 to 10. Enemies hit harder and use more moves rather than only having more health.
- **Record**: wins, hardest level and best time for each boss; who took part is written down by the server at the start.

## Balance by damage

- No healing anywhere: neither guards nor bosses.
- Enemies fall faster and hit harder. Every hard blow shows first (the raised weapon, the mark on the ground), so blocking and dodging decide.
- A blow from an enemy of your strength takes about an eighth of your health, a boss's big move about a third.
- Later upgrades give damage; the health row gets shorter.

## Clones: a few soldiers, not an army

The owner (voice, 2027-01-01):
- "focus this on more of like camp fighting and like dungeon RPG game"
- "we can keep calling it a clone game", but not an army game; "at most you should have like 5 to 10"
- "a few like soldiers", still clones, who are "basically equal to your skill. At the moment you buy them. They're obviously not going to stay equal
  because you can level them up and you can level up."
- The last words were cut off: "set that ... out as number one, like level one". Not clear: whether every new soldier starts at level 1.

Today it is at most 18 fighters and 15 workers, all alike and without a level.

Claude's proposal within that:

- **A soldier is a copy of you with a soldier's gear and a level of their own**, shown over the head: "Archer Lv. 7". A new player is level 1, and so
  are the first two soldiers.
- **A soldier you buy has your level at that moment.** From then on both go their own way: you level by fighting, a soldier by fighting beside you, and
  faster for coins ("Train"). Whoever stays at home falls behind.
- **Own up to 8, take up to 4 along.** Four can be told apart and levelled with care, eight leave a choice: which four for which dungeon? Start
  with 2; the six steps of "Bigger army" become places for more soldiers, so that saves keep what was bought.
- **Roles instead of numbers**: Fighter, Archer and Tank, as the three kinds today. The special ones (Golden, Frozen, Lava, Galaxy) are rare soldiers
  with something of their own instead of up to 6 times the strength: Frozen slows, Lava burns, Golden finds more coins.
- **Equal in level, not in damage.** Four soldiers who hit as hard as the player would do 80% of the work. So at the same level a soldier has about
  the player's health, but hits for about a ninth; four of them together then do 30%. One who is trained above the player does more, one left behind less.
- A soldier who falls is out for the rest of the camp or room, and back after it.
- Nobody loses a clone: those a player has beyond 8 stay at home and earn coins.

This ends three rules decided earlier the same day: the first camp takes both clones, Old Kaboom takes the largest army, and a friend counts as six
clones. The word "army" goes from the screen, the shop and the store page; the store pictures show an army as well.

## How it is built

- **In the same server, in closed places far from the map**, not in servers of their own. It can then be tested in Studio, nobody waits for a
  loading screen, and the fight code stays as it is. At the sea's edge in the north and south there is no land, but positions are sent in 16 bits, which
  reach 2,730 studs from the middle, while the map reaches 2,570 east and west and 1,400 north and south: so they go north and south, past 1,600.
- Eight places are enough at 8 players a server. The place's setting was last known as 60 players, which only the owner can change.
- A dungeon is a list of rooms in `Config`; each room is a camp of the code we have, without a cage, whose end opens the next door.
- Each step can be played and published by itself:
  1. King Gloop's dungeon with plain rooms: key crates at the gate, queue, three rooms, boss, the way out, prize, record.
  2. The owner plays it. Then the trap rooms and the feel.
  3. Clones become soldiers with levels, camps and prices follow.
  4. Bonejaw and Old Kaboom.
  5. Harder levels.

## For the owner to decide

1. **Soldiers**: does one bought later start at your level (proposed) or at level 1? Own up to 8 and take 4 along (proposed)?
2. **The way over the sea**: opened by King Gloop (proposed), or 200 coins for each crossing as it is now? Both can be true together.
3. **The name**: "Grow a Clone Army" no longer fits. A new one is an experience setting, so the owner changes it.
