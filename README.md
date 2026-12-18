# Pickup Passengers (Project Zomboid, Build 42)

Ride in the back of pickup trucks.

Works on every vanilla pickup (Chevalier D6 and Dash Bulldriver, all 29 variants):
- Climb in at the tailgate and sit **on the bed wall, facing inward**.
- Hold aim to **stand up and shoot**.
- Hop out over either side, or jump out of a moving truck.
- Watch your footing when the driver gets wild, and watch out for zombies when the truck stops.

Spiritual successor to *Rideable Truckbed* (Build 41), rebuilt from scratch for Build 42. **No vanilla files are replaced**, so it stacks cleanly with other vehicle mods.

> **Status: v0.5.0, in testing.** Tested in single player. Multiplayer is not tested yet (see "Multiplayer" below).

---

## Features

| Feature | How it works |
|---|---|
| Climb in | Right-click the truck → **Ride in truck bed (left/right)**, or press the interact key (**E**) right behind the tailgate. You walk to the tailgate and climb onto that side's bed wall. |
| Sit on the wall | Riders sit on top of the bed wall facing the middle of the bed, using the game's own chair animation, and ride along with the truck. |
| Stand and shoot | Hold aim (right mouse or the aim key) and you stand up in the bed; let go and you sit back down. While standing, a click fires instead of shoving (a shove can't reach the ground from up there). |
| Get out | Right-click or V menu → **Hop out** (over the wall you sit on), or press **E**. If that side is blocked you land on the other side or behind the tailgate. |
| Jump out | While moving, the menu offers **Jump out!** (your side) at any speed. Everything grows with speed: stagger or fall, more scrapes, cuts above ~35 km/h, a chance of a deep wound above 60 km/h, extra damage, and from the *fracture speed* (default 50 km/h) a chance of a broken bone. |
| Change sides | Right-click or V → **Move to other side of bed** (when it is free). |
| V menu on the bed | Pressing **V** on the bed opens the riding menu: Hop out / Jump out!, Smash rear window or Crawl into the cabin, Move to other side. |
| Losing footing | Standing in a moving truck above the *stumble speed* gives a small, speed-based chance each second to lose footing (×3 off-road). A crash (sudden speed drop) always knocks a standing rider down. Losing footing sits you down for 2.5 s and costs a little endurance. Optional: hard crashes throw standing riders out. Seated riders are safe. |
| Zombies | While the truck is stopped or slow, zombies next to a rider (sitting or standing) go for them like through an open car window. Each real swing (the zombie's attack animation) can land a scratch, cut or bite on a body part it can reach, with clothing protection and infection as usual, or grab the rider and drag them off onto their back. Grabs are most likely with the truck standing still (30 % per swing by default) and get rarer the faster it goes, down to none at the max speed. |
| Room in the bed / back | Riders count toward the bed's or van cargo area's weight capacity: everything they carry plus a little for their body (sandbox). You can't get on if it would go over (**Not enough room in the truck bed / in the back**), and while riders are aboard the container shows their weight and takes less cargo, like a full trunk. Moving items from your own pockets into the bed is always allowed. |
| Vans | Every drivable 2-seat van (87: the Van family and all step vans) gets **4 cargo seats** in the back. They are normal passenger seats: you get in and out through the rear doors, sit facing forward, and are as safe as any car passenger. Pick them in the game's own seat menu (V → seats, or right-click → Enter). The front cargo seats can move up into the cab. |
| Bed covers | Vanilla 42.23 has no pickup bed cover. If a mod adds one (a part named like cover, cap, shell, topper, canopy or tonneau), a covered bed works like the van: its 2 spots become normal passenger seats, no standing, aiming or zombie grabs, until the cover is removed. |
| Rear window | From the bed or the cabin: **Smash rear window** (the game's own smash action). Once it is smashed or removed, riders can **Crawl into the cabin** (a free seat) and people in the cabin can **Crawl into the truck bed** from the V menu, about 4 s, also while moving. Picking a cabin seat in the game's own menus while on the bed does the same, or (window intact, truck stopped) climbs off and walks to the door. |
| Modded trucks | Any pickup can get bed spots with a few script lines. See [docs/MODDED_TRUCKS.md](docs/MODDED_TRUCKS.md). |

### How it works (short)

Build 42 vehicle seats always face forward and passengers can never stand or fire. So a bed rider is not a vehicle passenger: they stay a normal on-foot player, and the mod keeps them on the truck bed every frame. The truck's bed seats in the vehicle scripts only give the spots and the climb-in areas. Details: [docs/DESIGN.md](docs/DESIGN.md) section 11.

### Multiplayer

Not tested yet. Known risks:
- **Speed anti-cheat.** The server sees an on-foot player moving at truck speed. If riders get kicked, set `AntiCheatSpeed` in the server settings to log only.
- **Jitter.** Other players may see riders lag behind a fast truck.

Scrapes and endurance loss are applied by the server, which owns health in Build 42.

### Sandbox options (page "Pickup Passengers")

| Option | Default | Meaning |
|---|---|---|
| Standing riders can lose footing | on | Enables the stumble system |
| Stumble speed (km/h) | 25 | Standing is always safe below this |
| Crash sensitivity (km/h lost per frame) | 12 | Speed drop that counts as a crash. One zombie hit stays below it |
| Hard crashes throw standing riders out | off | Crash at ≥30 km/h while standing ejects the rider |
| Fracture speed when jumping out (km/h) | 50 | From this speed a jump can break a bone (20 % plus 2 % per km/h above) |
| Zombies can attack riders | on | Scratches, cuts and bites from a zombie right next to a rider |
| Zombies can drag riders off | on | A zombie right next to a rider can pull them off the truck |
| Max truck speed for zombie attacks and grabs (km/h) | 8 | Both only happen at this speed or slower |
| Zombie grab chance when stopped (% per attack) | 30 | Chance that a zombie's swing grabs the rider and drags them off, with the truck standing still. It drops steadily with speed, to 0 at the max speed above |
| Room a rider takes up (weight) | 5 | Added to what a rider carries when counting them against the bed or van cargo capacity |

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
    scripts/vehicles/PickupPassengers_Vehicles.txt   <- truck bed spots (seat template) for the 29 pickups
    scripts/vehicles/PickupPassengers_Vans.txt       <- 4 cargo seats for the 87 two-seat vans
    AnimSets/player/idle/PP_BedWallSit.xml            <- sitting on the bed wall (game's chair animation)
    sandbox-options.txt
    lua/shared/PickupPassengers/PP_Core.lua          <- seat detection, options, text, rider effects
    lua/shared/PickupPassengers/PP_Vehicles.lua      <- truck and van self-check, seat part hooks
    lua/client/PickupPassengers/PP_BedRide.lua       <- riding ON the bed: sit, stand to shoot, hop off, stumbles, zombie grabs
    lua/client/PickupPassengers/PP_Menu.lua          <- climb-in menu options, interact key, guards
    lua/client/PickupPassengers/PP_Load.lua          <- riders count toward bed / van cargo weight
    lua/client/PickupPassengers/PP_RearWindow.lua    <- smash the rear window, crawl between bed and cabin
    lua/client/PickupPassengers/PP_ExitTruckBed.lua  <- (older seat-based riding, kept as a fallback)
    lua/client/PickupPassengers/PP_Standing.lua      <- (older seat-based riding, kept as a fallback)
    lua/server/PickupPassengers/PP_Server.lua        <- applies injuries in multiplayer, shares rider weights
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
