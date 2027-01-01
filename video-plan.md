# Plan from the owner's video (2026-12-31)

Source: the owner's recording of Blox Fruits, 89 seconds (`Videos/2026-12-31 20-17-26.mp4`). Nothing here is built yet.
Watched as pictures, up to 15 a second; the sound was only measured, not heard. Picture strips:
`options/.map/video-2026-12-31/` (not in git). As with the reels: take the feel, keep designs and sounds our own.

## What the owner likes (owner's words, shortened)

Punches as the default way to fight; swords stored on the back; how he moves, above all with weapons; the dash, "with the
same sound"; health numbers that fly off; health bar at the side together with menu, money and level; energy next to health.

## What the video shows, and what we have

| | In the video | Our game now |
| --- | --- | --- |
| Punches | Slot 1 is bare fists. He walks with both fists up. 14 damage against 34 to 40 with swords | Only the Giant punches. Everyone else always has the weapon out |
| Weapon on the back | Two crossed swords on the back; drawn and put away at once with a number key | The sword is part of the body model, always in the hand. Keys 1 and 2 give army orders |
| Sword swings | Rows of four, about 0.45 s apart: 34, 35, 35, 40. Hips and legs turn along. Two blades, each with a see-through white fan and a bright edge | Also rows of four with a stronger fourth. One blade, another slash shape |
| Hit | A big red and white star of spikes, then red swirls; whoever is hit turns red for about 0.2 s, the player too | Blinks white, sparks, chips, a glowing cut |
| Numbers | Start white, rise a little, turn red, sink and fade; about 1 s | Already fly off, with colours for style, critical hits and own damage |
| Ground dash | Brown, black and white streaks at the start, then sand clouds; body stays in a long stride | White ring, lean, trails from hands and feet, a puff |
| Air dash | White ring across the way, a few thin white and black lines for 0.1 s, then a long glide of about 0.4 s | One in the air, 0.2 s long |
| Dash sound | One soft, low whoosh, about 0.25 s, the same every time, much quieter than hits | A whoosh of our own; four choices in the sound board |
| Dash limit | No waiting time seen; each costs energy | 1.5 s wait, no energy |
| Air jumps | Flip, two white rings below. Again and again while energy lasts: he stayed up for most of 39 to 47 s | One second jump with a flip, one wall kick |
| Energy | 175. A dash or air jump costs about 26 to 30, a skill about 15. Comes back at about 19 a second, also while fighting. Plain hits are free | None. Every move has its own waiting time |
| Healing | About 6.5 a second of 405, also in a fight | No healing of our own in the code |
| Bottom left | Yellow Menu button, money, level, purple level bar, green Health 405/405, blue Energy 175/175 | Coins top left, menu buttons down the left side, health in the middle over the move tiles, army orders bottom left |
| Level | Lv. 57 with 13,659 of 21,939; a beaten enemy gave about 300 | No player level; the path (J) and upgrades instead |
| Weapon panel | Bottom right: weapon name, mastery level and bar, its skills with keys; locked ones grey with the level they need; a grey fill shows the wait | Move tiles at the bottom, all moves of a class open at once, no mastery |
| Weapon slots | Three small squares in the middle: fists, power, swords; the dash above them | One class at a time, chosen in a window |
| Enemies | Name and level over the head; the thin bar goes from green over yellow to red | Bar only, always red |
| Enemy beaten | Turns into a glowing cyan shape, swirls round it, then a cloud of sparkles; about 1 s, the loudest sound | Tumbles away, coins fly to the player |
| Reward | Two small lines at the top: money and experience earned | Coins fly in with a number |
| Landing | Sand cloud and a few crumbs | Already there: roll, soft knees, a ring after a high fall |
| Around | Compass, player list with two teams and bounty, green signs over shops | Arrow on the ground; no teams, no bounty |

We have and the video does not show: a clone army, blocking, air rows, heavy hits, finishing moves.

## Proposed order

1. **Energy and dash.** Blue energy bar. Dash, second jump and air dash cost energy instead of waiting; several in a row
   while it lasts. Ground dash with streaks and sand, air dash with ring, lines and a longer glide. New whoosh.
   Start values: 100 energy, 16 for a dash or air jump, 10 back a second (the same shares as in the video).
   The server must count the energy too. Travel times and camp walls have to be checked, because flying over them gets easier.
2. **Screen.** Bottom left, from top to bottom: Menu, coins, level, health, energy, in our "Candy tiles" look. Army orders move.
   Phones need their own layout: the walking thumb is at the bottom left.
3. **Fists first, weapon on the back.** Fists for every class with a raised guard and a row of four (the Giant's punches
   are a start). One key draws or puts away the weapon. Needs each class model with the weapon as a piece of its own:
   Knight, Steel Guard, Forest Hood; the Wizard's staff is one already.
4. **Feel of hits.** Red star and red blink, numbers from white to red, blade fans, names and levels over enemies,
   sparkles when one is beaten.
5. **Level and mastery.** Experience from fights, a level on the screen, skills that open with use of a weapon.
   The largest step, because it has to fit the path and old saves.

## To decide (owner)

1. Are fists for everyone beside the class weapon (Claude's suggestion), or only until the first weapon is earned?
2. Is the level a real one that makes stronger, or shown from the path and upgrades that exist (Claude's suggestion for now)?
3. Do moves on Q and E cost energy as well, or only dash and jumps (Claude's suggestion, as moves already have a wait)?

## The dash sound

The recording must not be cut out and used: that sound belongs to another game or its maker. Find one in Roblox's licensed
library that matches (low, soft, 0.25 s, strongest below about 1,000 Hz) and put it in the sound board for the owner to pick.
