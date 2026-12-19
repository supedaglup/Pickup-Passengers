# In-game test checklist (v0.5.6)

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

## B. Climbing in (sections B to F use a Chevalier D6)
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
- [ ] Keep standing above 25 km/h (it happens more often off-road): now and then a stumble throws you off the truck instead, onto the side you sat on, hurt by the speed. About 1 stumble in 5.
- [ ] **Jump out!** at about 20 km/h: stagger, a couple of scrapes.
- [ ] **Jump out!** at 70+ km/h: fall, many scrapes and cuts, often a fracture (health panel).

## F. Zombies (Chevalier D6)
- [ ] Truck stopped, you on the bed, nobody in the cab. Zombies come: they never scratch or bite you up on the bed. They walk up to the bed beside you (or behind the tailgate) and bang on the truck with the door-bang animation; you hear the truck thump.
- [ ] Sitting, truck stopped: roughly 1 bang in 7 knocks you off. You land **on your back** on the side you were sitting on, even if the zombie banged on the other side. Down there they attack you as usual.
- [ ] Standing (aiming), truck stopped: knock-offs are about half as common as sitting.
- [ ] Standing while the truck rolls slowly (2 to 4 km/h): knock-offs are more common than sitting at the same speed.
- [ ] After you're knocked off, the zombies stop banging and come for you.
- [ ] Rolling slowly (about 5 km/h): knock-offs are clearly rarer.
- [ ] Driving faster than 8 km/h: zombies are left alone, no knock-offs.
- [ ] With someone in the cab too: zombies after them bang on the cab the vanilla way, and those bangs can knock you off as well.
- [ ] `console.txt` shows `zombie heading for the truck bed`, `started banging`, `bang animation landed (marker seen)` and `truck hit while riding`. Tell me if it says `did not play` or `ended without its marker`.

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

## H2. Dash Bulldriver (capped bed)
- [ ] At the back of a Bulldriver: right-click → **Ride in truck bed (left)** (or V → seats): you open the rear hatch, climb in and sit facing forward under the cap. No wall riding.
- [ ] Holding aim does nothing (you stay seated, like a car passenger).
- [ ] The other bed seat works too; switching between the two works.
- [ ] Exit: you get out at the rear hatch.
- [ ] With its cargo area almost full: **Not enough room in the truck bed**.
- [ ] Zombies around the truck can't hurt or knock you off.

## I. Multiplayer (dedicated server, 2 players)
- [ ] Player B climbs onto the bed; player A sees B sitting on the wall, facing inward.
- [ ] B holds aim; A sees B standing. B fires and hits zombies.
- [ ] A drives at normal speed with B on the bed for a minute: **B is not kicked** (speed anti-cheat), and on A's screen B stays on the bed without big jumps.
- [ ] B hops out; both players agree where B is.
- [ ] B jumps out while moving: B's health panel shows the scratches.
- [ ] B disconnects while riding and reconnects: B ends up on the ground next to the truck, unhurt.
- [ ] B on the bed, A in the cab, truck stopped near zombies: B sees them bang on the truck and gets knocked off now and then; A sees the same.
- [ ] B rides on the bed carrying a lot; A opens the bed container: its weight includes B. Same with B in a van cargo seat.

## J. PvP (dedicated server with PvP on, 2 players)
- [ ] A on the ground shoots B sitting on the bed: B gets hit like anyone else.
- [ ] Same with B standing (aiming) on the bed.
- [ ] A swings a melee weapon at B from beside the bed. Either B takes a normal hit (health panel), or, if the game's hit doesn't reach B, it counts as hitting the bed: roughly 1 swing in 7 knocks B off onto their back, on the side B sat on.
- [ ] A swings at the tailgate or the empty side of the bed: same knock-off chance for B.
- [ ] Fists work too. A gun swing (shove) or a shot at the truck does not count.
- [ ] Both A and B with PvP safety on (skull icon crossed out): A's swings at the bed never knock B off.
- [ ] Inside a non-PvP zone: never knocked off by players.
- [ ] `console.txt` on B's game shows `a player hit the truck bed` for each counted hit.

## Reporting back
For each failed item: what you did, what happened, and a screenshot if it's about position. I can read `console.txt` myself.

## K. Reaching the cargo (v0.5.6)
- [ ] Chevalier D6: sitting on the bed wall, the inventory window shows the **truck bed** and you can move items in and out without climbing off.
- [ ] Dash Bulldriver: in a bed seat with the rear hatch **closed**, the truck bed shows and works.
- [ ] Van: in a cargo seat with the rear doors **closed**, the van's cargo area shows and works.
- [ ] Van: the **driver and front passenger** can also reach the cargo area, as in vanilla.
- [ ] No extra "seat" containers show up for the added seats (van, Bulldriver, or standing behind a Chevalier).
- [ ] `console.txt` shows `riders can reach their truck bed / van cargo (3/3 access rules)`.
