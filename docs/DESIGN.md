# Design notes

This records the decisions behind Pickup Passengers and the reasoning, so they can be revisited once in-game testing starts.

Version 0.2.0 was checked against the real 42.23 game files (vehicle scripts in `media/scripts/generated/vehicles/`, vehicle Lua in `media/lua/client/Vehicles/` and `media/lua/server/Vehicles/`, translation files) and against the B41 *Rideable Truckbed*. Section 10 lists what that check changed.

## 1. Script overrides instead of file replacement

The Build 41 *Rideable Truckbed* shipped edited copies of the vanilla vehicle files. That breaks every time the game or another mod touches the same vehicle, and its author said the B42 version should "rely more on scripts".

Everything lives in one script file, `media/scripts/vehicles/PickupPassengers_Vehicles.txt`:

- **a template** `PickupPassengers_TruckBed` that defines the two bed passengers, their seat parts and four ground areas (a new name, so it cannot clash with anything),
- **one short block per pickup** that re-opens the vanilla vehicle and pulls the template in: `vehicle PickUpTruck { template = PickupPassengers_TruckBed, seats = 4, }`. No vanilla content is copied.

### Why static, not from Lua (v0.2.0 tried Lua)
v0.2.0 merged the template from Lua with `VehicleScript:Load`, the method tsarslib and Standardized Vehicle Upgrades use. The first in-game test showed why that does not work for seats: the game only *finishes* a vehicle while it loads the script files. A seat part added afterwards kept `getContainerSeatNumber() = -1` (not linked to its passenger), its `itemType` did not get the mechanic number appended (`Base.NormalCarSeat` instead of `NormalCarSeat2`, "Couldn't find item"), and the seat window drew the bed seats closer together than the cabin seats, consistent with positions not being scaled to the model (scale 1.82). The seats showed as "uninstalled". tsarslib/SVU only add parts and models, which do not need those steps.

Calling the finishing step again (`VehicleScript:Loaded()`) is not an option: nothing uses it from Lua, and it would most likely scale every value of the vanilla vehicle a second time.

### The open question: does re-opening a vehicle add or replace?
Vanilla never declares a vehicle twice and no installed B42 mod does, so this could not be confirmed from files. If it *replaced*, a pickup would lose its model, wheels and cabin seats. `PP_Vehicles.lua` therefore checks every start: for each pickup it looks for wheels, the `FrontLeft` passenger and `TruckBedLeft`, and logs `[PickupPassengers] truck check (world init): 29 of 29 pickups have bed seats`, or a `PROBLEM:` line naming the trucks that were replaced or got no seats. The first test of this build must be done in a throwaway world.

`seats = 4` keeps the vehicle's seat count equal to its passengers, as in every vanilla vehicle and as Rideable Truckbed did.

### Which trucks
The 29 drivable 42.23 pickups, taken from `media/scripts/generated/vehicles`: 9 Chevalier D6 (`PickUpTruck*`) and 20 Dash Bulldriver (`PickUpVan*`). The `*Smashed*` and `*Burnt*` variants are wrecks (the game offers "remove burnt vehicle" on them) and are left out.

## 2. Seats, not a fake mechanic

Riders are real passengers in real seats. This is what gives us, for free and fully synced:

- entering/exiting/seat switching through the vanilla timed actions and network messages,
- riders moving with the truck with no custom position code,
- hitboxes in PvP (a seated character is a normal character),
- vehicle protection (`playerDamageProtection`) applying to them,
- save/load of who sits where.

`showPassenger = true` makes the rider visible in the bed (vanilla hides occupants of normal seats because the cabin model covers them).

### What a seat needs in B42 (checked in vanilla files)
- **A passenger block** with `position inside` / `position outside` (the outside block carries `area = ...`, as in the vanilla pickup files).
- **`anim enter` / `anim idle` / `anim exit`.** Vanilla seats get these from template `PassengerCommon` (`Climb_WindowA` 0.33, `Idle` 1.0, `Climb_WindowB` 0.23). The vanilla enter/exit actions wait for the "animation finished" signal, so a seat without them could hang. The template sets the same values explicitly (not via `PassengerCommon`, which would also set `hasRoof = true`).
- **A seat part.** Every vanilla seat is a part (`template Seat`, e.g. `part SeatFrontLeft { container { seat = FrontLeft, } }`). `vehicle:isSeatInstalled(seat)` is false without one, and vanilla `processEnter` then refuses with "seat removed". Rideable Truckbed added seat parts too. Ours are `SeatTruckBedLeft/Right`, `category = nodisplay` so they do not show in the mechanics screen and cannot be removed and salvaged.
- **The seat item name.** Vanilla parts say `itemType = Base.NormalCarSeat`, but the only items are `NormalCarSeat1/2/3`: the game appends the vehicle's `mechanicType` while it loads the scripts (`NormalCarSeat2` on pickups). Our parts use the same vanilla wording, which works because they are now in the script files. The create/init hooks also have a fallback (`PP.seatItemFor`) that creates `Base.NormalCarSeat<mechanicType>` directly.
- **Trucks already in a save.** New trucks get the seat item from the part's `create` hook (`PickupPassengers.CreateBedSeat`, which uses vanilla `VehicleUtils.createPartInventoryItem` and falls back to `instanceItem`). A truck that existed before the mod was added never runs `create`, so the parts also have an `init` hook, `PickupPassengers.InitBedSeat`, which creates the item if it is missing. Only the server (or single player) does this; it sends the part to clients with `transmitPartItem`.

### Seat indexing
Vanilla pickups have `FrontLeft` (0) and `FrontRight` (1); our seats are appended as 2 and 3. Nothing depends on those numbers: `switchSeat` entries name the target passenger (`switchSeat TruckBedRight`), exactly like vanilla (`switchSeat FrontRight`), and the Lua reads passenger ids / area names at runtime. So the same template also works on a crew cab with 4 or 6 cabin seats.

