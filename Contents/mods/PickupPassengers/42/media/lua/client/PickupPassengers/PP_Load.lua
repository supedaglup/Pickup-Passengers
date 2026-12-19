--[[
	Pickup Passengers - riders take room in the bed / trunk (encumbrance)
	------------------------------------------------------------------------
	A pickup bed (110) and a van's cargo area (130, step van 160) are vehicle
	containers with a weight capacity. Since v0.5.0 a rider counts against it:

	  rider load = everything they carry (their own encumbrance)
	             + RiderSpace (sandbox, the room a body takes up, default 5)

	  * Getting on (bed wall, covered bed seat, van cargo seat) is refused with
	    "Not enough room..." if bed contents + other riders + you > capacity.
	  * While riders are aboard, the container shows their load in its weight
	    (inventory window "used / capacity") and the game refuses to put in
	    more than fits, exactly as for a full trunk.
	  * Moving an item from a rider's own inventory into the bed is always
	    allowed: the total does not change.

	How: the game asks ItemContainer:getCapacityWeight() and :hasRoomFor()
	from Lua for every one of those checks and displays. This file wraps those
	two calls (only for the pickup bed / van cargo container that has riders;
	every other container is untouched).

	Multiplayer: another player's inventory is not fully known to this client,
	so each rider's client reports its own load to the server, which passes it
	on to everyone (PP_Server.lua). Loads are re-sent when they change and
	every 10 seconds.
]]

require "PickupPassengers/PP_Core"

local PP = PickupPassengers
local L = {}
PP.load = L

L.remote = {} -- onlineID -> { vehicle = vehicleId, load = number }

local try = PP.try

-- Original (unwrapped) contents weight of a container
local origCapacityWeight = function(c) return c:getCapacityWeight() end

---------------------------------------------------------------------------
-- Who rides where, and how much they weigh
---------------------------------------------------------------------------

-- What a rider adds: what they carry + the space their body takes.
function L.riderLoad(p)
	local carried = tonumber(try(p, "getInventoryWeight")) or 0
	return carried + (tonumber(PP.option("RiderSpace")) or 0)
end

-- The vehicle whose cargo area this player rides in (bed wall, covered bed
-- seat or van cargo seat), or nil.
function L.ridingCargoOf(p)
	if not p then return nil end
	if PP.ride and PP.ride.isRiding(p) then
		local r = PP.ride.get(p)
		return r and r.vehicle
	end
	local v = p:getVehicle()
	if v and PP.isCargoSeat(v, v:getSeat(p)) then return v end
	return nil
end

-- A remote rider is still counted while in that vehicle or right next to it
-- (bed riders are on foot, held on the bed).
local function stillAboard(other, v)
	if other:getVehicle() then return other:getVehicle() == v end
	return math.abs(other:getX() - v:getX()) < 3.5 and math.abs(other:getY() - v:getY()) < 3.5
end

local cache = {} -- vehicleId -> { at, total }

-- Load of all riders in this vehicle's cargo area (optionally leaving one out)
function L.ridersLoad(v, except)
	if not v then return 0 end
	local vid = v:getId()
	local now = getTimestampMs()
	if not except then
		local c = cache[vid]
		if c and now - c.at < 250 then return c.total end
	end
	local total = 0
	local localIds = {}
	for i = 0, getNumActivePlayers() - 1 do
		local p = getSpecificPlayer(i)
		if p then
			localIds[p:getOnlineID()] = true
			if p ~= except and L.ridingCargoOf(p) == v then total = total + L.riderLoad(p) end
		end
	end
	if isClient() then
		for id, e in pairs(L.remote) do
			if e.vehicle == vid and not localIds[id] then
				local other = getPlayerByOnlineID(id)
				if other and other ~= except and stillAboard(other, v) then total = total + e.load end
			end
		end
	end
	if not except then cache[vid] = { at = now, total = total } end
	return total
end

-- Rider load to add to this container, if it is a bed / cargo area with riders
local function extraFor(container)
	local part = container:getVehiclePart()
	if not part then return 0, nil end
	local id = part:getId()
	if id ~= "TruckBedOpen" and id ~= "TruckBed" then return 0, nil end
	local v = part:getVehicle()
	if not v then return 0, nil end
	return L.ridersLoad(v), v
end

local function capacityFor(container, chr)
	if chr then
		local cap = try(container, "getEffectiveCapacity", chr)
		if cap then return cap end
	end
	return container:getCapacity()
end

-- Can this player get on? (contents + riders already aboard + them)
function L.roomForRider(p, v)
	local ok, result = pcall(function()
		local c = PP.cargoContainer(v)
		if not c then return true end
		if L.ridingCargoOf(p) == v then return true end
		local used = origCapacityWeight(c) + L.ridersLoad(v, p)
		local need = L.riderLoad(p)
		local cap = capacityFor(c, p)
		PP.log(string.format("room check: contents+riders %.1f + you %.1f / capacity %.1f", used, need, cap))
		return used + need <= cap + 0.01
	end)
	if not ok then
		PP.log("room check error: " .. tostring(result))
		return true
	end
	return result
