# Pickup Passengers (Project Zomboid, Build 42)

Ride in the back of pickup trucks.

Steam Workshop: https://steamcommunity.com/sharedfiles/filedetails/?id=3858523868 (Workshop ID 3858523868, Mod ID PickupPassengers)

Works on every vanilla pickup (all 29 variants):
- **Chevalier D6** (open bed): climb in at the tailgate and sit **on the bed wall, facing inward**.
- Hold aim to **stand up and shoot**.
- Hop out over either side, or jump out of a moving truck.
- Watch your footing when the driver gets wild, and watch out when zombies bang on the stopped truck.
- **Dash Bulldriver** (bed cap): 2 protected passenger seats under the cap, through the rear hatch.
- **Vans**: 4 passenger seats in the back.

Spiritual successor to *Rideable Truckbed* (Build 41), rebuilt from scratch for Build 42. **No vanilla files are replaced**, so it stacks cleanly with other vehicle mods.

> **Status: v0.5.6, in testing.** Tested in single player. Multiplayer is not tested yet (see "Multiplayer" below).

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
| Losing footing | Standing in a moving truck above the *stumble speed* gives a small, speed-based chance each second to lose footing (×3 off-road). A crash (sudden speed drop) always knocks a standing rider down. Losing footing usually sits you down for 2.5 s and costs a little endurance, but 1 time in 5 (sandbox) a bump throws you off the truck, twice as often in a crash. You land on the side you sat on, hurt by the speed. Optional: hard crashes always throw standing riders out. Seated riders are safe from bumps. |
| Zombies | Riders up on the bed are never attacked directly. Zombies attack the **truck** instead: a zombie that comes for a bed rider walks up to the bed right next to them (or behind the tailgate) and bangs on the truck with the game's own door-bang animation, also when nobody is in the cab. Zombies after someone in the cab bang on it the vanilla way, which counts too. Each bang on a stopped or slow truck can knock every bed rider off (15 % per hit for a sitting rider with the truck stopped, falling with speed to none at the max speed). Standing makes it half as likely while the truck stands still and twice as likely while it moves. You land **on your back** beside the truck, on the side you sat on, where zombies attack you as usual. |
| PvP | Bed riders are normal players for PvP: they can be shot, and a melee hit the game lets land on them does normal damage. A player on the ground swinging a melee weapon (or fists) at the bed of a truck with riders, without hitting a rider, hits the truck bed: every rider on it gets the same knock-off chance as from a zombie bang, and falls off on their own side. Only where PvP is allowed: the server's PvP option, the PvP safety rules (at least one of the two players in PvP mode) and non-PvP zones, as in vanilla. |
| Room in the bed / back | Riders count toward the bed's or van cargo area's weight capacity: everything they carry plus a little for their body (sandbox). You can't get on if it would go over (**Not enough room in the truck bed / in the back**), and while riders are aboard the container shows their weight and takes less cargo, like a full trunk. Moving items from your own pockets into the bed is always allowed. |
| Reaching the cargo | Riders can always open the bed or cargo area they ride in, whatever the tailgate, hatch or rear doors are doing: you sit right next to it. The hidden seats behind the added seats have no storage of their own, so they never add room to a van or truck. |
| Vans | Every drivable 2-seat van (87: the Van family and all step vans) gets **4 cargo seats** in the back. They are normal passenger seats: you get in and out through the rear doors, sit facing forward, and are as safe as any car passenger. Pick them in the game's own seat menu (V → seats, or right-click → Enter). The front cargo seats can move up into the cab. |
| Dash Bulldriver (bed cap) | The Bulldriver's cap is part of the truck and can't be removed. Its 2 bed spots are normal passenger seats like the van ones: open the rear hatch and climb in, sit facing forward under the cap, safe like any car passenger. No standing, aiming, wall riding or knock-offs. They take room in its cargo area. Modded removable covers (a part named like cover, cap, shell, topper, canopy or tonneau) work the same way while installed. |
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
| Zombies banging on the truck can knock riders off | on | Each bang on the stopped or slow truck can knock bed riders off |
| Max truck speed for zombie knock-offs (km/h) | 8 | Knock-offs only happen at this speed or slower |
| Knock-off chance when stopped (percent per hit) | 15 | Chance per zombie bang or player hit that a sitting rider is knocked off, with the truck standing still. Drops with speed to 0 at the max speed above. Standing: half while stopped, double while moving |
| Bumps can throw standing riders off (percent of stumbles) | 20 | When a standing rider loses footing on a bump, chance to be thrown off the truck instead; double in a crash |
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

- Easiest: subscribe on the Steam Workshop and add Workshop ID `3858523868` and Mod ID `PickupPassengers` to the server's settings as usual.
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
    AnimSets/zombie/bumped/PP_TruckBang.xml           <- zombie banging on the truck (game's door-bang animation)
    sandbox-options.txt
    lua/shared/PickupPassengers/PP_Core.lua          <- seat detection, options, text, rider effects
    lua/shared/PickupPassengers/PP_Vehicles.lua      <- truck and van self-check, seat part hooks
    lua/client/PickupPassengers/PP_BedRide.lua       <- riding ON the bed: sit, stand to shoot, hop off, stumbles, zombie knock-offs
    lua/client/PickupPassengers/PP_ZombieBang.lua    <- zombies walk up to the bed and bang on the truck
    lua/client/PickupPassengers/PP_BedHits.lua       <- PvP: melee swings at the truck bed can knock riders off
    lua/client/PickupPassengers/PP_Menu.lua          <- climb-in menu options, interact key, guards
    lua/client/PickupPassengers/PP_Load.lua          <- riders count toward bed / van cargo weight
    lua/shared/PickupPassengers/PP_TrunkAccess.lua   <- riders can open the cargo they sit in; seats have no storage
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
