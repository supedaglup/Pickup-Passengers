--[[
	Pickup Passengers - truck checks and seat part hooks
	------------------------------------------------------
	The bed seats are added by the script file
	scripts/vehicles/PickupPassengers_Vehicles.txt, which re-opens each pickup
	with "template = PickupPassengers_TruckBed".

	This file:
	  * checks, on every start, that this really ADDED seats to the vanilla
	    trucks instead of replacing them (a replaced truck would have no
	    wheels), and writes the result to console.txt,
	  * provides the seat part hooks named in the script (create / init), which
	    give the hidden bed seat parts their car seat item.

	Why not add the seats from Lua with VehicleScript:Load (v0.2.0)? The game
	only finishes a vehicle - links seat parts to seats, adds the mechanic
	number to item names, scales positions - while it loads the script files.
	Seats added later were reported as "uninstalled" (seat parts with
	seatNum = -1). See docs/DESIGN.md.
]]

require "PickupPassengers/PP_Core"

local PP = PickupPassengers

-- The 29 drivable pickups in 42.23 (checked against media/scripts/generated/
-- vehicles). Must match the vehicle list in PickupPassengers_Vehicles.txt.
PP.VANILLA_TRUCKS = {
	-- Chevalier D6
	"Base.PickUpTruck",
	"Base.PickUpTruck_Camo",
	"Base.PickUpTruckMccoy",
	"Base.PickUpTruckJPLandscaping",
	"Base.PickUpTruckLightsRanger",
	"Base.PickUpTruckLightsFire",
	"Base.PickUpTruckLightsFossoil",
	"Base.PickUpTruckLightsAirport",
	"Base.PickUpTruckLightsAirportSecurity",
	-- Dash Bulldriver
	"Base.PickUpVan",
	"Base.PickUpVan_Camo",
	"Base.PickUpVanMccoy",
	"Base.PickUpVanBrickingIt",
	"Base.PickUpVanBuilder",
	"Base.PickUpVanCallowayLandscaping",
	"Base.PickUpVanHeltonMetalWorking",
	"Base.PickUpVanKimbleKonstruction",
	"Base.PickUpVanMarchRidgeConstruction",
	"Base.PickUpVanMetalworker",
	"Base.PickUpVanYingsWood",
	"Base.PickUpVanWeldingbyCamille",
	"Base.PickUpVanLightsCarpenter",
	"Base.PickUpVanLightsFire",
	"Base.PickUpVanLightsFossoil",
	"Base.PickUpVanLightsKentuckyLumber",
	"Base.PickUpVanLightsPolice",
	"Base.PickUpVanLightsRanger",
	"Base.PickUpVanLightsStatePolice",
	"Base.PickUpVanLightsLouisvilleCounty",
}

local function getManager()
	if getScriptManager then return getScriptManager() end
	if ScriptManager and ScriptManager.instance then return ScriptManager.instance end
	return nil
end

local function scriptHasPassenger(script, id)
	local count = PP.try(script, "getPassengerCount") or 0
	for i = 0, count - 1 do
		local p = PP.try(script, "getPassenger", i)
		if p and PP.try(p, "getId") == id then return true end
	end
	return false
end

