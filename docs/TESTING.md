# In-game test checklist (v0.5.0)

Test in single player first, then on the dedicated server with two players. Make sure the game is **not paused** when you right-click; the game opens no right-click menus while paused.

## Setup

1. Copy the folder `Contents\mods\PickupPassengers` into `C:\Users\<you>\Zomboid\mods\`. Delete any older copy first.
2. Enable **Pickup Passengers** in the main menu (for an existing save, it also has to be in that save's mod list).
3. Find or spawn a **Chevalier D6** and a **Dash Bulldriver**.

After a test, open `C:\Users\<you>\Zomboid\console.txt` and search for `PickupPassengers`. Every climb-in step and, while riding, a `ride:` status line every couple of seconds is logged there.

## A. Loading
- [ ] `console.txt` shows `truck check (world init): 29 of 29 pickups have bed seats` and no `PROBLEM:` line.
- [ ] It also shows `van check (world init): 87 of 87 vans have cargo seats` and no `PROBLEM with vans` line.
- [ ] It shows `riders now count toward truck bed / van cargo weight` (not `could not wrap ItemContainer`).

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
- [ ] Right-click → **Hop out**: you land beside the truck on the side you sat on.
- [ ] **E** while riding hops you off.
- [ ] Park with one side against a wall: hopping out that side lands you on the other side or behind the tailgate.
- [ ] **Move to other side of bed** moves you to the other wall.
- [ ] On the bed, press **V**: the menu opens with **Hop out**, **Smash rear window** (or **Crawl into the cabin** once it is broken) and **Move to other side**. V again closes it.

## E. Riding a moving truck (needs a second player, or let the truck roll)
- [ ] You stay on the bed and move smoothly with the truck.
- [ ] Standing above 25 km/h, now and then you lose your footing and sit down (no pop-up text).
- [ ] **Jump out!** at about 20 km/h: stagger, a couple of scrapes.
- [ ] **Jump out!** at 70+ km/h: fall, many scrapes and cuts, often a fracture (health panel).

## F. Zombies
- [ ] Truck stopped, sitting on the wall, a zombie walks up to your side: it swings at you, and only when it swings do you sometimes get a scratch, cut or bite (health panel). Clothing can stop it.
- [ ] Same while standing and aiming in the bed.
- [ ] With the truck stopped, roughly 1 swing in 3 drags you off: you land **on your back** beside the truck.
- [ ] Rolling slowly (about 5 km/h): grabs are clearly rarer.
- [ ] Driving faster than 8 km/h past zombies: no attacks, no grabs.
- [ ] `console.txt` shows `zombie in reach: ... AttackOutcome=...`. If it also says `never started an attack; using a timer instead`, zombies don't swing at bed height and a timer stands in.

## F2. Rear window
- [ ] On the bed, right-click or V: **Smash rear window** breaks it (bare hands: glass cut, as usual).
- [ ] Then **Crawl into the cabin (Front Right)** takes about 4 s and puts you in that seat.
- [ ] In the cabin, V menu: **Smash rear window** / **Crawl into the truck bed (left/right)**.
- [ ] On the bed, picking a cabin seat in the game's own menu: crawls through if the window is broken, otherwise you climb off and walk to the door. Nothing hangs forever.
- [ ] Works while the truck is moving (crawling; climbing off needs the truck stopped).

## G. Room in the bed
- [ ] Fill the bed with heavy items until it is almost full (inventory window shows e.g. 105 / 110). Try to climb on: **Not enough room in the truck bed**, you stay on the ground.
- [ ] Empty the bed a bit and climb on. Open the bed's container: its weight now includes you (what you carry + 5).
- [ ] While riding, try to put more into the bed from the ground or the cab than fits: the game refuses, like a full trunk.
- [ ] While riding, move an item from your own inventory into the bed: allowed.

## H. Vans
- [ ] Stand at the back of a **Van** (or a step van): V → seats (or right-click → Enter) shows 4 cargo seats behind the cab (**Cargo Front Left** etc.).
- [ ] Pick one: you open the rear doors, get in, the doors close, you sit inside like a passenger.
- [ ] Four players (or you, one seat at a time) fit in the back.
- [ ] From a front cargo seat, switch to the passenger seat in the cab. From a rear cargo seat, switch to another cargo seat.
- [ ] Exit: you get out at the rear doors.
- [ ] With the van's cargo area almost full, getting into a cargo seat says **Not enough room in the back**.
- [ ] Zombies at the rear doors with the doors closed can't hurt you.

## I. Multiplayer (dedicated server, 2 players)
- [ ] Player B climbs onto the bed; player A sees B sitting on the wall, facing inward.
- [ ] B holds aim; A sees B standing. B fires and hits zombies.
- [ ] A drives at normal speed with B on the bed for a minute: **B is not kicked** (speed anti-cheat), and on A's screen B stays on the bed without big jumps.
- [ ] B hops out; both players agree where B is.
- [ ] B jumps out while moving: B's health panel shows the scratches.
- [ ] B disconnects while riding and reconnects: B ends up on the ground next to the truck, unhurt.
- [ ] B rides on the bed carrying a lot; A opens the bed container: its weight includes B. Same with B in a van cargo seat.

## Reporting back
For each failed item: what you did, what happened, and a screenshot if it's about position. I can read `console.txt` myself.
