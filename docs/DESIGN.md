# Design notes

This records the decisions behind Pickup Passengers and the reasoning, so they can be revisited once in-game testing starts.

## 1. Script overrides instead of file replacement

The Build 41 *Rideable Truckbed* shipped edited copies of the vanilla vehicle files. That breaks every time the game or another mod touches the same vehicle, and its author said the B42 version should "rely more on scripts".

Project Zomboid's script loader merges a re-declared block into the existing one: declaring `vehicle PickUpTruck { ... }` again in `module Base` adds to the vanilla Chevalier D6 instead of replacing it. Vanilla itself uses this merge (a vehicle pulls in `template = PassengerSeat2` and then re-opens `passenger FrontLeft` to set its offsets). So the whole seat feature lives in one script file:

- a template `PickupPassengers_TruckBed` that defines the two seats and four ground areas,
- one line per vanilla pickup: `vehicle PickUpTruck { template = PickupPassengers_TruckBed, }`.

Nothing in the vanilla files is copied or replaced, which is what keeps it compatible with other vehicle mods. Load order still matters: a mod that *replaces* a pickup's whole definition after us would drop our seats, which is why the readme says to load Pickup Passengers after vehicle mods.

All 29 B42 pickup script names were taken from the 42.x vehicle list (`PickUpTruck*` and `PickUpVan*`). Build 41 names that no longer exist in B42 (`PickUpTruckLights`, `PickUpVanLights`) are deliberately not declared, because declaring a vehicle that does not exist would create an empty, broken vehicle entry.

## 2. Seats, not a fake mechanic

Riders are real passengers in real seats (index 2 and 3). This is what gives us, for free and fully synced:

- entering/exiting/seat switching through the vanilla timed actions and network messages,
- riders moving with the truck with no custom position code,
- hitboxes in PvP (a seated character is a normal character),
- vehicle protection (`playerDamageProtection`) applying to them,
- save/load of who sits where.

`showPassenger = true` makes the rider visible in the bed (vanilla hides occupants of normal seats because the cabin model covers them).

### Seat indexing
Vanilla pickups define `FrontLeft` (0) and `FrontRight` (1). Our template appends `TruckBedLeft` (2) and `TruckBedRight` (3). The `switchSeat` entries in the template refer to those indices, which is why a modded crew-cab truck with four cabin seats needs its own numbers (see MODDED_TRUCKS.md). The Lua never hard-codes seat numbers; it reads passenger ids / area names from the script at runtime.

## 3. Standing up and firing

Project Zomboid already supports attacking from a vehicle seat that has **`hasRoof = false`**: aiming stands the character up and the normal on-foot aim/fire animations play; releasing aim sits them back down. KI5's open-top and turret seats work this way, and the B41 Rideable Truckbed relied on the same flag. So the mod does not touch combat at all – it only flags the bed seats roofless.

Known engine quirk (42.20+): with some animation mods the standing rider can snap back to seated when firing. The community mod *"[B42.20+] Vehicle Aim Roof Fix"* patches that animation set and is compatible with this mod.

A "slightly modified standing animation" would require shipping a custom animset. That is possible later, but it is deliberately not part of v0.1: the vanilla standing aim pose already reads correctly in the bed and keeps the mod free of animation assets.

## 4. Bumps and crashes

Goal from the brief: standing should be a *choice with a cost*, not a free upgrade over sitting, without being punishing.

- **Seated riders are never affected.** Sitting is the safe way to travel.
- **Bumps:** above the sandbox *stumble speed* (25 km/h default) a standing rider rolls, every half second, a chance of `0.3% × (km/h over the threshold)`, tripled off-road, capped at 25%. At 40 km/h on a road that is ~4.5% per check, so on average one stumble every ~11 s; at 35 km/h off-road about one every 4 s. Below the threshold: never.
- **Crashes:** the client tracks the truck's speed every frame. A drop of at least the *crash sensitivity* (12 km/h in one frame) is a crash and always knocks a standing rider down. Running over one zombie costs a few km/h and stays under it.
- **Losing footing** = aiming is cancelled (rider drops back down), aiming is suppressed for 1.5 s, a small endurance hit, and a "Lost footing!" halo. Optional sandbox setting: a crash at ≥30 km/h throws the rider out of the bed with fall scrapes.

All of this is per-rider, on the rider's own client, using only their own state. Nothing needs to be sent to the server, which is also why it cannot desync.

## 5. Getting in and out

- **In:** at the tailgate only. Both bed seats use an outside position behind the truck (areas `TruckBedSeatLeft/Right`), so the vanilla path-to-seat logic walks the rider there and the vanilla enter action climbs in. This also means the interact key picks a bed seat when you stand behind the truck, same as it picks the nearest door on a car.
- **Out (stopped):** vanilla Exit = tailgate. Extra radial options hop out over the left or right side (areas `TruckBedExitLeft/Right`). The action calls the engine's `vehicle:exit()` (which handles the seat and the MP message), then moves the rider to the side square if it is free. If it is blocked you simply end up at the tailgate.
- **Out (moving):** vanilla refuses to exit unless `vehicle:isStopped()`. The bail-out variant of our action skips that check up to the sandbox speed limit (40 km/h default) and adds a stagger plus scrapes scaling with speed (about 1.75 damage at 10 km/h, 9 at 30, capped at 15) and an endurance hit above 20 km/h.

## 6. Seat switching rules

Requirement: bed riders may swap sides, but never move into the cabin, and cabin passengers never move into the bed.

Two layers:
1. **Script:** `switchSeat` entries exist only between the two bed seats. The cabin seats keep their vanilla entries (which only link cabin seats). The engine's `canSwitchSeat()` therefore refuses bed↔cabin.
2. **Lua:** `ISSwitchVehicleSeat:isValid()` is wrapped to refuse any switch where one seat is a bed seat and the other is not, in case another mod or UI forces a switch.

## 7. Zombies

Simplicity and robustness were asked for, so v0.1 uses the vanilla rules unchanged: a seat without a door/window offers no barrier, so a zombie adjacent to the bed can attack a rider, like through an open window. That makes the bed meaningfully more exposed than the cabin without any custom code that could conflict with other vehicle mods. If this turns out too harsh in practice, the least invasive tweak is a sandbox damage multiplier applied in `OnPlayerGetDamage` for bed riders; it is not in yet.

## 8. Weight

Not modelled in v0.1. Vanilla B42's vehicle mass handling for passengers needs to be checked in-game before deciding whether bed riders should additionally reduce trunk capacity or affect handling; doing it blind risks desyncing container capacity in multiplayer.

## 9. Things that must be verified in game (v0.1 unknowns)

1. Bed seat **positions** (`position inside` offsets) – riders may float or sink.
2. **Area positions** for the tailgate and the side exits – may need moving in/out.
3. The `switchSeat` animation name (`SwitchSeat`) matches the vanilla passenger template.
4. The vanilla functions wrapped (`ISVehicleMenu.FillMenuOutsideVehicle`, `showRadialMenu`, `onEnter`, `getVehicleToInteractWith`) have the expected names/signatures in 42.23. Every hook is wrapped in `pcall`, so a mismatch logs `[PickupPassengers] ... hook error` instead of breaking the menu.
5. B42 translation files are still read from `Translate/EN/*.txt`; if not, the Lua falls back to built-in English strings.
