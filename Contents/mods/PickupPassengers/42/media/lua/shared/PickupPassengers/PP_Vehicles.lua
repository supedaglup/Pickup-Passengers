--[[
	Pickup Passengers - adding the bed seats to the trucks
	--------------------------------------------------------
	The seats themselves are defined once, as the script template
	"PickupPassengers_TruckBed" (scripts/vehicles/PickupPassengers_Vehicles.txt).

	This file merges that template into each pickup's live vehicle script with
	the engine's script loader (VehicleScript:Load). That is the method the
	42.23 vehicle libraries use (tsarslib, Standardized Vehicle Upgrades), and
	it never replaces a vehicle: it only adds the blocks in the template.

	Runs on client AND server (shared), so both sides end up with the same
	seats - which multiplayer needs. It runs once when this file loads and again
	at OnInitGlobalModData (before any vehicle in the world is loaded), and it
	skips trucks that already have the seats, so running twice is harmless.

	Other mods can add their own trucks:
	    PickupPassengers.addTruck("MyModule.MyTruck")
	(see docs/MODDED_TRUCKS.md)
]]

require "PickupPassengers/PP_Core"

local PP = PickupPassengers

PP.TEMPLATE = "PickupPassengers_TruckBed"

-- The 29 drivable pickups in 42.23 (checked against media/scripts/generated/
-- vehicles). The "Smashed" and "Burnt" variants are wrecks with no seats and
-- are deliberately left out.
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

-- fullName -> template name. Filled with the vanilla list, extended by addTruck().
PP.trucks = PP.trucks or {}
for _, name in ipairs(PP.VANILLA_TRUCKS) do
	PP.trucks[name] = PP.trucks[name] or PP.TEMPLATE
end

local function getManager()
	if getScriptManager then return getScriptManager() end
	if ScriptManager and ScriptManager.instance then return ScriptManager.instance end
	return nil
end

-- Does this vehicle script already contain a passenger with this id?
local function scriptHasPassenger(script, id)
	local count = PP.try(script, "getPassengerCount") or 0
	for i = 0, count - 1 do
		local p = PP.try(script, "getPassenger", i)
		if p and PP.try(p, "getId") == id then return true end
	end
	return false
end

local function itemExists(fullType)
	local manager = getManager()
	return manager ~= nil and PP.try(manager, "FindItem", fullType) ~= nil
end

-- Full item name of the car seat matching this vehicle's mechanic type.
-- Vanilla has NormalCarSeat1/2/3 (mechanic types 1-3); pickups are type 2.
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

-- Adds the bed seats to one vehicle script. Returns "added", "present" or "missing".
local function applyTo(fullName, templateName)
	local manager = getManager()
	if not manager then return "missing" end
	local script = PP.try(manager, "getVehicle", fullName)
	if not script then return "missing" end
	if scriptHasPassenger(script, "TruckBedLeft") then return "present" end

	local shortName = string.match(fullName, "%.([^%.]+)$") or fullName
	local ok, err = pcall(function()
		script:Load(shortName, "{ template! = " .. templateName .. ", }")
		-- Seat item for the hidden seat parts, e.g. Base.NormalCarSeat2 for a
		-- mechanic type 2 truck (see the comment in the script template).
		local seatItem = PP.seatItemFor(script)
		script:Load(shortName, "{ part SeatTruckBedLeft { itemType = " .. seatItem .. ", }"
			.. " part SeatTruckBedRight { itemType = " .. seatItem .. ", } }")
		-- Keep the "seats" value equal to the number of passengers, as it is
		-- in every vanilla vehicle (Rideable Truckbed did the same).
		local count = script:getPassengerCount()
		script:Load(shortName, "{ seats = " .. tostring(count) .. ", }")
	end)
	if not ok then
		PP.log("could not add bed seats to " .. fullName .. ": " .. tostring(err))
		return "missing"
	end
	return "added"
end

function PP.applyAll(when)
	local added, present, missing = 0, 0, {}
	for fullName, templateName in pairs(PP.trucks) do
		local result = applyTo(fullName, templateName)
		if result == "added" then
			added = added + 1
		elseif result == "present" then
			present = present + 1
		else
			table.insert(missing, fullName)
		end
	end
	PP._cache = {} -- seat info must be re-read from the patched scripts
	PP.log(string.format("bed seats (%s): %d added, %d already had them, %d not found",
		tostring(when), added, present, #missing))
	-- Only worth a warning once the world is loading; at file load the
	-- scripts of other mods may simply not be ready yet.
	if when ~= "file load" and #missing > 0 then
		PP.log("vehicles not found (spelling, or their mod is not enabled): " .. table.concat(missing, ", "))
	end
end

-- Public API for other mods / patches. Call it from a shared Lua file.
-- fullName: "Module.VehicleName". templateName: optional, your own template
-- (with your own offsets) that follows the naming conventions.
function PP.addTruck(fullName, templateName)
	if type(fullName) ~= "string" or fullName == "" then return end
	if not string.find(fullName, "%.") then fullName = "Base." .. fullName end
	PP.trucks[fullName] = templateName or PP.TEMPLATE
	-- If the world is already up, apply immediately
	applyTo(fullName, PP.trucks[fullName])
end

---------------------------------------------------------------------------
-- Seat part hooks (named in the vehicle script:
--   create = PickupPassengers.CreateBedSeat, init = PickupPassengers.InitBedSeat)
---------------------------------------------------------------------------
-- New trucks get their seat item from "create". Trucks that were already in a
-- save before the mod was added never run "create", so the init hook (run when
-- a vehicle is loaded) gives them the item. Only the server / single player
-- creates items; a multiplayer client receives them from the server.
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
-- When to apply
---------------------------------------------------------------------------
PP.applyAll("file load")

if Events and Events.OnInitGlobalModData then
	Events.OnInitGlobalModData.Add(function() PP.applyAll("world init") end)
end
