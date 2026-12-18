# In-game test checklist (v0.3.0)

Do this in single player with debug mode first, then on the dedicated server with two players.

## Setup

1. **Install the local copy.** Copy the folder `Contents\mods\PickupPassengers` from this repo into `C:\Users\<you>\Zomboid\mods\`. If an older copy is there, delete it first. The result must be `C:\Users\<you>\Zomboid\mods\PickupPassengers\42\...` and `...\PickupPassengers\common\...`.
2. **Turn on debug mode.** In Steam: right-click Project Zomboid → *Properties* → *Launch options*, type `-debug`. (Remove it again when you are done testing.)
3. Start the game → **Mods** → enable **Pickup Passengers**.
4. Start a new sandbox game (any preset).
5. Spawn trucks: right-click the ground → *Debug* → *Vehicle* (or the debug menu's vehicle spawner) → spawn a **Chevalier D6** (`Base.PickUpTruck`) and a **Dash Bulldriver** (`Base.PickUpVan`).

Keep `C:\Users\<you>\Zomboid\console.txt` handy: open it in Notepad after a test and search (Ctrl+F) for `PickupPassengers`.

## A. Does the mod load and add the seats?
- [ ] No red error box at the main menu or after loading the world.
- [ ] `console.txt` contains `[PickupPassengers] core loaded v0.3.0`, `menus loaded`, `standing/stumble system loaded`.
- [ ] It contains `truck check (world init): 29 of 29 pickups have bed seats` and **no** line starting with `PROBLEM:`. **This is the most important line.** A `PROBLEM: these trucks lost their vanilla parts` line means the mod broke the trucks: stop, and do not load a real save with this version.
- [ ] No lines containing `PickupPassengers` together with `error`.

If the game complains about the vehicle script, note the exact message; it points at a line in `PickupPassengers_Vehicles.txt`.

## B. Climbing in
- [ ] Right-click the D6 from the side: **Ride in truck bed** appears (with left/right sub-options).
- [ ] Choosing it: the character walks **behind** the truck and climbs in (climbing animation plays, then they sit).
- [ ] Vehicle radial menu (V) next to the truck shows the ride options too.
- [ ] Standing directly behind the D6, pressing the interact key (E) puts you in the bed. Standing by a cab door still puts you in the cab.
- [ ] A second character can take the other bed seat; with both taken there is no ride option.
- [ ] Park the tailgate against a wall, choose Ride: you get **Tailgate blocked** (and no error).
- [ ] The **Mechanics** window of the pickup shows no new parts.

Note where the rider appears: floating / sunk / too far forward or back? Write down roughly how far off. Tip: debug menu → *Vehicle Editor* shows the passenger positions and lets you move them; tell me the numbers that look right.

## C. Trucks that were already in the world
This checks that pickups which existed before the mod was installed also get working bed seats.
- [ ] On a save (or your server) where pickups were spawned **before** Pickup Passengers was enabled: enable the mod, load, find one of those pickups. **Ride in truck bed** works, and you do not get "seat removed".

## D. Sitting, standing, shooting
- [ ] The rider is visible, sitting in the bed, and moves with the truck.
- [ ] Hold aim with a firearm: the rider stands up. Release: sits down.
- [ ] Fire at a zombie from the bed while stopped and while moving slowly.
- [ ] Melee: does swinging work or is it blocked? (Either is acceptable, just note it.)

## E. Getting out
- [ ] Vanilla **Exit** puts you behind the tailgate.
- [ ] Radial **Hop out (left side)** / **(right side)** plays the climb animation and puts you beside the bed, not inside the truck model.
- [ ] Park the truck's left side against a wall or fence: hop out left leaves you at the tailgate, with the text **Side blocked, used the tailgate**. You must not end up on the other side of the wall.
- [ ] Tailgate against a wall, press Exit: you climb out over a free side instead (no error).
- [ ] While driving ~15 km/h, the radial shows **Jump out!**; using it: you stagger, maybe get a scratch, and are out.
- [ ] At ~30 km/h: you fall over and get 2 scratches (check the health panel).
- [ ] Above the sandbox limit (40 km/h) the jump option disappears.

## F. Seat switching
- [ ] From a bed seat, radial **Move to other side of bed** works: the animation plays and finishes, and you end up on the other side. (If the character gets stuck mid-animation, report it.)
- [ ] Vanilla "Switch seat" window from the bed: the cabin seats cannot be chosen.
- [ ] From the driver's seat, no option leads into the bed.

## G. Stumbling
- [ ] Stand (aim) in the bed while the driver goes 40+ km/h: within ~10–20 s you should see **Lost footing!** and drop down for a moment.
- [ ] Stand at 15 km/h on a road: should never stumble.
- [ ] Drive into a wall at 30 km/h while standing: immediate **Lost footing!**.
- [ ] Hit a single zombie at 30 km/h while standing: should *not* count as a crash.
- [ ] Optional: sandbox *Hard crashes throw standing riders out* on, crash at 30+ while standing: you are thrown out over a side.

## H. Dash Bulldriver
The Bulldriver's bed may be covered by a camper cap (its script has a tailgate door and a closed trunk, unlike the D6). Repeat B, D and E on a Bulldriver and note:
- [ ] Can you see the rider, or are they hidden inside a cap?
- [ ] When standing to aim, does the character stick through a roof?
- [ ] Does E behind the truck open the tailgate instead of climbing in?

Screenshots help here. If it looks wrong, the fix is to drop the Bulldrivers from the list.

## I. Multiplayer (dedicated server, 2 players)
Use the same mod files on server and both players.
- [ ] Server console / log shows `truck check (world init): 29 of 29 pickups have bed seats`.
- [ ] Player B climbs in; player A (driver) sees B sitting in the bed.
- [ ] B stands/aims; A sees B standing.
- [ ] B hops out over the side; A sees B beside the truck, not behind it.
- [ ] Drive with B in the bed; B stays in place on A's screen (no rubber-banding).
- [ ] B stands while A drives fast: B gets **Lost footing!** (this shows B's client knows the truck's speed).
- [ ] B jumps out while moving; both players agree where B ended up, and B's health panel shows the scratches.
- [ ] Reconnect while in the bed: B is still in the bed after logging back in.

## J. Other mods
- [ ] With a KI5 or other vehicle mod enabled, their trucks still work and show no ride options unless patched.

## Reporting back
For each failed item: what you clicked, what happened, and any `[PickupPassengers]` or red error lines from `console.txt`. Screenshots of a rider's position help with tuning.
