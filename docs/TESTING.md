# In-game test checklist (v0.4.0)

Test in single player first, then on the dedicated server with two players. Make sure the game is **not paused** when you right-click; the game opens no right-click menus while paused.

## Setup

1. Copy the folder `Contents\mods\PickupPassengers` into `C:\Users\<you>\Zomboid\mods\`. Delete any older copy first.
2. Enable **Pickup Passengers** in the main menu (for an existing save, it also has to be in that save's mod list).
3. Find or spawn a **Chevalier D6** and a **Dash Bulldriver**.

After a test, open `C:\Users\<you>\Zomboid\console.txt` and search for `PickupPassengers`. Every climb-in step and, while riding, a `ride:` status line every couple of seconds is logged there.

## A. Loading
- [ ] `console.txt` shows `truck check (world init): 29 of 29 pickups have bed seats` and no `PROBLEM:` line.

## B. Climbing in
- [ ] Right-click the stopped truck → **Ride in truck bed (left)**: you walk to the tailgate and end up sitting on the left wall, facing the middle of the bed, not sunk into it.
- [ ] Same for **(right)**.
- [ ] Standing right behind the tailgate and pressing **E** also climbs in.
- [ ] With someone already on a side, picking that side says **Someone is already there**.

## C. Standing and shooting
- [ ] Hold aim: you stand up in the bed. Let go: you sit back down.
- [ ] A quick right-click (to open the menu) does not make you stand up.
- [ ] While standing, clicking at a zombie fires the gun instead of shoving.
- [ ] Standing with a melee weapon: no shove or stomp.

## D. Getting off
- [ ] Right-click → **Hop out (left side)** / **(right side)**: you land beside the truck on that side.
- [ ] **E** while riding hops you off.
- [ ] Park with one side against a wall: hopping out that side lands you on the other side or behind the tailgate.
- [ ] **Move to other side of bed** moves you to the other wall.

## E. Riding a moving truck (needs a second player, or let the truck roll)
- [ ] You stay on the bed and move smoothly with the truck.
- [ ] Standing above 25 km/h, now and then you lose your footing and sit down (no pop-up text).
- [ ] **Jump out!** at about 20 km/h: stagger, a couple of scrapes.
- [ ] **Jump out!** at 70+ km/h: fall, many scrapes and cuts, often a fracture (health panel).

## F. Zombies
- [ ] Truck stopped, sitting on the wall, a zombie walks up to your side: it swings at you, and only when it swings do you sometimes get a scratch, cut or bite (health panel). Clothing can stop it.
- [ ] Same while standing and aiming in the bed.
- [ ] Now and then a swing drags you off: you land **on your back** beside the truck.
- [ ] Driving faster than 8 km/h past zombies: no attacks, no grabs.
- [ ] `console.txt` shows `zombie in reach: ... AttackOutcome=...`. If it also says `never started an attack; using a timer instead`, zombies don't swing at bed height and a timer stands in.

## F2. Rear window
- [ ] On the bed, right-click or V: **Smash rear window** breaks it (bare hands: glass cut, as usual).
- [ ] Then **Crawl into the cabin (Front Right)** takes about 4 s and puts you in that seat.
- [ ] In the cabin, V menu: **Smash rear window** / **Crawl into the truck bed (left/right)**.
- [ ] On the bed, picking a cabin seat in the game's own menu: crawls through if the window is broken, otherwise you climb off and walk to the door. Nothing hangs forever.
- [ ] Works while the truck is moving (crawling; climbing off needs the truck stopped).

## G. Multiplayer (dedicated server, 2 players)
- [ ] Player B climbs onto the bed; player A sees B sitting on the wall, facing inward.
- [ ] B holds aim; A sees B standing. B fires and hits zombies.
- [ ] A drives at normal speed with B on the bed for a minute: **B is not kicked** (speed anti-cheat), and on A's screen B stays on the bed without big jumps.
- [ ] B hops out; both players agree where B is.
- [ ] B jumps out while moving: B's health panel shows the scratches.
- [ ] B disconnects while riding and reconnects: B ends up on the ground next to the truck, unhurt.

## Reporting back
For each failed item: what you did, what happened, and a screenshot if it's about position. I can read `console.txt` myself.
