# The new loop: camps and dungeons (draft, 2027-01-01)

Not built. The owner asked for this draft on a voice call on 2027-01-01. Once decided it moves into `GAME_DESIGN.md`.

## What the owner said

- "I think the dungeons is a good idea. I think we should lean towards that direction."
- Shrink the clone part; "maybe the main part of the game should be like dungeons and camps".
- "You can do like zero damage to the army camp, and your clones like do all the damage."
- "Most of the balancing should shift away from health and shift towards damage."
- Earlier the same day: a boss fight that has begun is closed to others, who can load into one of their own. Camps stay open to
  everybody. The three boss places become queues, each to a dungeon that ends with that boss. The game records who took part.

Everything below is Claude's proposal.

## In one sentence

Fight through camps to get stronger, then clear the land's dungeon and its boss to open the next land.

## The loop

| Step | Time | What you do | What you get |
| --- | --- | --- | --- |
| Camp | about 1 minute | a quick open fight; you do at least half of the damage | coins, experience, the next weapon in the shop |
| Stronger | seconds | spend coins: weapon and harder hits first, health second | the next camp or the dungeon is within reach |
| Dungeon | about 5 minutes | three rooms, then the boss; closed, alone or with friends | a prize that coins cannot buy |
| Next land, or again | | go on, or do the dungeon on a harder level | better prizes, your record |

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

## Clones

Proposal: **three helpers at your side**, the best you have; all others work at home and earn coins, as workers do today. No clone is taken from
anybody's save. Together they do about a third of the damage of a player alone.

- "Bigger army" goes from the shop, and what was paid for it comes back as coins.
- Camp cages stay as the way to better helpers. Galaxy helpers come from harder dungeon levels instead of from the last boss alone.
- The orders (follow, charge, retreat) become one: helpers fight what you fight.

This would end three things decided earlier the same day: the first camp takes both clones, Old Kaboom takes the largest army, and the game's name
promises an army. The store pictures show one too.

## How it is built

- **In the same server, in closed places far from the map**, not in servers of their own. It can then be tested in Studio, nobody waits for a
  loading screen, and the fight code stays as it is. At the sea's edge in the north and south there is no land, but positions are sent in 16 bits, which
  reach 2,730 studs from the middle, while the map reaches 2,570 east and west and 1,400 north and south: so they go north and south, past 1,600.
- Eight places are enough at 8 players a server. The place's setting was last known as 60 players, which only the owner can change.
- A dungeon is a list of rooms in `Config`; each room is a camp of the code we have, without a cage, whose end opens the next door.
- Each step can be played and published by itself:
  1. King Gloop's dungeon with plain rooms: queue, three rooms, boss, prize, record.
  2. The owner plays it. Then the trap rooms and the feel.
  3. Clones become helpers, camps and prices follow.
  4. Bonejaw and Old Kaboom.
  5. Harder levels.

## For the owner to decide

1. **Clones**: three helpers (proposed), a small squad of about six, or none in dungeons but the army stays at camps?
2. **The way over the sea**: opened by King Gloop (proposed), or 200 coins for each crossing as it is now? Both can be true together.
3. **The name**: does "Grow a Clone Army" still fit when dungeons are the main part?
