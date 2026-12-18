# Adding bed seats to a modded pickup

Pickup Passengers never assumes seat numbers or vehicle names. Any vehicle whose script contains passengers that follow its naming conventions gets the full feature set (menus, side hop-out, stumble system). Vehicles without them are ignored, so nothing breaks for trucks that are not set up.

## The conventions

| Thing | Rule |
|---|---|
| Bed seat | passenger id starts with `TruckBed` (e.g. `TruckBedLeft`) **or** its outside area name starts with `TruckBedSeat` |
| Seat part | a part whose `container { seat = <passenger id>, }` names the bed seat, with an item installed. Without it the game says the seat is uninstalled. |
| Side exits | areas named `TruckBedExitLeft` and `TruckBedExitRight` (optional: if missing, only the tailgate exit is offered) |
| Standing/shooting | `hasRoof = false` on the passenger |
| Visible rider | `showPassenger = true` on the passenger |
| Swap sides | `switchSeat <other passenger id>` entries between the bed seats only |

The template `PickupPassengers_TruckBed` already does all of this.

**It must be done in a script file**, not from Lua. The game only links seat parts to seats (and scales positions, and completes seat item names) while it loads the script files; seats added later from Lua with `VehicleScript:Load` show up as "uninstalled". See docs/DESIGN.md section 1.

## Quickest way: reuse the template

Create a small patch mod whose `mod.info` has `require=\PickupPassengers` (so it loads after Pickup Passengers and the truck mod), with a file `media/scripts/vehicles/MyPatch_PickupPassengers.txt`:

```
module Base
{
	vehicle SomeModTruck
	{
		template = PickupPassengers_TruckBed,
		seats = 4,
	}
}
```

- Replace `SomeModTruck` with the vehicle's script name. If the vehicle lives in another module (`MyModule.MyTruck`), use `module MyModule` and add `imports { Base }` inside it so the template can be found.
- `seats` = the truck's cabin seats + 2.
- This works whatever the number of cabin seats: seat switching uses passenger names, not numbers.

Re-opening a vehicle like this is the same method the mod uses on the vanilla pickups, so if the vanilla ones work, this does too.

## Different bed size: your own template

If the riders float, sink or sit in the wrong place, copy the whole `template vehicle PickupPassengers_TruckBed { ... }` block from `media/scripts/vehicles/PickupPassengers_Vehicles.txt` into your patch file, rename it (e.g. `MyPatch_LongBed`), use that name in `template = ...`, and change only the numbers:

- `position inside` – where the rider sits,
- `position outside` and areas `TruckBedSeatLeft/Right` – where they stand to climb in (behind the tailgate),
- areas `TruckBedExitLeft/Right` – where they land when hopping out over a side.

Keep the passenger ids, area names, seat parts and `switchSeat` entries as they are.

Coordinates: x = left(+)/right(-), y = up(+)/down(-), z = front(+)/back(-), in the same units as the truck's own passenger offsets. Copy the cabin seats' `position outside` y value for the ground height and look at the rear wheel's z offset to find where the bed is. The game's debug **Vehicle Editor** shows and moves passenger positions live.

## Trucks that already have bed seats (e.g. KI5)

Some vehicle mods ship their own open bed seats. Their passenger ids do not start with `TruckBed`, so Pickup Passengers leaves them alone and the mod's own behaviour applies. If you want our menus and stumble system on them, a patch does not need to rename anything – just add the `TruckBedExit*` areas and give the existing passengers an outside area whose name starts with `TruckBedSeat`. The Lua detects bed seats by either the id or the area prefix.

## Checking it worked

In debug mode, stand next to the truck and type `PickupPassengers.diag()` in the debug Lua console. `console.txt` then lists every seat; the bed seats must show `installed=true` and a `part=SeatTruckBed...`. In game, right-click the truck: the **Ride in truck bed** options appear only when the Lua found bed seats. Menu problems are logged as `[PickupPassengers] ... hook error`.
