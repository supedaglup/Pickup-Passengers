# Pickup Passengers (Project Zomboid, Build 42)

Ride in the back of pickup trucks.

Adds two **truck bed seats** to every vanilla pickup (Chevalier D6 and Dash Bulldriver, all 29 variants). Riders climb in at the tailgate, sit in the bed, can stand up to shoot, hop out over either side, and can lose their footing if the driver gets wild.

Spiritual successor to *Rideable Truckbed* (Build 41). Rebuilt from scratch for Build 42: **no vanilla files are replaced** – the mod only adds seats through script overrides, so it stacks cleanly with other vehicle mods.

> **Status: v0.3.0 – in testing.** The first in-game test (v0.2.0) showed the bed seats must be added in the vehicle script files, so v0.3.0 is back to re-declaring each pickup, with a self-check in the console. Seat positions come from Rideable Truckbed's tuned values. See [docs/TESTING.md](docs/TESTING.md) and [docs/DESIGN.md](docs/DESIGN.md) section 9.

---

## Features

| Feature | How it works |
|---|---|
| Two bed seats | Added after the cabin seats (`TruckBedLeft`, `TruckBedRight`), each with a hidden seat part. Cabin seats are untouched. |
| Climb in | Right-click the truck → **Ride in truck bed (left/right)**, or open the vehicle radial menu (default **V**) near the truck. The rider walks to the tailgate and climbs in using the game's normal enter flow. Standing right behind the tailgate and pressing the interact key also climbs in. |
| Sit / stand / shoot | Riders are visible, sitting in the bed. Aim (right-click / aim key) and the rider stands up and can fire, exactly like on foot. Release aim and they sit back down. |
| Get out | Vanilla **Exit** climbs out over the tailgate. Radial menu adds **Hop out (left side)** / **Hop out (right side)**. If the side square is blocked you land at the tailgate instead. |
| Bail out | While moving, the radial menu offers **Jump out!** (left/right) up to a sandbox speed limit. The rider staggers (falls above 20 km/h) and gets 0–3 scrapes depending on speed. |
| Seat switching | Bed riders can **Move to other side of bed**. Bed ↔ cabin switching is blocked in both directions (script + Lua guard). |
| Losing footing | A rider standing in a moving bed above the *stumble speed* has a small, speed-based chance every half second to lose footing (×3 off-road). A crash (sudden speed drop) always knocks them down. Losing footing cancels aiming for 1.5 s and drains a little endurance. Optional: hard crashes throw standing riders out. Seated riders are never affected. |
| Zombies | Vanilla rules: a bed seat has no door or window, so a zombie that reaches the side of the bed can grab a rider, like an open window. The truck's `playerDamageProtection` still applies. |
| PvP | Riders are real seated characters with `showPassenger`, so they keep their hitboxes. Damage follows the vanilla rules for vehicle occupants. |
| Multiplayer | Entering, exiting and seat switching all go through the game's own vehicle actions, so sync is handled by the engine. The stumble system runs on the rider's own client; scrapes and endurance loss are applied by the server, which owns health in B42. |
| Modded trucks | Any pickup can get bed seats with a few script lines. See [docs/MODDED_TRUCKS.md](docs/MODDED_TRUCKS.md). Vehicles without bed seats are simply ignored. |

### Sandbox options (page "Pickup Passengers")

| Option | Default | Meaning |
|---|---|---|
| Allow jumping out of a moving truck | on | Enables the **Jump out!** options |
| Max speed to jump out (km/h) | 40 | Above this, jumping out is not offered |
| Standing riders can lose footing | on | Enables the stumble system |
| Stumble speed (km/h) | 25 | Standing is always safe below this |
| Crash sensitivity (km/h lost per frame) | 12 | Speed drop that counts as a crash. One zombie hit stays below it |
| Hard crashes throw standing riders out | off | Crash at ≥30 km/h while standing ejects the rider |

---

## Installing for testing (no command line needed)

**Single player / local test**

1. Download this repository as a ZIP (green **Code** button → **Download ZIP**) and unzip it.
2. Open `Contents\mods\` inside the unzipped folder. You will see a folder called `PickupPassengers`.
3. Copy that `PickupPassengers` folder into `C:\Users\<you>\Zomboid\mods\` (create `mods` if it does not exist).
4. Start the game → **Mods** → enable **Pickup Passengers**.
5. In game, find a Chevalier D6 or Dash Bulldriver (or spawn one with debug mode / admin) and right-click it.

**Dedicated server**

- Easiest: publish to the Steam Workshop (the `workshop.txt` and `preview.png` in this repo are already set up for the in-game Workshop uploader: *Main menu → Workshop → Create/Update item*, pick this repo's folder), then add the Workshop ID and Mod ID `PickupPassengers` to the server's settings as usual.
- Without Workshop: copy the `PickupPassengers` folder into the server's `Zomboid\mods\` folder **and** into every player's `Zomboid\mods\` folder, then add `PickupPassengers` to the server's `Mods=` line.

The mod should load **after** any mod that changes the pickup trucks' scripts. The console line `[PickupPassengers] truck check (world init): 29 of 29 pickups have bed seats` confirms it worked; a `PROBLEM:` line names any truck that lost its bed seats or its vanilla parts.

---

## Repository layout

```
Contents/mods/PickupPassengers/common/               <- required by B42 (only a note, uniquely named so it overrides nothing)
Contents/mods/PickupPassengers/42/
  mod.info
  poster.png
  media/
    scripts/vehicles/PickupPassengers_Vehicles.txt   <- the truck bed seat template
    sandbox-options.txt
    lua/shared/PickupPassengers/PP_Core.lua          <- seat detection, options, text, rider effects
    lua/shared/PickupPassengers/PP_Vehicles.lua      <- truck self-check, seat part hooks
    lua/client/PickupPassengers/PP_Menu.lua          <- right-click + radial menu, interact key, guards
    lua/client/PickupPassengers/PP_ExitTruckBed.lua  <- side hop-out / bail-out action
    lua/client/PickupPassengers/PP_Standing.lua      <- stumble / crash system
    lua/server/PickupPassengers/PP_Server.lua        <- applies scrapes / endurance loss in multiplayer
    lua/shared/Translate/EN/*.json                    <- English strings
    ui/pickuppassengers/*.png                         <- menu icons
docs/
  DESIGN.md          <- why things are built the way they are
  MODDED_TRUCKS.md   <- adding bed seats to other mods' pickups
  TESTING.md         <- in-game test checklist
workshop.txt, preview.png                             <- Steam Workshop metadata
```

## Credits

- Idea and original Build 41 implementation: *Rideable Truckbed* by Cooki / Ana, inspired by *Small Changes* by batple.
- Build 42 rewrite: supedaglup (with Claude).