end

---------------------------------------------------------------------------
-- Wrap ItemContainer:getCapacityWeight() and :hasRoomFor()
---------------------------------------------------------------------------
local function fitsWithRiders(container, a, b)
	local extra, v = extraFor(container)
	if extra <= 0 then return true end
	local chr = instanceof(a, "IsoGameCharacter") and a or nil
	local added, item = 0, nil
	if instanceof(a, "InventoryItem") then item = a
	elseif chr and instanceof(b, "InventoryItem") then item = b
	elseif chr and type(b) == "number" then added = b
	elseif type(a) == "number" then added = a end
	if item then
		added = tonumber(try(item, "getUnequippedWeight")) or tonumber(try(item, "getActualWeight")) or 0
		-- From a rider's own pockets into the bed: the total stays the same
		if chr and L.ridingCargoOf(chr) == v and try(chr:getInventory(), "containsRecursive", item) then
			added = 0
		end
	end
	return origCapacityWeight(container) + extra + added <= capacityFor(container, chr) + 0.01
end

local function installWrappers()
	local mt = __classmetatables and ItemContainer and __classmetatables[ItemContainer.class]
	local base = mt and mt.__index
	if not base or not base.getCapacityWeight or not base.hasRoomFor then
		PP.log("could not wrap ItemContainer; riders are only checked when getting on")
		return
	end
	if base.ppWrapped then return end
	base.ppWrapped = true

	local orig_getCapacityWeight = base.getCapacityWeight
	local orig_hasRoomFor = base.hasRoomFor
	origCapacityWeight = function(c) return orig_getCapacityWeight(c) end

	base.getCapacityWeight = function(self)
		local w = orig_getCapacityWeight(self)
		local ok, extra = pcall(extraFor, self)
		if ok and extra and extra > 0 then return w + extra end
		return w
	end

	base.hasRoomFor = function(self, a, b, c)
		local res
		if c ~= nil then res = orig_hasRoomFor(self, a, b, c)
		elseif b ~= nil then res = orig_hasRoomFor(self, a, b)
		else res = orig_hasRoomFor(self, a) end
		if not res then return res end
		-- The hidden seat parts behind the added seats have no storage
		-- (PP_TrunkAccess.lua): riders use the bed / cargo area instead.
		local okSeat, isSeat = pcall(function() return PP.isRiderSeatPart(self:getVehiclePart()) end)
		if okSeat and isSeat then return false end
		local ok, fits = pcall(fitsWithRiders, self, a, b)
		if ok and fits == false then return false end
		return res
	end
	PP.log("riders now count toward truck bed / van cargo weight")
end

local ok, err = pcall(installWrappers)
if not ok then PP.log("ItemContainer wrap failed: " .. tostring(err)) end

---------------------------------------------------------------------------
-- Multiplayer: report this client's riders' loads
---------------------------------------------------------------------------
local lastSent = {} -- playerNum -> { vehicle, load, at }

local function report()
	if not isClient() then return end
	local now = getTimestampMs()
	for i = 0, getNumActivePlayers() - 1 do
		local p = getSpecificPlayer(i)
		if p then
			local v = L.ridingCargoOf(p)
			local vid = v and v:getId() or -1
			local load = v and math.floor(L.riderLoad(p) * 10 + 0.5) / 10 or 0
			local last = lastSent[i]
			if not last or last.vehicle ~= vid or last.load ~= load or (vid ~= -1 and now - last.at > 10000) then
				if last or vid ~= -1 then
					sendClientCommand(p, PP.COMMAND_MODULE, "riderLoad", { vehicle = vid, load = load })
				end
				lastSent[i] = { vehicle = vid, load = load, at = now }
			end
		end
	end
end

local nextReport = 0
Events.OnTick.Add(function()
	local now = getTimestampMs()
	if now < nextReport then return end
	nextReport = now + 1000
	local ok2, e = pcall(report)
	if not ok2 then PP.log("load report error: " .. tostring(e)) end
end)

Events.OnServerCommand.Add(function(module, command, args)
	if module ~= PP.COMMAND_MODULE or command ~= "riderLoad" or type(args) ~= "table" then return end
	local id = tonumber(args.id)
	if not id then return end
	if tonumber(args.vehicle) == -1 then
		L.remote[id] = nil
	else
		L.remote[id] = { vehicle = tonumber(args.vehicle), load = tonumber(args.load) or 0 }
	end
	cache = {}
end)

PP.log("rider load (encumbrance) loaded")
