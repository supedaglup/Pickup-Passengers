--[[
	Pickup Passengers - riders can reach the cargo they sit in (v0.5.6)
	----------------------------------------------------------------------
	Which vehicle containers a player can open is decided by the container's
	"test" function from the vehicle script (Vehicles.ContainerAccess.*, in
	vanilla media/lua/server/Vehicles/Vehicles.lua). Vanilla knows nothing of
	riders, so:
	  - bed riders (on foot on the bed) are not in the bed's area,
	  - covered-bed seats (Dash Bulldriver) get "in a vehicle -> no",
	  - van cargo seats are not "SeatRear" seats, and once a 2-seat van has
	    more than 2 seats vanilla also stops the cab seats from reaching the
	    cargo area.
	This file wraps the three cargo tests (TruckBed, TruckBedOpen,
	TruckBedOpenInside) so that, for the bed / cargo part only:
	  - anyone riding in that cargo area can always open it, whatever the
	    door / hatch / tailgate state (you sit right next to the stuff),
	  - on the vans that got cargo seats, the cab seats keep vanilla's
	    2-seat van access.
	Everything else goes to the original function unchanged.

	The hidden seat parts that back the added seats (SeatTruckBed*,
	VanTrunkSeat*) have no storage: their test is PickupPassengers.SeatNoStorage,
	which only shows the seat while it still holds items from an older version
	(so they can be taken out), and PP_Load.lua refuses to put anything in.

	Multiplayer: the server learns who rides where from the riderLoad
	messages (PP_Server.lua), in case it checks access itself.
]]

require "PickupPassengers/PP_Core"

local PP = PickupPassengers
local try = PP.try

PP.serverRiders = PP.serverRiders or {} -- server: onlineID -> vehicle id

local CARGO_PARTS = { TruckBed = true, TruckBedOpen = true }

-- Is this part one of the hidden seat parts the mod adds?
function PP.isRiderSeatPart(part)
	local id = part and try(part, "getId")
	if not id then return false end
	return string.sub(id, 1, 12) == "SeatTruckBed" or string.sub(id, 1, 12) == "VanTrunkSeat"
end

-- Is chr riding in the cargo area of this vehicle?
function PP.ridesCargoOf(chr, vehicle)
	if not chr or not vehicle then return false end
	local inside = chr:getVehicle()
	if inside then
		return inside == vehicle and PP.isCargoSeat(vehicle, vehicle:getSeat(chr))
	end
	-- Bed rider (on foot, held on the bed)
	if PP.ride and PP.ride.isRiding and PP.ride.isRiding(chr) then
		local r = PP.ride.get(chr)
		return r ~= nil and r.vehicle == vehicle
	end
	if isServer() then
		local vid = PP.serverRiders[chr:getOnlineID()]
		return vid ~= nil and vid == vehicle:getId()
			and math.abs(chr:getX() - vehicle:getX()) < 3.5
			and math.abs(chr:getY() - vehicle:getY()) < 3.5
	end
	return false
end

-- A van that got cargo seats: its last seat is one of them.
local function hasCargoSeats(vehicle)
	local n = try(vehicle, "getMaxPassengers") or 0
	return n > 2 and PP.isTrunkSeat(vehicle, n - 1)
end

local function extraAccess(vehicle, part, chr)
	if not CARGO_PARTS[try(part, "getId") or ""] then return false end
	if PP.ridesCargoOf(chr, vehicle) then return true end
	-- Cab seats of a van with cargo seats: vanilla 2-seat van access
	return chr:getVehicle() == vehicle and hasCargoSeats(vehicle)
end

local function wrap(name)
	local orig = Vehicles.ContainerAccess[name]
	if type(orig) ~= "function" then return false end
	Vehicles.ContainerAccess[name] = function(vehicle, part, chr)
		local ok, yes = pcall(extraAccess, vehicle, part, chr)
		if ok and yes then return true end
		return orig(vehicle, part, chr)
	end
	return true
end

local function install()
	if PP._trunkAccessWrapped then return end
	if not Vehicles or not Vehicles.ContainerAccess then return end
	PP._trunkAccessWrapped = true
	local n = 0
	for _, name in ipairs({ "TruckBed", "TruckBedOpen", "TruckBedOpenInside" }) do
		if wrap(name) then n = n + 1 end
	end
	PP.log("riders can reach their truck bed / van cargo (" .. n .. "/3 access rules)")
end

-- The seat parts' container test: no storage, except to empty old contents.
function PP.SeatNoStorage(vehicle, part, chr)
	local c = part and part:getItemContainer()
	if not c then return false end
	local items = try(c, "getItems")
	if not items or items:size() == 0 then return false end
	if Vehicles and Vehicles.ContainerAccess and Vehicles.ContainerAccess.Seat then
		return Vehicles.ContainerAccess.Seat(vehicle, part, chr)
	end
	return false
end

-- Vehicles.lua lives in the server folder, which loads after this one.
Events.OnGameBoot.Add(install)
Events.OnGameStart.Add(install)
if Events.OnServerStarted then Events.OnServerStarted.Add(install) end