-- Checks every truck and logs one summary line, plus details if anything is off.
function PP.checkTrucks(when)
	local manager = getManager()
	if not manager then return end
	local ok, noSeats, replaced, missing = 0, {}, {}, {}
	for _, fullName in ipairs(PP.VANILLA_TRUCKS) do
		local script = PP.try(manager, "getVehicle", fullName)
		if not script then
			table.insert(missing, fullName)
		else
			local wheels = PP.try(script, "getWheelCount") or 0
			local cabin = scriptHasPassenger(script, "FrontLeft")
			local bed = scriptHasPassenger(script, "TruckBedLeft")
			if wheels == 0 or not cabin then
				table.insert(replaced, fullName)
			elseif not bed then
				table.insert(noSeats, fullName)
			else
				ok = ok + 1
			end
		end
	end
	PP._cache = {}
	PP.log(string.format("truck check (%s): %d of %d pickups have bed seats", tostring(when), ok, #PP.VANILLA_TRUCKS))
	if #replaced > 0 then
		PP.log("PROBLEM: these trucks lost their vanilla parts (re-declaring REPLACED them): " .. table.concat(replaced, ", "))
	end
	if #noSeats > 0 then
		PP.log("PROBLEM: no bed seats on: " .. table.concat(noSeats, ", "))
	end
	if #missing > 0 then
		PP.log("not found: " .. table.concat(missing, ", "))
	end
end

---------------------------------------------------------------------------
-- Seat part hooks (named in the vehicle script:
--   create = PickupPassengers.CreateBedSeat, init = PickupPassengers.InitBedSeat)
---------------------------------------------------------------------------
-- New trucks get their seat item from "create". Trucks that were already in a
-- save before the mod was added never run "create", so the init hook (run when
-- a vehicle is loaded) gives them the item. Only the server / single player
-- creates items; a multiplayer client receives them from the server.

local function itemExists(fullType)
	local manager = getManager()
	return manager ~= nil and PP.try(manager, "FindItem", fullType) ~= nil
end

-- Car seat item matching the vehicle's mechanic type (NormalCarSeat1/2/3).
function PP.seatItemFor(script)
	local mechanicType = PP.try(script, "getMechanicType")
	local candidates = {}
	if mechanicType then table.insert(candidates, "Base.NormalCarSeat" .. tostring(mechanicType)) end
	table.insert(candidates, "Base.NormalCarSeat2")
	table.insert(candidates, "Base.NormalCarSeat1")
	for _, name in ipairs(candidates) do
		if itemExists(name) then return name end
	end
	return "Base.NormalCarSeat2"
end

local function ensureSeatItem(vehicle, part)
	if not vehicle or not part then return end
	if isClient and isClient() then return end
	if part:getInventoryItem() then return end

	-- First the vanilla way (random condition, like every other seat)
	pcall(VehicleUtils.createPartInventoryItem, part)

	-- Fallback: create the right seat item directly
	if not part:getInventoryItem() then
		local ok, err = pcall(function()
			local item = instanceItem(PP.seatItemFor(vehicle:getScript()))
			if item then part:setInventoryItem(item) end
		end)
		if not ok then PP.log("seat item error: " .. tostring(err)) end
	end

	if part:getInventoryItem() then
		if isServer and isServer() then
			pcall(vehicle.transmitPartItem, vehicle, part)
		end
	else
		PP.log("could not give a seat item to " .. tostring(part:getId()))
	end
end

function PP.CreateBedSeat(vehicle, part) ensureSeatItem(vehicle, part) end
function PP.InitBedSeat(vehicle, part) ensureSeatItem(vehicle, part) end

---------------------------------------------------------------------------
-- The 87 drivable 2-seat vans that get 4 cargo seats (42.23). Must match
-- the vehicle list in PickupPassengers_Vans.txt.
PP.VANILLA_VANS = {
	"Base.Van",
	"Base.VanAmbulance",
	"Base.VanBeckmans",
	"Base.VanBrewsterHarbin",
	"Base.VanBuilder",
	"Base.VanCarpenter",
	"Base.VanCoastToCoast",
	"Base.VanDeerValley",
	"Base.VanFossoil",
	"Base.VanGardenGods",
	"Base.VanGardener",
	"Base.VanGreenes",
	"Base.VanJohnMcCoy",
	"Base.VanJonesFabrication",
	"Base.VanKerrHomes",
	"Base.VanKnobCreekGas",
	"Base.VanKnoxCom",
	"Base.VanKorshunovs",
	"Base.VanLouisvilleLandscaping",
	"Base.VanMail",
	"Base.VanMccoy",
	"Base.VanMechanic",
	"Base.VanMeltingPointMetal",
	"Base.VanMetalheads",
	"Base.VanMetalworker",
	"Base.VanMicheles",
	"Base.VanMobileMechanics",
	"Base.VanMooreMechanics",
	"Base.VanOldMill",
	"Base.VanOvoFarm",
	"Base.VanPennSHam",
	"Base.VanPlattAuto",
	"Base.VanPluggedInElectrics",
	"Base.VanRadio",
	"Base.VanRadio_3N",
	"Base.VanRiversideFabrication",
	"Base.VanRosewoodworking",
	"Base.VanSchwabSheetMetal",
	"Base.VanSpiffo",
	"Base.VanTreyBaines",
	"Base.VanUncloggers",
	"Base.VanUtility",
	"Base.VanWPCarpentry",
	"Base.Van_Blacksmith",
	"Base.Van_BugWipers",
	"Base.Van_Charlemange_Beer",
	"Base.Van_CraftSupplies",
	"Base.Van_Glass",
	"Base.Van_HeritageTailors",
	"Base.Van_KnoxDisti",
	"Base.Van_Leather",
	"Base.Van_LectroMax",
	"Base.Van_Locksmith",
	"Base.Van_Masonry",
	"Base.Van_MassGenFac",
	"Base.Van_Perfick_Potato",
	"Base.Van_Transit",
	"Base.Van_VoltMojo",
	"Base.StepVan",
	"Base.StepVanAirportCatering",
	"Base.StepVanMail",
	"Base.StepVan_Blacksmith",
	"Base.StepVan_Butchers",
	"Base.StepVan_Cereal",
	"Base.StepVan_Citr8",
	"Base.StepVan_CompleteRepairShop",
	"Base.StepVan_Florist",
	"Base.StepVan_Genuine_Beer",
	"Base.StepVan_Glass",
	"Base.StepVan_Heralds",
	"Base.StepVan_HuangsLaundry",
	"Base.StepVan_Jorgensen",
	"Base.StepVan_LouisvilleMotorShop",
	"Base.StepVan_LouisvilleSWAT",
	"Base.StepVan_MarineBites",
	"Base.StepVan_Masonry",
	"Base.StepVan_Mechanic",
	"Base.StepVan_MobileLibrary",
	"Base.StepVan_Plonkies",
	"Base.StepVan_Propane",
	"Base.StepVan_RandisPlants",
	"Base.StepVan_Scarlet",
	"Base.StepVan_SmartKut",
	"Base.StepVan_SouthEasternHosp",
	"Base.StepVan_SouthEasternPaint",
	"Base.StepVan_USL",
	"Base.StepVan_Zippee",
}

-- Same check for the vans: 6 seats, the cab seats still there, the cargo
-- seats added, wheels intact.
function PP.checkVans(when)
	local manager = getManager()
	if not manager then return end
	local ok, problems, missing = 0, {}, {}
	for _, fullName in ipairs(PP.VANILLA_VANS) do
		local script = PP.try(manager, "getVehicle", fullName)
		if not script then
			table.insert(missing, fullName)
		else
			local wheels = PP.try(script, "getWheelCount") or 0
			local count = PP.try(script, "getPassengerCount") or 0
			if wheels > 0 and count == 6 and scriptHasPassenger(script, "FrontLeft")
					and scriptHasPassenger(script, "VanTrunkRearRight") then
				ok = ok + 1
			else
				table.insert(problems, string.format("%s (wheels %d, seats %d)", fullName, wheels, count))
			end
		end
	end
	PP._cache = {}
	PP.log(string.format("van check (%s): %d of %d vans have cargo seats", tostring(when), ok, #PP.VANILLA_VANS))
	if #problems > 0 then PP.log("PROBLEM with vans: " .. table.concat(problems, ", ")) end
	if #missing > 0 then PP.log("vans not found: " .. table.concat(missing, ", ")) end
end

---------------------------------------------------------------------------
PP.checkTrucks("file load")
PP.checkVans("file load")
if Events and Events.OnInitGlobalModData then
	Events.OnInitGlobalModData.Add(function()
		PP.checkTrucks("world init")
		PP.checkVans("world init")
	end)
end
