# Adding bed seats to a modded pickup

Pickup Passengers never assumes seat numbers or vehicle names. Any vehicle whose script contains passengers that follow its naming conventions gets the full feature set (menus, side hop-out, stumble system). Vehicles without them are ignored, so nothing breaks for trucks that are not set up.

## The conventions

| Thing | Rule |
|---|---|
| Bed seat | passenger id starts with `TruckBed` (e.g. `TruckBedLeft`) **or** its outside area name starts with `TruckBedSeat` |
| Seat part | a part whose `container { seat = <passenger id>, }` names the bed seat, with an item installed. Without it the game says the seat is removed. |
| Side exits | areas named `TruckBedExitLeft` and `TruckBedExitRight` (optional: if missing, only the tailgate exit is offered) |
| Standing/shooting | `hasRoof = false` on the passenger |
| Visible rider | `showPassenger = true` on the passenger |
| Swap sides | `switchSeat <other passenger id>` entries between the bed seats only |

The template `PickupPassengers_TruckBed` already does all of this.

## Quickest way: one line of Lua

If the truck's bed is about the size of a vanilla pickup bed, add it to the list. Create a small patch mod (or a file in your own mod) at `media/lua/shared/MyPatch_PickupPassengers.lua`:

```lua
if PickupPassengers and PickupPassengers.addTruck then
    PickupPassengers.addTruck("Base.SomeModTruck")
    PickupPassengers.addTruck("SomeModule.OtherTruck")
end
```

The patch mod must load after Pickup Passengers (add `require=\PickupPassengers` to its `mod.info`). Use the vehicle's full script name, `Module.Name`.

This works whatever the number of cabin seats: seat switching uses passenger names, not numbers, so a crew cab needs nothing special.

## Different bed size: your own template

If the riders float, sink or sit in the wrong place, make a copy of the template with your own offsets, give it a new name, and pass that name:

```lua
PickupPassengers.addTruck("Base.SomeLongBedTruck", "MyPatch_LongBed")
```

Copy the whole `template vehicle PickupPassengers_TruckBed { ... }` block from `media/scripts/vehicles/PickupPassengers_Vehicles.txt` into a script file in your patch (for example `media/scripts/vehicles/MyPatch_LongBed.txt`, inside `module Base { ... }`), rename it to `MyPatch_LongBed`, and change only the numbers:

- `position inside` – where the rider sits,
- `position outside` and areas `TruckBedSeatLeft/Right` – where they stand to climb in (behind the tailgate),
- areas `TruckBedExitLeft/Right` – where they land when hopping out over a side.

Keep the passenger ids, area names, seat parts and `switchSeat` entries as they are.

Coordinates: x = left(+)/right(-), y = up(+)/down(-), z = front(+)/back(-), in the same units as the truck's own passenger offsets. Copy the cabin seats' `position outside` y value for the ground height and look at the rear wheel's z offset to find where the bed is. The game's debug **Vehicle Editor** shows and moves passenger positions live.

## Trucks that already have bed seats (e.g. KI5)

Some vehicle mods ship their own open bed seats. Their passenger ids do not start with `TruckBed`, so Pickup Passengers leaves them alone and the mod's own behaviour applies. If you want our menus and stumble system on them, a patch does not need to rename anything – just add the `TruckBedExit*` areas and give the existing passengers an outside area whose name starts with `TruckBedSeat`. The Lua detects bed seats by either the id or the area prefix.

## Checking it worked

The console log (`C:\Users\<you>\Zomboid\console.txt`) shows a line like `[PickupPassengers] bed seats (world init): 30 added, 0 already had them, 0 not found`. A truck name that is misspelled or whose mod is not enabled is listed after `vehicles not found`. In game, right-click the truck: the **Ride in truck bed** options appear only when the Lua found bed seats. Menu problems are logged as `[PickupPassengers] ... hook error`.