### Positions
- **Seat (`position inside`)**: `±0.1758 -0.1374 -0.7824` – Rideable Truckbed's in-game-tuned *rear* bed seats on the Chevalier D6. The B42 D6 uses the same model, scale (1.82) and cabin seat offsets as B41, so these carry over. The Bulldriver's rear axle is at the same z (-0.5879), so one template serves both.
- **Climb-in spot (`position outside`, areas `TruckBedSeat*`)**: `±0.2`, z `-1.4`, just behind the tailgate (the D6 body ends at z ≈ -1.09, the Bulldriver at ≈ -1.12). Ground height `-0.467` is the vanilla cabin door value.
- **Side hop-out areas (`TruckBedExit*`)**: x `±0.7`, level with the seats. Vanilla door areas sit at x ±0.67.

## 3. Standing up and firing

**Status after the first in-game test (v0.3.0): not working.** The assumption below came from B41-era mods and could not be checked in the 42.23 files. In game, a bed rider with a shotgun got the aiming reticle but stayed in the seated pose, and firing did nothing. B42 has its own in-vehicle animation set (`AnimSets/player-vehicle/aim` and `ranged/firearm`), so the engine does support firing from a vehicle under some condition; nothing in the vanilla Lua or animation conditions refers to `hasRoof`, so the condition is decided in Java. Next step: test whether a vanilla front-seat passenger can fire with the window closed / open / smashed. If firing depends on an open window, the bed seats can get a hidden door/window that always counts as open.

Original plan:

Project Zomboid already supports attacking from a vehicle seat that has **`hasRoof = false`**: aiming stands the character up and the normal on-foot aim/fire animations play; releasing aim sits them back down. KI5's open-top and turret seats work this way, and the B41 Rideable Truckbed relied on the same flag. So the mod does not touch combat at all – it only flags the bed seats roofless.

Known engine quirk (42.20+): with some animation mods the standing rider can snap back to seated when firing. The community mod *"[B42.20+] Vehicle Aim Roof Fix"* patches that animation set and is compatible with this mod.

A "slightly modified standing animation" would require shipping a custom animset. That is possible later, but it is deliberately not part of v0.x: the vanilla standing aim pose already reads correctly in the bed and keeps the mod free of animation assets.

## 4. Bumps and crashes

Goal from the brief: standing should be a *choice with a cost*, not a free upgrade over sitting, without being punishing.

- **Seated riders are never affected.** Sitting is the safe way to travel.
- **Bumps:** above the sandbox *stumble speed* (25 km/h default) a standing rider rolls, every half second, a chance of `0.3% × (km/h over the threshold)`, tripled off-road, capped at 25%. At 40 km/h on a road that is ~4.5% per check, so on average one stumble every ~11 s; at 35 km/h off-road about one every 4 s. Below the threshold: never.
- **Crashes:** the client tracks the truck's speed every frame. A drop of at least the *crash sensitivity* (12 km/h in one frame) is a crash and always knocks a standing rider down. Running over one zombie costs a few km/h and stays under it.
- **Losing footing** = aiming is cancelled (rider drops back down), aiming is suppressed for 1.5 s and a small endurance loss (no pop-up text since v0.4.0: the rider sitting down shows what happened). Optional sandbox setting: a crash at ≥30 km/h throws the rider out of the bed (a forced exit that ignores the "stopped" and bail-out speed rules).

The detection runs on the rider's own client. The endurance loss is applied by the server in multiplayer (B42 stats are server-owned; vanilla 42.23 changes them with `getStats():remove(CharacterStat.ENDURANCE, x)` – the old `getEndurance/setEndurance` no longer exist).

## 5. Getting in and out

