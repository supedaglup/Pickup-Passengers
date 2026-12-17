# Adding bed seats to a modded pickup

Pickup Passengers never assumes seat numbers or vehicle names. Any vehicle whose script contains passengers that follow its naming conventions gets the full feature set (menus, side hop-out, stumble system). Vehicles without them are ignored, so nothing breaks for trucks that are not set up.

## The conventions

| Thing | Rule |
|---|---|
| Bed seat | passenger id starts with `TruckBed` (e.g. `TruckBedLeft`) **or** its outside area name starts with `TruckBedSeat` |
| Side exits | areas named `TruckBedExitLeft` and `TruckBedExitRight` (optional: if missing, only the tailgate exit is offered) |
| Standing/shooting | `hasRoof = false` on the passenger |
| Visible rider | `showPassenger = true` on the passenger |
| Swap sides | `switchSeat <index>` entries between the bed seats only |

## Quickest way: reuse the template

If the modded pickup has **two cabin seats** (so the bed seats become index 2 and 3), you can reuse our template and only correct the offsets. Create a small patch mod (or a file inside your own mod) with:

```
module Base
{
	vehicle SomeModTruck
	{
		template = PickupPassengers_TruckBed,

		passenger TruckBedLeft
		{
			position inside  { offset = 0.23 -0.12 -0.65, }
			position outside { offset = 0.23 -0.47 -1.60, area = TruckBedSeatLeft, }
		}
		passenger TruckBedRight
		{
			position inside  { offset = -0.23 -0.12 -0.65, }
			position outside { offset = -0.23 -0.47 -1.60, area = TruckBedSeatRight, }
		}

		area TruckBedSeatLeft  { xywh = 0.23 -1.60 0.4725 0.4725, }
		area TruckBedSeatRight { xywh = -0.23 -1.60 0.4725 0.4725, }
		area TruckBedExitLeft  { xywh = 0.95 -0.65 0.4725 0.4725, }
		area TruckBedExitRight { xywh = -0.95 -0.65 0.4725 0.4725, }
	}
}
```

Put the file under `media/scripts/vehicles/` in a mod that loads **after** both the truck mod and Pickup Passengers (the template must already exist). Replace `SomeModTruck` with the vehicle's script name without the module prefix (so `Base.MyTruck` becomes `MyTruck`; if the mod uses its own module, change `module Base` to that module name).

Coordinates: x = left(+)/right(-), y = up(+)/down(-), z = front(+)/back(-), in the same units as the truck's own passenger offsets. Copy the cabin seats' `position outside` y value for the ground height and look at the rear wheel's z offset to find where the bed is.

## Crew cabs (4 cabin seats)

The bed seats then become index 4 and 5, so write the passengers out in full instead of using the template, with `switchSeat 5` on `TruckBedLeft` and `switchSeat 4` on `TruckBedRight`:

```
		passenger TruckBedLeft
		{
			hasRoof = false,
			showPassenger = true,
			position inside  { offset = 0.23 -0.12 -0.90, rotate = 0 0 0, }
			position outside { offset = 0.23 -0.47 -1.90, rotate = 0 0 0, area = TruckBedSeatLeft, }
			switchSeat 5 { anim = SwitchSeat, rate = 1.5, sound = VehicleSwitchSeat, }
		}
		passenger TruckBedRight
		{
			hasRoof = false,
			showPassenger = true,
			position inside  { offset = -0.23 -0.12 -0.90, rotate = 0 0 0, }
			position outside { offset = -0.23 -0.47 -1.90, rotate = 0 0 0, area = TruckBedSeatRight, }
			switchSeat 4 { anim = SwitchSeat, rate = 1.5, sound = VehicleSwitchSeat, }
		}
```
plus the four `area` blocks as above.

## Trucks that already have bed seats (e.g. KI5)

Some vehicle mods ship their own open bed seats. Their passenger ids do not start with `TruckBed`, so Pickup Passengers leaves them alone and the mod's own behaviour applies. If you want our menus and stumble system on them, a patch can rename nothing – just add the `TruckBedExit*` areas and give the existing passengers an outside area whose name starts with `TruckBedSeat`. The Lua detects bed seats by either the id or the area prefix.

## Checking it worked

In game, with debug mode on, right-click the truck → the **Ride in truck bed** options appear only when the Lua found bed seats. The console log line `[PickupPassengers] core loaded` confirms the Lua is active; menu problems are logged as `[PickupPassengers] ... hook error`.
