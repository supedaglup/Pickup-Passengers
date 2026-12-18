--[[
	Pickup Passengers - crawling through the rear window

	The pickup's rear window (vehicle part "WindshieldRear") can't be opened
	in the base game, but it can be smashed or taken out. When it is broken,
	missing (or opened, for modded trucks that allow it), a rider on the bed
	can crawl into a free cabin seat, and someone in the cabin can crawl out
	onto a free side of the bed. It takes longer than switching seats.

	Getting into a seat uses the same calls as the game's own enter action
	(vehicle:enter, setCharacterPosition, transmitCharacterPosition), and
	getting out uses vehicle:exit, so other players see it.
]]

PickupPassengers = PickupPassengers or {}
local PP = PickupPassengers
local try = PP.try

local C = {}
PP.crawl = C

-- About 4 seconds; a normal seat switch takes about one.
local CRAWL_TIME = 200

function C.rearWindowOpen(v)
	local part = try(v, "getPartById", "WindshieldRear")
	if not part then return false end
	if not part:getInventoryItem() then return true end -- taken out
	local w = try(part, "getWindow")
	if not w then return false end
	if try(w, "isDestroyed") == true then return true end
	if try(w, "isOpenable") == true and try(w, "isOpen") == true then return true end
	return false
end

-- The rear window is there and can still be smashed.
function C.rearWindowPart(v)
	local part = try(v, "getPartById", "WindshieldRear")
	if not part or not part:getInventoryItem() then return nil end
	local w = try(part, "getWindow")
	if not w or try(w, "isDestroyed") == true or try(w, "isHittable") == false then return nil end
	return part
end

-- Uses the game's own smash action (glass cuts without a weapon, as usual).
function C.smashRearWindow(p, v)
	local radial = getPlayerRadialMenu(p:getPlayerNum())
	if radial and radial:isReallyVisible() then radial:undisplay() end
	local part = C.rearWindowPart(v)
	if part then ISTimedActionQueue.add(ISSmashVehicleWindow:new(p, part)) end
end

local function seatName(v, seat)
	local passenger = try(v:getScript(), "getPassenger", seat)
	local id = try(passenger, "getId") or tostring(seat)
	local name = getTextOrNull and getTextOrNull("IGUI_Seat" .. id)
	return name or id
end

-- Free cabin seats, passenger seats before the driver's.
local function freeCabinSeats(v)
	local info = PP.getInfo(v)
	local seats = {}
	if not info then return seats end
	for _, seat in ipairs(info.cabinSeats) do
		if v:isSeatInstalled(seat) and not v:isSeatOccupied(seat) then
			if seat == 0 then table.insert(seats, seat) else table.insert(seats, 1, seat) end
		end
	end
	return seats
end

local function withName(key, name)
	return (string.gsub(PP.text(key), "%%1", name))
end

---------------------------------------------------------------------------
-- The crawl action
---------------------------------------------------------------------------

ISCrawlRearWindow = ISBaseTimedAction:derive("ISCrawlRearWindow")

-- toSeat: cabin seat to crawl into (from the bed), or
-- toSide: "left"/"right" bed side to crawl out to (from the cabin).
function ISCrawlRearWindow:new(character, vehicle, toSeat, toSide)
	local o = ISBaseTimedAction.new(self, character)
	o.vehicle = vehicle
	o.toSeat = toSeat
	o.toSide = toSide
	o.maxTime = CRAWL_TIME
	o.stopOnWalk = false
	o.stopOnRun = false
	o.stopOnAim = true
	return o
end

function ISCrawlRearWindow:isValid()
	local p, v = self.character, self.vehicle
	if not v or not v:getScript() or not C.rearWindowOpen(v) then return false end
	if self.toSeat ~= nil then
		local r = PP.ride.get(p)
		return r ~= nil and r.vehicle == v and not v:isSeatOccupied(self.toSeat)
	end
	return p:getVehicle() == v and not PP.ride.sideTaken(v, self.toSide, p)
