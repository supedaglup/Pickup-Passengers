# First in-game test checklist (v0.1.0)

Do this in single player with debug mode first, then on the dedicated server with two players.

**Setup:** enable the mod, start a new sandbox game (any preset), open the debug menu and spawn a **Chevalier D6** (`Base.PickUpTruck`) and a **Dash Bulldriver** (`Base.PickUpVan`).

## A. Does the mod load?
- [ ] No red error box at the main menu or after loading the world.
- [ ] `console.txt` (in `C:\Users\<you>\Zomboid\`) contains `[PickupPassengers] core loaded`, `menus loaded`, `standing/stumble system loaded`.
- [ ] No lines containing `PickupPassengers` and `error` / `ERROR`.

If the game complains about the vehicle script: note the exact message; it points at a line in `PickupPassengers_Vehicles.txt`.

## B. Climbing in
- [ ] Right-click the truck from the side: **Ride in truck bed** appears (with left/right sub-options).
- [ ] Choosing it: the character walks **behind** the truck and climbs in.
- [ ] Vehicle radial menu (V) next to the truck shows the ride options too.
- [ ] Standing directly behind the truck, pressing the interact key puts you in the bed. Standing by a cab door still puts you in the cab.
- [ ] A second character can take the other bed seat; a third gets no ride option.

Note where the rider appears: floating / sunk / too far forward or back? Write down roughly how far off (in tiles). That tunes `position inside` in the script.

## C. Sitting, standing, shooting
- [ ] The rider is visible, sitting in the bed, and moves with the truck.
- [ ] Hold aim with a firearm: the rider stands up. Release: sits down.
- [ ] Fire at a zombie from the bed while stopped and while moving slowly.
- [ ] Melee: does swinging work or is it blocked? (Either is acceptable, just note it.)

## D. Getting out
- [ ] Vanilla **Exit** puts you behind the tailgate.
- [ ] Radial **Hop out (left side)** / **(right side)** puts you beside the bed, not inside the truck model.
- [ ] Park the truck's left side against a wall: hop out left should leave you at the tailgate instead.
- [ ] While driving ~15 km/h, the radial shows **Jump out!**; using it: you stagger, take minor scrapes, and are out.
- [ ] Above the sandbox limit (40 km/h) the jump option disappears.

## E. Seat switching
- [ ] From a bed seat, radial **Move to other side of bed** works.
- [ ] Vanilla "Switch seat" from the bed to a cabin seat does nothing / is refused.
- [ ] From the driver's seat, no option leads into the bed.

## F. Stumbling
- [ ] Stand (aim) in the bed while the driver goes 40+ km/h: within ~10–20 s you should see **Lost footing!** and drop down for a moment.
- [ ] Stand at 15 km/h on a road: should never stumble.
- [ ] Drive into a wall at 30 km/h while standing: immediate **Lost footing!**.
- [ ] Hit a single zombie at 30 km/h while standing: should *not* count as a crash.

## G. Multiplayer (dedicated server, 2 players)
- [ ] Player B climbs in; player A (driver) sees B sitting in the bed.
- [ ] B stands/aims; A sees B standing.
- [ ] B hops out over the side; A sees B beside the truck, not behind it.
- [ ] Drive with B in the bed; B stays in place on A's screen (no rubber-banding).
- [ ] B jumps out while moving; both clients agree where B ended up.
- [ ] Reconnect while in the bed: B is still in the bed after logging back in.

## H. Other mods
- [ ] With a KI5 or other vehicle mod enabled, their trucks still work and show no ride options unless patched.
- [ ] Mechanics window of the pickup looks unchanged (no new empty parts).

## Reporting back
For each failed item: what you clicked, what happened, and any `[PickupPassengers]` or red error lines from `console.txt`. Screenshots of a rider's position help with tuning.