- **In:** at the tailgate. Both bed seats have their outside position behind the truck (areas `TruckBedSeatLeft/Right`), so the vanilla path-to-seat logic walks the rider there and the vanilla enter action climbs in. The menu calls vanilla `ISVehicleMenu.processEnter` (not `onEnter`, whose Shift-click path would first put the player in the driver's seat).
- **Interact key:** vanilla only enters through a *door* (`Vehicles.Use.Door`), and bed seats have no door. The mod adds an `OnUseVehicle` handler: if no vehicle part is in reach and you stand on a bed seat's climb-in spot, you climb in. (The event is created in a server-folder Lua file that loads after client files, so the handler is registered at `OnGameStart`.)
- **Out (stopped):** vanilla Exit = tailgate. Extra radial options hop out over the left or right side (areas `TruckBedExitLeft/Right`).
- **Out (moving):** vanilla refuses to exit unless `vehicle:isStopped()`. The bail-out variant of our action skips that check up to the sandbox speed limit (40 km/h default).

`ISExitTruckBed` follows vanilla `ISExitVehicle` step by step: same `bExitingVehicle` / `ExitAnimationFinished` variables and the seat's exit animation, then `vehicle:exit()` followed by `vehicle:setCharacterPosition(character, seat, "outside")` and `OnExitVehicle`. The engine handles the multiplayer side of `exit()`. Only then is the player moved from the tailgate spot to the side square, if that square is free (not solid, no other vehicle, no wall/fence between – `isBlockedTo`); otherwise they stay at the tailgate spot. Bail-outs skip the animation (10 ticks).

**Doorless-seat guards.** When a seat's entry or exit spot is blocked, vanilla tries another seat and then reads that seat's door (`doorPart:getDoor()`), which errors for a seat without a door. So:
- `processEnter` is wrapped: a bed seat with a blocked tailgate shows "Tailgate blocked" instead.
- `onExit` is wrapped: a bed rider with a blocked tailgate hops out over a free side instead, or gets "Tailgate blocked".

**Bail-out landing:** a stagger (the same variables vanilla's debug stagger sets; a fall above 20 km/h) plus scrapes on hands, forearms, knees or lower legs: none below 10 km/h, 1 up to 25, 2 up to 40, 3 above, and an endurance loss above 20 km/h. Scrapes use `setScratched(true, true)` (no infection). Like endurance, they are applied by the server in multiplayer, through a `sendClientCommand` that `PP_Server.lua` clamps.

## 6. Seat switching rules

Requirement: bed riders may swap sides, but never move into the cabin, and cabin passengers never move into the bed.

Two layers:
1. **Script:** `switchSeat` entries exist only between the two bed seats. The cabin seats keep their vanilla entries (which only name cabin seats). The engine's `canSwitchSeat()` therefore refuses bed↔cabin.
2. **Lua:** `ISSwitchVehicleSeat:isValid()` (confirmed in 42.23, with `self.seatTo` / `self.seatFrom`) is wrapped to refuse any switch where one seat is a bed seat and the other is not, in case another mod or UI forces a switch.

## 7. Zombies

Simplicity and robustness were asked for, so the vanilla rules apply unchanged: a seat without a door/window offers no barrier, so a zombie adjacent to the bed can attack a rider, like through an open window. That makes the bed meaningfully more exposed than the cabin without custom code that could conflict with other vehicle mods. If this turns out too harsh, the least invasive tweak is a sandbox damage multiplier applied in `OnPlayerGetDamage` for bed riders; it is not in yet.

## 8. Weight

Since v0.5.0 riders count toward the bed / van cargo container's weight capacity. See section 12c.

## 9. Things that must still be verified in game

The 42.23 files settled the syntax, names and hooks. What only a game session can show:

1. **Re-opening a vehicle adds to it.** Console shows `truck check (world init): 29 of 29 pickups have bed seats` and no `PROBLEM:` line, the trucks still look and drive normally, and the right-click menu offers the bed. This is the main check of the whole approach. Test it in a throwaway world first.
2. **Bed seat positions and facing** – v0.3.1 puts riders on the side walls, turned inward with `rotate = 0 ∓90 0` (asked for in the first test: people sit on the bed wall facing inward, not forward like in a car seat). Not known yet whether the game applies `rotate` to a seated passenger: no vanilla passenger uses a non-zero rotation. If the rider faces outward, flip the signs; if not turned at all, the facing cannot be set from the script.
3. **Climb-in and side hop-out spots** – may need moving in/out.
4. **Seat parts:** trucks spawned after the mod was enabled *and* trucks that were already in the save can both be ridden (the second case tests the `init` hook). The mechanics screen shows no new parts.
5. **Seat switching inside the bed** plays the climb animation and finishes.
6. **Dash Bulldriver bed.** Unlike the D6 (`TruckBedOpen`, no tailgate part), the Bulldriver has a `TrunkDoor` and a closed `TruckBed` trunk, which suggests a covered bed (camper cap). Rideable Truckbed only patched the D6. Check whether a rider in a Bulldriver is visible and can stand without clipping through a cap; if not, remove the `PickUpVan*` entries from `PP.VANILLA_TRUCKS`.
7. **Interact key** behind the tailgate enters the bed (depends on the game firing `OnUseVehicle` when no part is in reach). On the Bulldriver the tailgate door may take the key press instead.
8. **Multiplayer:** the scrapes / endurance loss requested from the server actually show on the rider; a passenger's client sees a sensible vehicle speed (the stumble system reads it).

## 10. Changes from the 42.23 file check and first test (v0.1.0 → v0.3.0)

| v0.1.0 | Found in 42.23 files | Now |
|---|---|---|
| `vehicle X { template = ... }` re-declarations assumed to merge | No evidence either way in files | v0.2.0: applied from Lua with `VehicleScript:Load` – failed in game (seats "uninstalled", see section 1). v0.3.0: back to static re-declarations, with a self-check on every start |
| `switchSeat 3` / `switchSeat 2` (numbers) | Vanilla and every installed mod use passenger names | `switchSeat TruckBedRight` / `TruckBedLeft` |
| Switch anim `SwitchSeat`, sound `VehicleSwitchSeat` | Vanilla uses `Climb_WindowB` 0.23, sound `VehicleChangeSeat` | Vanilla values |
| No `anim enter/idle/exit` on bed seats | Vanilla enter/exit actions wait for these animations | Added (vanilla values) |
| No seat parts | `isSeatInstalled` needs a seat part with an item; Rideable Truckbed had them | Hidden seat parts + `init` hook for old trucks |
| `seats = 2` left as is | Vanilla keeps `seats` = passenger count; Rideable Truckbed raised it | Set to passenger count |
| Exit action: `exit()` without `setCharacterPosition("outside")`, fixed 25-tick timer | Vanilla calls both and uses the exit animation | Mirrors vanilla |
| Side-square check rejected any square touching a vehicle (incl. our own truck) | – | Only *another* vehicle blocks; walls checked with `isBlockedTo` |
| Thrown out on crash went through the bail-out speed limit, so it often did nothing | – | Forced exit |
| Endurance via `getEndurance/setEndurance` | Gone in 42.23 (`getStats():remove(CharacterStat.ENDURANCE, x)`) | New API, applied by the server in MP |
| Damage via `AddDamage` | Not used by vanilla Lua; `setScratched` is | Scrapes, applied by the server in MP |
| Interact key claimed to enter the bed | Vanilla only enters via doors | `OnUseVehicle` handler added |
| Blocked tailgate | Vanilla fallback errors on doorless seats | Guards in `processEnter` / `onExit` |
| Translations `ContextMenu_EN.txt` etc. | 42.23 uses `Translate/EN/ContextMenu.json` etc. (JSON) | JSON files |
| No `common/` folder | Every installed B42 mod has `common/` next to `42/` | Added |
| Seat offsets were guesses | Rideable Truckbed's tuned rear-seat values | Used those |
| `FillMenuInsideVehicle` hooked | Does not exist in 42.23 (hook was already optional) | Unchanged (radial menu covers it) |

Confirmed unchanged in 42.23: `ISVehicleMenu.FillMenuOutsideVehicle(player, context, vehicle, test)` (player is a number), `showRadialMenu(playerObj)` (calls `showRadialMenuOutside` itself), `onEnter(playerObj, vehicle, seat)`, `getVehicleToInteractWith(playerObj)`, `ISSwitchVehicleSeat:isValid()` with `self.seatTo`, `vehicle:getAreaCenter(name)` returning a vector, `area = ...` inside `position outside`, and `hasRoof` / `showPassenger` as passenger keys.

## 11. v0.4.0: riding ON the bed instead of in a seat

In-game tests on 42.23 settled three things about vehicle passengers:

- A seated passenger always faces forward. `rotate` in the seat's `position inside` is ignored, and so is Lua `setDir` every tick.
- No passenger can stand up or fire, not even in a front seat with the window smashed. `hasRoof = false` only shows the aiming reticle.
- So with seats, "sit on the bed wall facing inward" and "stand up and shoot" are both impossible.

Since v0.4.0 a bed rider is a normal on-foot player that the mod keeps on the bed (`client/PickupPassengers/PP_BedRide.lua`):

- **Getting on:** "Ride in truck bed", the interact key at the tailgate, or the vanilla seat window. The rider walks to the tailgate, then is placed on that side's bed wall.
- **Sitting:** a new animation entry, `AnimSets/player/idle/PP_BedWallSit.xml`, plays the game's own chair animation (`Bob_SatChair`) while the variables `PP_BedWallSit` and `PP_BedSitOk` are set. The rider is turned to face the middle of the bed. Movement keys are ignored while sitting.
- **Standing:** chosen from the menu, or by aiming. The rider stands in the bed and aims and fires as on foot. Lost footing and crashes work as before (sandbox options), but they sit you down instead of out of a seat.
- **Every frame**, both on player update and just before drawing, the rider is put back at the truck-relative spot (the bed seat's `inside` offset). The game's falling state is cleared each time, because nothing under the rider counts as floor.
- **Getting off:** hop out (or jump out while moving) over the left or right side, falling back to the other side or the tailgate.

The bed seats and their parts stay in the vehicle scripts. They give the spots and the climb-in areas, and keep modded-truck support working, but nobody sits in them any more.

Measured in game: the truck's z is 0.000 and the bed seat spot is 0.050 above it. The game pulled a held player down by up to 0.05 per frame and showed the falling animation. The truck body did not push the player at all.

Still to verify:
1. Clearing the falling state stops the falling animation.
2. Heights look right.
3. Aiming and firing work while held.
4. Riding a moving truck looks smooth.
5. In multiplayer, other players see the rider correctly and the server's anti-cheat accepts a player moving at truck speed.

### 11a. Second v0.4.0 test (single player)

- **Works:** climbing onto the wall, facing inward, standing up, aiming and firing. The log showed `falling=false`, so clearing the falling state works.
- **Too low:** riders held at 0.060 (sitting) and 0.035 (standing) sank about half a metre into the bed. The heights are now 0.24 and 0.22 levels above the truck, with temporary `[Tuning] Raise/Lower` options in the riding menu to find the final values.

### 11b. Multiplayer risks of on-foot riders (not yet tested)

1. **Speed anti-cheat.** The server sees an on-foot player moving at truck speed. With `AntiCheatSpeed=2` (kick), which the user's local `servertest.ini` has, riders may get kicked. A server admin can set it to log only.
2. **Jitter.** The rider's and the truck's positions are synced separately, so other players may see the rider lag behind at speed.
3. **Zombies.** The rider is only a little above the ground, so zombies beside the truck can probably reach them.

Fallback if (1) or (2) turn out bad: a speed switch. Above a sandbox speed the rider becomes a real, synced vehicle passenger (forward-facing, can't fire). Below it they are back on the wall. No animation trick can do this instead, because the game blocks passenger firing in its own code, not in the animation.

### 11c. Third v0.4.0 test (single player)

- **Height:** the user tuned it in game to 0.28 levels above the truck for both sitting and standing. The tuning options are removed.
- **Shoving:** clicking at a zombie while standing did a shove like on the ground, which can't reach from the bed. While standing, the mod now:
  - turns shoving and stomping off (`setAuthorizeShoveStomp(false)`, as the game's tutorial does);
  - keeps the rider aimed while a gun is in hand (`setIsAiming(true)` each update, as the game's fishing does), so a click always fires.
  Both are undone when sitting or getting off.
- **Interact key (E):** sits you down when standing, and hops you off when sitting. This works even if the right-click menu can't open while aiming.
- **Zombies:** they could not attack or grab the rider sitting on the wall. Not decided yet whether that is wanted.

### 11d. Release preparation

- **Aim to stand, release to sit**, like Rideable Truckbed. The Stand up / Sit menu options and the forced aiming are removed. The aim button is also read directly (right mouse or the Aim key held for 200 ms), in case the game ignores aiming while the rider sits with movement locked. Letting go for 400 ms sits you back down. Shoving stays off while standing.
- **Zombie grabs.** The game does not let a zombie reach a rider at bed height (seen in the third test). So twice a second, while the truck is at or below *Max speed for zombie grabs*, the mod looks for a zombie within 1.2 tiles of the rider. With *Zombie grab chance* (% per second) that zombie drags the rider off: they land knocked down on the side nearest the zombie, and normal zombie attacks take over. There are three sandbox options for this.
- **E** always hops you off.

### 11e. Fewer pop-ups, no jump speed limit

- Pop-up texts only appear when something the player tried is refused for a reason they can't see: "Tailgate blocked", "Someone is already there", and "The truck is moving" when trying to climb onto a moving truck. Being thrown out, losing footing, being dragged off, or landing on another side than chosen are visible, so they show no text.
- Jumping out is allowed at any speed. The sandbox options "Allow jumping out of a moving truck" and "Max speed to jump out" are removed. The landing damage (stagger or fall, 0–3 scrapes, endurance above 20 km/h) is the price.

### 11f. Landing damage, zombie attacks, rear window

- **Landing** (jumping out, thrown out, or dragged off a moving truck): the server computes everything from the speed (`PP.applyLanding`):
  - scrapes: 1 per 12 km/h, up to 5;
  - cuts: above 35 km/h, one more per 20 km/h, up to 3;
  - deep wound: above 60 km/h, with a chance of (speed − 60) × 1.5 %;
  - damage: (speed − 10) / 2, spread over the hurt parts, with blood on them;
  - fracture: from the sandbox *fracture speed* (default 50), with a chance of 20 % + 2 % per km/h above it, mostly on legs and forearms;
  - endurance: speed × 0.004, up to 0.5.

  This also fixed an old bug: the scrape list used "Knee" body parts, which don't exist in the game, so those scrapes were silently skipped.
- **Zombie attacks:** the game never lets a zombie reach a rider at bed height, so the mod checks twice a second while the truck is at or below the sandbox speed.
  - The nearest standing zombie within reach counts: 1.2 tiles for a sitting rider, 1.5 for a standing one. Crawling and knocked-down zombies don't.
  - It swings about every 1.5 s, and half the swings land. The server then applies a scratch (55 %), laceration (30 %) or bite (15 %) to a body part it can reach: back, arms, hips and thighs when sitting on the wall; legs and feet when standing.
  - Clothing defence is checked with `getBodyPartClothingDefense` (a blocked hit tears a hole). Infection follows `ZombieLore.Transmission`: bite always; laceration 25 % and scratch 7 % only with "Blood and Saliva"; never with "None".
- **Grabs:** the default chance is now 15 % per second. The rider is turned to face the truck and falls backwards ("pushedFront", `Bob_StumbleBackFall`), so they land on their back.
- **Rear window:** the part is `WindshieldRear`, which isn't openable in the base game. Crawling is allowed when it is removed, destroyed, or (for modded trucks) open.
  - Bed → cabin: `ISCrawlRearWindow` (200 ticks, about 4 s) stops riding, then uses `vehicle:enter`, `setCharacterPosition`, `transmitCharacterPosition`, like the game's enter action.
  - Cabin → bed: `vehicle:exit`, then the normal bed mount. The option is in the V radial menu.
- The V radial menu now also lists the riding options (hop or jump out, other side, crawl into the cabin).

### 11g. Real zombie swings, smashing the rear window, no endless actions

- **Zombie attacks follow real swings.** Every half second the mod lists the zombies within reach of the rider (standing, not crawling or knocked down) and calls `setTarget(rider)` on them; the earlier log showed zombies did not target a standing rider. Every frame it reads each one's `AttackOutcome` animation variable. When that switches to `"start"`, a swing has begun. About 0.4 s later that swing either grabs the rider (`ZombieGrabChance`, now **% per attack**; since v0.5.0 `ZombieGrabChanceStopped`, scaled by speed, see 12a) or has a 50 % chance to land a wound (`PP.applyZombieHit` on the server). If no swing is seen within 4 s of a zombie being in reach, a timer (one swing per 1.2–1.8 s) stands in, and the log says so. The game's attack check itself never connects at bed height.
- **Endless actions:** the game's walk-there-first actions (`ISPathFindAction`, `ISWalkToTimedAction`), used for entering a seat, smashing a window from outside or opening containers, could never arrive while a rider is held on the bed. They now cancel themselves for riders. While an action runs, the bed hold stops forcing the facing and unlocks movement, so an action that turns the player can finish.
- **Seat choice while riding** (`ISVehicleMenu.processEnter`):
  - the other bed side moves you over;
  - a cabin seat crawls through a broken or missing rear window;
  - otherwise, with the truck stopped, you climb off and the game walks you to the door.
- **Smash rear window** from the bed (right-click or V) and from the cabin (V) queues the game's own `ISSmashVehicleWindow` on `WindshieldRear`.

## 12. v0.5.0: grab scaling, V menu on the bed, rider weight, vans, bed covers

Test log before this version:
- Crawling through the rear window into seat 0 worked.
- Zombies next to a bed rider never start an attack animation (`AttackOutcome` stays empty), so the timer fallback from 11g is what runs. The game's zombie attack does not reach a player at bed height. This version does not change that.

### 12a. Zombie grab chance scales with speed

The option `ZombieGrabChance` (15 %) is replaced by `ZombieGrabChanceStopped` (default 30 %, range 0–100).
- It is renamed so existing saves and servers pick up the new default instead of keeping 15.
- Per swing: `chance = ZombieGrabChanceStopped × (1 − speed / ZombieGrabSpeed)`, so 30 % stopped, 15 % at half the limit, 0 at the limit (`R.grabChance` in PP_BedRide.lua).
- Above `ZombieGrabSpeed` there are no attacks at all, as before.

### 12b. V menu on the bed

A bed rider is an on-foot player. Vanilla `showRadialMenu` therefore builds the outside menu, which has nothing to offer from the bed. That menu stays empty, so vanilla never displays it, and the slices the mod added never showed.
- Fix: for a rider, the hook skips vanilla and opens the menu itself, using the same calls as `showRadialMenuOutside` (position, `addToUIManager`, sounds, joypad focus). V again closes it.
- Riding options (right-click and V): **Hop out** / **Jump out!** over the rider's own wall (same as E), Smash rear window or **Crawl into the cabin (seat)**, and **Move to other side** when it is free.

### 12c. Riders take room in the bed / van cargo area

How vanilla works:
- The pickup bed (`TruckBedOpen`, capacity 110) and the van cargo area (`TruckBed`, 130; step van 160) are vehicle containers with a weight capacity.
- Lua asks `ItemContainer:hasRoomFor()` before every transfer (`ISInventoryTransferAction:isValid`, `ISGrabItemAction`, the inventory pane's drag checks).
- The inventory window shows `ISInventoryPage.loadWeight()`, which is `getCapacityWeight()`.
- Players are not items, and vanilla does not count passengers against a trunk.

What the mod does (PP_Load.lua):
- **Rider load** = `getInventoryWeight()` (everything the rider carries, their own encumbrance) + `RiderSpace` (sandbox, default 5).
- **Riders** are the bed-wall riders, van cargo seat passengers (`VanTrunk*`), and bed seat passengers while the bed is covered.
- **Getting on** (bed wall, crawl from the cab, covered bed seat, van cargo seat, switching from the cab into a cargo seat) is refused with red text if contents + riders already aboard + you > capacity (`getEffectiveCapacity`).
- **Riders aboard:** `ItemContainer.getCapacityWeight` and `.hasRoomFor` are wrapped through `__classmetatables[ItemContainer.class].__index`, the same way B42 workshop libraries reach Java methods.
  - The wrap only adds the rider load for a vehicle part container named `TruckBedOpen` / `TruckBed`. Every other container is untouched.
  - So the inventory window shows "contents + riders / capacity", and the game refuses items that no longer fit.
  - Moving an item from a rider's own inventory into that bed is always allowed: the total stays the same.
- **Limits:**
  - Only Lua callers see the wrap. A check made inside Java (for example a server-side validation) still sees the plain contents.
  - The truck's driving weight and handling are not changed.
  - If the wrap can't be installed, the log says so and only the get-on check remains.
- **Multiplayer:**
  - A client does not know other players' full inventories, so each rider's client reports its own load (vehicle id + load) with the `riderLoad` command when it changes, and every 10 s.
  - The server passes it to all clients, which count remote riders that are still in or right next to that vehicle.

### 12d. Van cargo seats

Vanilla 42.23 checked:
- 58 drivable "Van" family vans (Van, VanMail, VanAmbulance, VanRadio, company vans) and 29 step vans have 2 seats, a `DoorRear` and a `TruckBed` cargo container.
- The 9 `VanSeats*` vans already have 6 seats. Wrecks are left out.

`PickupPassengers_Vans.txt` uses the same method as the pickups: two templates (`PickupPassengers_VanTrunk`, `PickupPassengers_StepVanTrunk`, which differ only in seat height), then one re-declaration per van with `seats = 6`.
- **Passengers** `VanTrunkFrontLeft/FrontRight/RearLeft/RearRight` (seats 2–5):
  - inside at the 6-seat van's x (±0.1923), z −0.15 / −0.65, at the cab seat height;
  - `door = DoorRear`, outside at the rear doors (area `TruckBed`);
  - the animations from vanilla `PassengerCommon` are written out, because that wildcard ran before these passengers existed.
- **Normal vehicle seats:** vanilla enter and exit go through the rear doors (open, enter, close). Riders sit facing forward and are protected like any passenger, with no mod zombie code.
- **Seat switching:** between the cargo seats, and from the front cargo seats into the cab. Switching from the cab back is not added, because it would mean re-opening the vanilla cab passengers from a template, which is unproven. The mod never touches them.
- **Seat parts** `VanTrunkSeat*`: hidden (`nodisplay`), and given a car seat item by the same create/init hooks as the bed seats. They are deliberately not named `Seat*`, because the vans' `part Seat*` rule would make them removable seats.
- **Startup check:** `PP.checkVans` logs `van check (...): N of 87 vans have cargo seats`. It reports wheels and seat count for any van that is off.

### 12e. Bed covers

There is no pickup bed cover in vanilla 42.23:
- the pickups have no such part;
- the only cover is the `UtilityTrailerCover` trailer.

`PP.bedCovered(vehicle)` treats a pickup as covered while an item is installed in a part whose id contains cover / cap / shell / topper / canopy / tonneau (not seat or hubcap parts). A mod can also replace that function.

While a bed is covered:
- "Ride in truck bed" enters the bed seat with the vanilla passenger flow, facing forward and safe, with no wall-sit, standing, aiming or zombie grabs;
- the bed-rider stumbles and the rear window crawl are off;
- the seat counts toward the bed's weight like a van cargo seat.

This path is untested, because no vanilla truck can reach it. (v0.5.1: the Dash Bulldriver now takes this path, see 13b.)

## 13. v0.5.1: zombies knock riders off by attacking the truck; the Bulldriver is capped

### 13a. Zombies attack the truck, not the bed rider
The 0.5.0 log confirmed again that zombies never start an attack on a bed rider: the swing detector saw nothing and the timer stood in. The user asked for no timer at all: riders are never attacked directly, and attacks on the truck can knock them off.

How vanilla attacks a car (42.23 animation files, `AnimSets/zombie/attackvehicle*`, `actiongroups/zombie/idle/to_attackVehicle.xml`):
- A zombie whose target sits inside a vehicle enters the `attackvehicle` state (`bAttackVehicle`; `attackvehicle-network` on MP clients).
- If the passenger is exposed (open or broken window), it plays `bite`. Otherwise it plays `thump` (`Zombie_DoorBang`, or `Zombie_DoorShoulder` on small cars), with a `ThumpFrame` event at the end of each loop.
- A bang plays the sound `ZombieThumpVehicle` or `ZombieThumpVehicleWindow` (`scripts/generated/sounds/zombies/sounds_zombie_foley.txt`).
- Lua has no event for any of this.

What the mod does (`R.zombieContact`, PP_BedRide.lua):
- Every 250 ms it lists zombies within 3.5 tiles of the truck.
- A zombie whose target is a local bed rider on this truck is re-targeted to the nearest person sitting inside the truck, so it bangs on the truck instead of standing there.
- Each frame it watches for a bang: the start of a thump sound on a zombie's emitter, or on the truck's emitter (then counted for the nearest zombie in the attack state). Which emitter plays it is not known, so it checks both.
- If no bang sound has ever been seen, a zombie in the attack state (`AttackVehicleState`, if Lua can see it, or `bAttackVehicle`) whose target is in this truck counts one bang per 1.7 s. The log says so once.
- Each bang rolls `R.grabChance` (unchanged: 30 % stopped, falling with speed to 0 at `ZombieGrabSpeed`) for each local rider. A knock-off is the old drag-off: onto the back, on the side of the zombie that banged.

Removed: the direct scratch / cut / bite (`PP.applyZombieHit`, the `zombieHit` server command, the `ZombieAttack` sandbox option), the swing detector and the timer. The other zombie options keep their keys, with new texts.

Known gap in 0.5.1: with nobody inside the truck, zombies had no reason to attack it. Fixed in 0.5.2 (13c); the re-targeting to the cab occupants was removed there.

### 13b. The Dash Bulldriver is a capped bed
In 42.23 the Bulldriver (`PickUpVan*`, all 20 drivable variants) has its cap in the model (`Vehicles_PickUpVan`, texture `vehicle_pickupshell`). Its cargo part is a closed `TruckBed` (capacity 130) behind a `TrunkDoor` hatch. The Chevalier D6 has an open `TruckBedOpen`. Checked on every `template vehicle PickUp*` in the game's scripts.
- `PP.bedCovered` returns true for a vehicle with a `TruckBed` part and no `TruckBedOpen` part, so all the covered-bed rules from 12e apply.
- The Bulldrivers now use the new template `PickupPassengers_CappedBed` instead of `PickupPassengers_TruckBed`. It keeps the same passenger ids (`TruckBedLeft` / `TruckBedRight`) and seat parts. The passengers have `hasRoof = true`, `door = TrunkDoor`, `area = TruckBed`. They sit facing forward at ±0.1758 / -0.1374 / -0.7824 (the Bulldriver's cab seat x and height; the B41 bed values). There are open / close door animations like the van cargo seats.
- Vanilla never uses a trunk hatch as a passenger door. This is untested, like the van `DoorRear` seats.
- The vanilla Exit hook no longer offers "hop out over the side" on a covered bed.

### 13c. v0.5.2: zombies bang on the bed, even with an empty cab
The user decided: zombies attack the truck whenever someone rides on the bed, cab occupied or not, and they do it at the rear, close to where the riders sit.

Vanilla can't do this: the attack-vehicle state needs a target inside the vehicle. So the mod drives the zombies itself (PP_ZombieBang.lua), with the method the Bandits mod (workshop 3268487204, 42.20–42.22) uses to make zombies act:
- **Animation.** `zombie:setBumpType("PP_TruckBang")` puts the zombie in its `bumped` state. That state is reachable from idle, pathfind, lunge, attack, face-target and attackvehicle (vanilla `actiongroups/zombie/*/to_bumped.xml`). The new node `AnimSets/zombie/bumped/PP_TruckBang.xml` matches that BumpType and plays vanilla `Zombie_DoorBang` once (speed 0.8, like vanilla's thump). At the end it sets `PP_TruckBangHit=true` (the bang lands, like vanilla's ThumpFrame at End) and `BumpAnimFinished=true` (vanilla's way out of `bumped`; the zombie then goes back to chasing).
- **Spots.** For every truck with an open-bed rider there are 4 spots: the side hop-out areas `TruckBedExitLeft/Right` (beside the bed, level with the riders) and the tailgate areas `TruckBedSeatLeft/Right`. Each scan (300 ms), zombies within 6 tiles that are after a rider (or have no target and are within 2.5 tiles) get the nearest free spot, nearest zombie first. Spots on a side where someone sits cost 1.5 tiles less. Zombies with no free spot are left to vanilla.
- **Walking.** `zombie:pathToLocationF(spot)` every second until it is within 0.45 tiles of its spot, or within 1.2 of it and 1.3 of the rider. Its own chase usually brings it to the rider's wall anyway.
- **Banging.** At the spot: `faceLocationF(rider)`, then one bang after another with a 0.2 s gap. If the marker variable is never seen but the animation ends, the bang is counted at the end. If the BumpType never clears (animation didn't play), nothing is counted after 4 s. Each case is logged once.
- **A bang** is reported with `truckBang` (client → server → all clients; locally in single player). Every game plays `ZombieThumpVehicle` on the truck and lets its own bed riders on that truck roll `R.onTruckBang` (the 30 % speed-scaled chance, then the knock-off on the zombie's side).
- **Multiplayer.** Only the game that runs a zombie drives it: `isRemoteZombie() == false`, or if that's missing the nearest online player (the Bandits rule). Other players' bed riders are known from the `riderLoad` messages (PP_Load.lua; `getVehicleById`), so the driver's game can drive zombies for a rider on another client.
- Above `ZombieGrabSpeed` the zombies are let go (their BumpType is cleared).

Vanilla attacks on the truck (zombies after someone in the cab) still count through their sound, as in 13a. The mod's own bangs are skipped there (BumpType check), so nothing is counted twice.

All of this is untested in game.

### 13d. v0.5.3: PvP, players hitting the truck bed
The user kept the animation-based zombie knock-offs (13c) and asked for PvP:
- a rider can still be shot or hit in melee as usual;
- a melee swing at the bed that doesn't land on a rider gives the same knock-off chance as a zombie bang;
- so does a swing at the bed with nobody targeted.

Bed riders are on-foot players, so vanilla PvP (shots, melee that the game lets land) needs no code. Whether vanilla melee from the ground reaches a rider 0.28 levels up is unknown; if not, those swings become bed hits.

PP_BedHits.lua:
- **The swing.** On the attacker's game, `Events.OnWeaponSwingHitPoint(player, weapon)` fires at the hit moment (vanilla uses it in ISReloadWeaponAction). It's ignored for:
  - ranged weapons (`isRanged`), so fists and melee weapons count;
  - attackers in a vehicle or riding a bed;
  - other floor levels.
- **Does it reach the bed?** Points 0.5, 0.75 and 1.0 × the weapon's reach (`getMaxRange`, clamped 0.6–1.6) in front of the attacker (`getForwardDirection`) are checked against points along the bed: both side areas, both tailgate areas, the middle and halfway to the tailgate. Within 0.75 tiles is a hit. The attacker must be within 2.5 tiles of the bed's middle. The trucks with riders come from `PP.bang.trucksWithRiders()`, which covers local and remote riders.
- **Did the game's own hit land?** After 250 ms: if `Events.OnWeaponHitCharacter` in that window was this attacker hitting a rider of that truck, it was a normal hit and nothing more happens.
- **The server** (`bedHit`) requires:
  - `PVP` on;
  - the attacker outside `NonPvpZone`;
  - the attacker within 5 tiles of the truck.

  It passes the hit on with the attacker's PvP state (`getSafety():isEnabled()`).
- **Each rider's own game** skips a rider in a non-PvP zone, and skips when `SafetySystem` is on and neither player is in PvP mode (the vanilla rule from the server option tooltip). Otherwise it rolls `R.onTruckBang` (speed-scaled chance, lands on the attacker's side).
- **Single player** split-screen: only with `IsoPlayer.getCoopPVP()`, applied locally.
- Not handled: faction PvP settings.

Also new: `PP.vehicleById` in PP_Core.lua. It uses `getVehicleById` (seen only in vanilla server code), or else searches `getCell():getVehicles()`. PP_ZombieBang.lua now uses it too.

### 13e. v0.5.5: harder to knock off, stance matters, own side, bumps throw riders off
The user found knock-offs far too easy. They asked for:
- a lower base chance;
- standing in a moving truck to be easier to knock off, by hits and by bumps;
- standing in a stopped truck to be harder than sitting;
- falling off on the rider's own side, not the zombie's.

- **Base.** `ZombieGrabChanceStopped` (30) is renamed `KnockOffChance`, with default 15. The rename makes existing worlds and servers take the new default instead of their saved 30. The speed scaling (`R.grabChance`) is unchanged: full when stopped, 0 at `ZombieGrabSpeed`.
- **Stance** (`R.knockChance(r)`):

  | How the rider rides | Factor |
  |---|---|
  | Sitting | ×1 |
  | Standing, truck stopped (below 0.5 km/h) | ×0.5 |
  | Standing, truck moving | ×2 |

  It applies to zombie bangs and PvP bed hits (both go through `R.onTruckBang`). The roll is out of 1000, so fractional percentages count.
- **Side.** Every knock-off, crash throw and bump throw calls `R.dismount(p, r.side, ...)`. `R.dismount` already falls back to the other side or the tailgate if that side is blocked.
- **Bumps.** New option `BumpFallOffChance` (default 20). When a standing rider's stumble roll hits, that share of the stumbles throws them off instead of sitting them down. In a crash (speed drop of at least `CrashThreshold`) it's twice that. `ThrownOnCrash` still forces a throw at 30 km/h or more. A throw is a knock-down landing, hurt by speed (`PP.requestLandingHurt`). Seated riders still never stumble.

### 13f. v0.5.6: riders reach their cargo; the added seats have no storage
The user asked that a rider can always open the bed or cargo area they sit in, door open or not. They also noticed that the van cargo seats added storage: every seat part has a container, so 4 extra seat containers showed up in the van's inventory.

- **Access** (new `PP_TrunkAccess.lua`, shared). Vanilla decides access with the container's `test` function from the vehicle script (`Vehicles.ContainerAccess.*`). Vanilla knows nothing of riders:
  - `TruckBedOpen` (Chevalier D6) wants the player on foot in the bed's area;
  - `TruckBed` (Bulldriver) refuses anyone in a vehicle;
  - `TruckBedOpenInside` (vans) lets in only "SeatRear" seats once a vehicle has more than 2 seats. That also cut the **cab** seats of 2-seat vans off from the cargo area as soon as our 4 cargo seats were added. This was an unintended v0.5.0 regression.

  The three functions are wrapped at `OnGameBoot` (Vehicles.lua is in the server folder, which loads after shared). For the `TruckBed` / `TruckBedOpen` part only, the wrapper returns true when the player rides that cargo area (`PP.ridesCargoOf`), or sits in the cab of a van that got cargo seats (vanilla 2-seat van behaviour). Otherwise it calls the original. Who rides: a cargo seat (`PP.isCargoSeat`), a local bed rider (`PP.ride`), or on the server the `riderLoad` reports (`PP.serverRiders`, within 3.5 tiles). `canAccessContainer` true also stops `luautils.walkToContainer` from pathing a bed rider off the bed.
- **No seat storage.** The hidden seat parts (`SeatTruckBed*`, `VanTrunkSeat*`) now use `test = PickupPassengers.SeatNoStorage`. It hides the seat container unless it still holds items from an older version (then the vanilla `Seat` rule applies, so they can be taken out). The client's `hasRoomFor` wrap (PP_Load.lua) refuses any item for those containers. The parts keep their container, because the engine needs it to link the part to the seat.