end

function ISCrawlRearWindow:waitToStart()
	return false
end

function ISCrawlRearWindow:start()
	try(self.character, "playSound", "VehicleChangeSeat")
end

function ISCrawlRearWindow:update()
end

function ISCrawlRearWindow:stop()
	ISBaseTimedAction.stop(self)
end

function ISCrawlRearWindow:perform()
	local p, v = self.character, self.vehicle
	if self.toSeat ~= nil then
		-- bed -> cabin
		PP.ride.release(p)
		v:enter(self.toSeat, p)
		v:setCharacterPosition(p, self.toSeat, "inside")
		v:transmitCharacterPosition(self.toSeat, "inside")
		v:playPassengerAnim(self.toSeat, "idle")
		triggerEvent("OnEnterVehicle", p)
		PP.log("crawled through the rear window into seat " .. tostring(self.toSeat))
	else
		-- cabin -> bed
		v:exit(p)
		triggerEvent("OnExitVehicle", p)
		PP.ride.mount(p, v, self.toSide)
		PP.log("crawled through the rear window onto the " .. tostring(self.toSide) .. " side of the bed")
	end
	ISBaseTimedAction.perform(self)
end

function C.crawlToCabin(p, v, seat)
	ISTimedActionQueue.add(ISCrawlRearWindow:new(p, v, seat, nil))
end

function C.crawlToBed(p, v, side)
	local radial = getPlayerRadialMenu(p:getPlayerNum())
	if radial and radial:isReallyVisible() then radial:undisplay() end
	if PP.ride.sideTaken(v, side, p) then
		PP.sayBad(p, "IGUI_PP_SideTaken")
		return
	end
	if PP.load and not PP.load.roomForRider(p, v) then
		PP.sayBad(p, "IGUI_PP_NoRoomBed")
		return
	end
	ISTimedActionQueue.add(ISCrawlRearWindow:new(p, v, nil, side))
end

---------------------------------------------------------------------------
-- Menu options: { text, iconName, func, arg1, arg2, arg3 }
---------------------------------------------------------------------------

-- For a rider on the bed (right-click and V menus, see PP_BedRide.lua)
function C.optionsFromBed(p, v)
	local options = {}
	if C.rearWindowPart(v) then
		table.insert(options, { PP.text("ContextMenu_PP_SmashRearWindow"), "switch_bed", C.smashRearWindow, p, v })
	end
	if not C.rearWindowOpen(v) then return options end
	for _, seat in ipairs(freeCabinSeats(v)) do
		table.insert(options, { withName("ContextMenu_PP_CrawlToCabin", seatName(v, seat)),
			"switch_bed", C.crawlToCabin, p, v, seat })
	end
	return options
end

-- For someone sitting in the cabin of a pickup (V menu, see PP_Menu.lua)
function C.optionsFromCabin(p)
	local options = {}
	local v = p:getVehicle()
	if not v then return options end
	local info = PP.getInfo(v)
	if not info or not info.hasBed then return options end
	if PP.bedCovered(v) then return options end -- covered bed: ride it as a passenger
	local seat = v:getSeat(p)
	if info.isBed[seat] then return options end
	if C.rearWindowPart(v) then
		table.insert(options, { PP.text("ContextMenu_PP_SmashRearWindow"), "switch_bed", C.smashRearWindow, p, v })
	end
	if not C.rearWindowOpen(v) then return options end
	for _, side in ipairs({ "left", "right" }) do
		if not PP.ride.sideTaken(v, side, p) then
			local key = (side == "left") and "ContextMenu_PP_CrawlToBedLeft" or "ContextMenu_PP_CrawlToBedRight"
			table.insert(options, { PP.text(key), (side == "left") and "ride_left" or "ride_right",
				C.crawlToBed, p, v, side })
		end
	end
	return options
end

PP.log("rear window crawling loaded")
