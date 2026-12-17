--[[
	Pickup Passengers - shared core
	--------------------------------
	Figures out, for any vehicle, which seats are "truck bed" seats.
	Nothing here assumes a fixed seat number: everything is read from the
	vehicle script at runtime, so modded pickups work as long as they follow the
	naming conventions described in docs/MODDED_TRUCKS.md.

	Loaded on both client and server (shared).
]]

PickupPassengers = PickupPassengers or {}
local PP = PickupPassengers

PP.VERSION = "0.1.0"

-- Naming conventions (see the vehicle script file for the full explanation)
PP.SEAT_ID_PREFIX   = "TruckBed"      -- passenger id prefix        -> bed seat
PP.SEAT_AREA_PREFIX = "TruckBedSeat"  -- outside area prefix        -> bed seat
PP.EXIT_AREA_LEFT   = "TruckBedExitLeft"
PP.EXIT_AREA_RIGHT  = "TruckBedExitRight"

-- scriptName -> info table (cached, scripts never change during a session)
PP._cache = {}

function PP.log(msg)
	print("[PickupPassengers] " .. tostring(msg))
end

local function startsWith(s, prefix)
	return type(s) == "string" and string.sub(s, 1, string.len(prefix)) == prefix
end

-- Safe wrapper: call obj:method(...) and return nil instead of erroring if the
-- method does not exist in this game version.
local function try(obj, method, ...)
	if not obj then return nil end
	local fn = obj[method]
	if not fn then return nil end
	local ok, result = pcall(fn, obj, ...)
	if ok then return result end
	return nil
end
PP.try = try

-- Sandbox option reader with defaults, so the mod still works if the
-- sandbox file fails to load or an old save has no entry for an option.
PP.DEFAULTS = {
	AllowBailOutWhileMoving = true,
	BailOutMaxSpeed         = 40,
	StumbleEnabled          = true,
	StumbleSpeed            = 25,
	CrashThreshold          = 12,
	ThrownOnCrash           = false,
	StandingNeedsHands      = false,
}

function PP.option(name)
	local vars = SandboxVars and SandboxVars.PickupPassengers
	if vars and vars[name] ~= nil then
		return vars[name]
	end
	return PP.DEFAULTS[name]
end

---------------------------------------------------------------------------
-- Seat info
---------------------------------------------------------------------------

local function scriptKey(vehicle)
	local script = try(vehicle, "getScript")
	if not script then return nil, nil end
	local name = try(script, "getFullName") or try(script, "getName") or try(vehicle, "getScriptName")
	return name, script
end

-- Returns a table describing the bed seats of this vehicle, or nil when the
-- vehicle has none:
--   info.hasBed      true/false
--   info.bedSeats    { seatIndex, ... }   (in script order)
--   info.isBed       { [seatIndex] = true }
--   info.cabinSeats  { seatIndex, ... }
--   info.label       { [seatIndex] = "Left"/"Right"/"" }
function PP.getInfo(vehicle)
	if not vehicle then return nil end
	local key, script = scriptKey(vehicle)
	if not key then return nil end

	local info = PP._cache[key]
	if info then return info end

	info = { hasBed = false, bedSeats = {}, isBed = {}, cabinSeats = {}, label = {} }

	local count = try(vehicle, "getMaxPassengers") or try(script, "getPassengerCount") or 0
	for seat = 0, count - 1 do
		local isBed = false
		local id = nil

		-- Preferred: the passenger id from the script (TruckBedLeft / TruckBedRight)
		local passenger = try(script, "getPassenger", seat)
		id = try(passenger, "getId")
		if id and startsWith(id, PP.SEAT_ID_PREFIX) then
			isBed = true
		end

		-- Fallback: the outside area name (TruckBedSeatLeft / TruckBedSeatRight)
		if not isBed then
			local area = try(vehicle, "getPassengerArea", seat)
			if area and startsWith(area, PP.SEAT_AREA_PREFIX) then
				isBed = true
				id = id or area
			end
		end

		if isBed then
			info.hasBed = true
			info.isBed[seat] = true
			table.insert(info.bedSeats, seat)
			local label = ""
			if id and string.find(id, "Left") then label = "Left" end
			if id and string.find(id, "Right") then label = "Right" end
			info.label[seat] = label
		else
			table.insert(info.cabinSeats, seat)
		end
	end

	PP._cache[key] = info
	return info
end

function PP.hasBed(vehicle)
	local info = PP.getInfo(vehicle)
	return info ~= nil and info.hasBed
end

function PP.isBedSeat(vehicle, seat)
	if seat == nil or seat < 0 then return false end
	local info = PP.getInfo(vehicle)
	return info ~= nil and info.isBed[seat] == true
end

-- Is this character currently riding in a truck bed?
function PP.isRidingInBed(character)
	if not character then return false end
	local vehicle = character:getVehicle()
	if not vehicle then return false end
	local seat = vehicle:getSeat(character)
	return PP.isBedSeat(vehicle, seat)
end

-- The other bed seat (for "move to the other side"), or nil
function PP.getOtherBedSeat(vehicle, seat)
	local info = PP.getInfo(vehicle)
	if not info or not info.hasBed then return nil end
	for _, s in ipairs(info.bedSeats) do
		if s ~= seat then return s end
	end
	return nil
end

-- Can this character climb into the given bed seat right now?
function PP.canEnterSeat(character, vehicle, seat)
	if not character or not vehicle or seat == nil then return false end
	if character:getVehicle() then return false end
	if not vehicle:isSeatInstalled(seat) then return false end
	if vehicle:isSeatOccupied(seat) then return false end
	local blocked = try(vehicle, "isEnterBlocked", character, seat)
	if blocked == true then return false end
	return true
end

-- World position (x, y) of a named area's centre, or nil if the vehicle has
-- no such area. Used for the side hop-out spots.
function PP.getAreaWorldPos(vehicle, areaName)
	local center = try(vehicle, "getAreaCenter", areaName)
	if not center then return nil end
	local x = try(center, "getX")
	local y = try(center, "getY")
	if x == nil or y == nil then return nil end
	return x, y
end

-- Text helper: translated string if the translation exists, English otherwise.
PP.TEXT = {
	ContextMenu_PP_TruckBed        = "Truck bed",
	ContextMenu_PP_RideTruckBed    = "Ride in truck bed",
	ContextMenu_PP_RideLeft        = "Ride in truck bed (left)",
	ContextMenu_PP_RideRight       = "Ride in truck bed (right)",
	ContextMenu_PP_HopOutLeft      = "Hop out (left side)",
	ContextMenu_PP_HopOutRight     = "Hop out (right side)",
	ContextMenu_PP_JumpOutLeft     = "Jump out! (left side)",
	ContextMenu_PP_JumpOutRight    = "Jump out! (right side)",
	ContextMenu_PP_MoveOtherSide   = "Move to other side of bed",
	ContextMenu_PP_ExitTailgate    = "Climb out (tailgate)",
	IGUI_PP_LostFooting            = "Lost footing!",
	IGUI_PP_ThrownOut              = "Thrown from the truck!",
	IGUI_PP_BedBlocked             = "Tailgate blocked",
	IGUI_PP_TooFast                = "Too fast to jump!",
}

function PP.text(key)
	if getTextOrNull then
		local s = getTextOrNull(key)
		if s and s ~= "" then return s end
	end
	return PP.TEXT[key] or key
end

PP.log("core loaded v" .. PP.VERSION)
