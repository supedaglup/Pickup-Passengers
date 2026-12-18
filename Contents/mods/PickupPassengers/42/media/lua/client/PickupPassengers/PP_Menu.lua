--[[
	Pickup Passengers - menus
	--------------------------
	Adds the truck bed options to the vanilla vehicle menus:

	  Outside the truck (right-click menu + vehicle radial menu):
	    "Ride in truck bed (left / right)"  -> walks to the tailgate and climbs in,
	                                           using the vanilla enter flow.

	  Riding in the bed (radial menu, and right-click where available):
	    "Hop out (left / right side)"       -> leave over the side (stopped)
	    "Jump out! (left / right side)"     -> bail out while moving (sandbox)
	    "Move to other side of bed"         -> seat switch within the bed only

	Also stops seat switching between the cabin and the bed in both directions.

	All hooks wrap the vanilla functions (they call the original first), so other
	vehicle mods that do the same keep working.
]]

require "Vehicles/ISUI/ISVehicleMenu"
require "Vehicles/TimedActions/ISSwitchVehicleSeat"
require "PickupPassengers/PP_ExitTruckBed"

local PP = PickupPassengers

local ICON_DIR = "media/ui/pickuppassengers/"
local function icon(name)
	return getTexture(ICON_DIR .. name .. ".png")
end

local function playerObjFrom(player)
	if type(player) == "number" then return getSpecificPlayer(player) end
	return player
end

---------------------------------------------------------------------------
-- Climbing in
---------------------------------------------------------------------------

-- Getting on the bed. Since v0.4.0 bed riders are not vehicle passengers:
-- they walk to the tailgate and climb onto the bed wall (PP_BedRide.lua),
-- because B42 seats cannot face inward, stand or fire.
local function sideOfSeat(vehicle, seat)
	local info = PP.getInfo(vehicle)
	if info and info.label[seat] == "Right" then return "right" end
	return "left"
end

local function bedSideFree(playerObj, vehicle, seat)
	return not PP.ride.sideTaken(vehicle, sideOfSeat(vehicle, seat), playerObj)
end

local orig_processEnter = ISVehicleMenu.processEnter

-- Is there room in the bed / trunk for this player and what they carry?
-- Says why not (red text) when there isn't.
local function roomFor(playerObj, vehicle)
	if PP.load.roomForRider(playerObj, vehicle) then return true end
	PP.sayBad(playerObj, PP.hasBed(vehicle) and "IGUI_PP_NoRoomBed" or "IGUI_PP_NoRoomTrunk")
	return false
end

function PP.onRideInBed(playerObj, vehicle, seat)
	local radial = getPlayerRadialMenu(playerObj:getPlayerNum())
	if radial and radial:isReallyVisible() then radial:undisplay() end
	if not roomFor(playerObj, vehicle) then return end
	if PP.bedCovered(vehicle) then
		-- Covered bed: get in like any passenger seat (sit, safe, no aiming)
		return orig_processEnter(playerObj, vehicle, seat)
	end
	PP.ride.walkAndMount(playerObj, vehicle, sideOfSeat(vehicle, seat))
end

-- Anything that would put a player into a bed SEAT (the vanilla seat
-- window, V / "Enter vehicle") climbs onto the bed wall instead.

-- Someone riding on the bed picked a seat in the game's own menus (V, seat
-- window). Walking there can't work while on the bed, so:
--   other bed side   -> move over
--   cabin seat       -> crawl through the rear window if it's broken;
--                       otherwise climb off and walk to the door (stopped only)
local function riderWantsSeat(playerObj, vehicle, seat)
	local r = PP.ride.get(playerObj)
	if PP.isBedSeat(vehicle, seat) then
		if r.vehicle == vehicle and sideOfSeat(vehicle, seat) ~= r.side then
			PP.ride.moveOtherSide(playerObj)
		end
		return
	end
	if r.vehicle == vehicle and PP.crawl.rearWindowOpen(vehicle) then
		if not vehicle:isSeatOccupied(seat) then PP.crawl.crawlToCabin(playerObj, vehicle, seat) end
		return
	end
	if math.abs(r.vehicle:getCurrentSpeedKmHour()) > 3 then
		PP.sayBad(playerObj, "IGUI_PP_TruckMoving")
		return
	end
	PP.ride.dismount(playerObj, r.side, false)
	orig_processEnter(playerObj, vehicle, seat)
end

function ISVehicleMenu.processEnter(playerObj, vehicle, seat)
	if playerObj and PP.ride.isRiding(playerObj) then
		local ok, err = pcall(riderWantsSeat, playerObj, vehicle, seat)
		if not ok then PP.log("seat choice while riding failed: " .. tostring(err)) end
		return
	end
	local ok, isBed = pcall(PP.isBedSeat, vehicle, seat)
	if ok and isBed then
		PP.onRideInBed(playerObj, vehicle, seat)
		return
	end
	-- Van cargo seat: a normal passenger seat that takes room in the trunk
	local ok2, isTrunk = pcall(PP.isTrunkSeat, vehicle, seat)
	if ok2 and isTrunk and playerObj and not playerObj:getVehicle() then
		if not roomFor(playerObj, vehicle) then return end
	end
	return orig_processEnter(playerObj, vehicle, seat)
end

-- Same room check when vanilla enters through a seat's second door
local orig_processEnter2 = ISVehicleMenu.processEnter2
if orig_processEnter2 then
	function ISVehicleMenu.processEnter2(playerObj, vehicle, seat)
		local ok, isCargo = pcall(PP.isCargoSeat, vehicle, seat)
		if ok and isCargo and playerObj and not playerObj:getVehicle() then
			if not roomFor(playerObj, vehicle) then return end
		end
		return orig_processEnter2(playerObj, vehicle, seat)
	end
end

-- Interact key standing behind the tailgate. Vanilla only enters through a
-- door (Vehicles.Use.Door), and bed seats have none, so this adds: if no
-- vehicle part is in reach and you stand on a bed seat's climb-in spot, climb in.
local function onUseVehicle(character, vehicle)
	if not character or not vehicle then return end
	if character:getVehicle() or PP.ride.isRiding(character) then return end
	local ok, err = pcall(function()
		if vehicle:getUseablePart(character) then return end -- vanilla handles it
		local info = PP.getInfo(vehicle)
		if not info or not info.hasBed then return end
		for _, seat in ipairs(info.bedSeats) do
			local area = vehicle:getPassengerArea(seat)
			if area and vehicle:isInArea(area, character) and bedSideFree(character, vehicle, seat) then
				PP.onRideInBed(character, vehicle, seat)
				return
			end
		end
	end)
	if not ok then PP.log("OnUseVehicle hook error: " .. tostring(err)) end
end

-- Events.OnUseVehicle is created by server/Vehicles/Vehicles.lua, which loads
-- after client files, so register once the game has started.
Events.OnGameStart.Add(function()
	if Events.OnUseVehicle then
		Events.OnUseVehicle.Add(onUseVehicle)
	else
		PP.log("Events.OnUseVehicle not found; interact key will not enter the bed")
	end
end)

local function seatLabelKey(info, seat, baseLeft, baseRight, baseNone)
	local label = info.label[seat]
	if label == "Left" then return baseLeft end
	if label == "Right" then return baseRight end
	return baseNone
end

-- Right-click menu while standing next to a truck
local orig_FillMenuOutsideVehicle = ISVehicleMenu.FillMenuOutsideVehicle
function ISVehicleMenu.FillMenuOutsideVehicle(player, context, vehicle, test)
	local result = orig_FillMenuOutsideVehicle(player, context, vehicle, test)
	if test then return result end

	local ok, err = pcall(function()
		local playerObj = playerObjFrom(player)
		if not playerObj or not vehicle or not context then return end
		if playerObj:getVehicle() or PP.ride.isRiding(playerObj) then return end
		local info = PP.getInfo(vehicle)
		if not info or not info.hasBed then return end

		local options = {}
		for _, seat in ipairs(info.bedSeats) do
			do -- always listed; a taken side says so when picked
				table.insert(options, seat)
			end
		end
		if #options == 0 then return end

		if #options == 1 then
			local seat = options[1]
			local key = seatLabelKey(info, seat, "ContextMenu_PP_RideLeft", "ContextMenu_PP_RideRight", "ContextMenu_PP_RideTruckBed")
			context:addOption(PP.text(key), playerObj, PP.onRideInBed, vehicle, seat)
		else
			local parent = context:addOption(PP.text("ContextMenu_PP_RideTruckBed"), playerObj, nil)
			local sub = ISContextMenu:getNew(context)
			context:addSubMenu(parent, sub)
			for _, seat in ipairs(options) do
				local key = seatLabelKey(info, seat, "ContextMenu_PP_RideLeft", "ContextMenu_PP_RideRight", "ContextMenu_PP_RideTruckBed")
				sub:addOption(PP.text(key), playerObj, PP.onRideInBed, vehicle, seat)
			end
		end
	end)
	if not ok then PP.log("FillMenuOutsideVehicle hook error: " .. tostring(err)) end

	return result
end

---------------------------------------------------------------------------
-- Leaving / moving around inside the bed
---------------------------------------------------------------------------

function PP.onHopOut(playerObj, side, bailOut)
	if not PP.isRidingInBed(playerObj) then return end
	local radial = getPlayerRadialMenu(playerObj:getPlayerNum())
	if radial and radial:isReallyVisible() then radial:undisplay() end
	local vehicle = playerObj:getVehicle()
	-- A careful hop-out needs somewhere to land: the chosen side, or else the
	-- tailgate spot. (A bail-out from a moving truck goes regardless.)
	if not bailOut and not ISExitTruckBed.sideIsFree(playerObj, vehicle, side)
			and vehicle:isExitBlocked(playerObj, vehicle:getSeat(playerObj)) then
		PP.sayBad(playerObj, "IGUI_PP_BedBlocked")
		return
	end
	-- Same preparation call vanilla onExit makes before exiting
	PP.try(vehicle, "updateHasExtendOffsetForExit", playerObj)
	ISTimedActionQueue.add(ISExitTruckBed:new(playerObj, side, bailOut))
end

-- Vanilla Exit (radial "Exit", or the interact key while seated). For a bed
-- rider whose tailgate spot is blocked, vanilla would try to switch seats and
-- then read a door that bed seats do not have (an error). Instead, climb out
-- over whichever side is free.
local orig_onExit = ISVehicleMenu.onExit
function ISVehicleMenu.onExit(playerObj, seatFrom)
	local handled = false
	local ok, err = pcall(function()
		local vehicle = playerObj and playerObj:getVehicle()
		if not vehicle or not PP.isRidingInBed(playerObj) then return end
		if PP.bedCovered(vehicle) then return end -- capped bed: out through the hatch
		if not vehicle:isStopped() then return end -- vanilla shows "can't exit a moving car"
		local seat = seatFrom or vehicle:getSeat(playerObj)
		if not vehicle:isExitBlocked(playerObj, seat) then return end
		handled = true
		for _, side in ipairs({ "left", "right" }) do
			if ISExitTruckBed.sideIsFree(playerObj, vehicle, side) then
				PP.onHopOut(playerObj, side, false)
				return
			end
		end
		PP.sayBad(playerObj, "IGUI_PP_BedBlocked")
	end)
	if not ok then PP.log("onExit hook error: " .. tostring(err)) end
	if handled then return end
	return orig_onExit(playerObj, seatFrom)
end

function PP.onMoveOtherSide(playerObj)
	local vehicle = playerObj:getVehicle()
	if not vehicle then return end
	local seat = vehicle:getSeat(playerObj)
	local other = PP.getOtherBedSeat(vehicle, seat)
	if other == nil then return end
	if not vehicle:isSeatInstalled(other) or vehicle:isSeatOccupied(other) then return end
	ISTimedActionQueue.add(ISSwitchVehicleSeat:new(playerObj, other))
end

local function vehicleIsStopped(vehicle)
	local stopped = PP.try(vehicle, "isStopped")
	if stopped == nil then
		stopped = math.abs(vehicle:getCurrentSpeedKmHour()) < 0.5
	end
	return stopped
end

-- Builds the list of { textKey, iconName, func, args... } for a bed rider
local function buildInsideOptions(playerObj)
	local vehicle = playerObj:getVehicle()
	local seat = vehicle:getSeat(playerObj)
	local options = {}

	local stopped = vehicleIsStopped(vehicle)
	local speed = math.abs(vehicle:getCurrentSpeedKmHour())
	local canBail = not stopped

	local hasLeft = PP.getAreaWorldPos(vehicle, PP.EXIT_AREA_LEFT) ~= nil
	local hasRight = PP.getAreaWorldPos(vehicle, PP.EXIT_AREA_RIGHT) ~= nil

	if stopped then
		if hasLeft then table.insert(options, { "ContextMenu_PP_HopOutLeft", "hopout_left", PP.onHopOut, playerObj, "left", false }) end
		if hasRight then table.insert(options, { "ContextMenu_PP_HopOutRight", "hopout_right", PP.onHopOut, playerObj, "right", false }) end
	elseif canBail then
		if hasLeft then table.insert(options, { "ContextMenu_PP_JumpOutLeft", "hopout_left", PP.onHopOut, playerObj, "left", true }) end
		if hasRight then table.insert(options, { "ContextMenu_PP_JumpOutRight", "hopout_right", PP.onHopOut, playerObj, "right", true }) end
	end

	local other = PP.getOtherBedSeat(vehicle, seat)
	if other ~= nil and vehicle:isSeatInstalled(other) and not vehicle:isSeatOccupied(other) then
		table.insert(options, { "ContextMenu_PP_MoveOtherSide", "switch_bed", PP.onMoveOtherSide, playerObj })
	end

	return options
end

-- Vehicle radial menu (V key). Vanilla's showRadialMenu handles both the
-- inside and the outside menu (it calls showRadialMenuOutside itself), so one
-- hook covers both and we branch on whether the player is seated.
--
-- Someone riding ON the bed is not in a vehicle, so vanilla builds its
-- "outside" menu, finds nothing to offer from up there and never opens it.
-- For them the mod opens the menu itself, the same way vanilla does.
local function showRiderRadial(playerObj, wasOpen)
	local playerNum = playerObj:getPlayerNum()
	local menu = getPlayerRadialMenu(playerNum)
	if not menu then return end
	if wasOpen then -- V again closes it
		if menu.joyfocus then setJoypadFocus(playerNum, nil) end
		menu:undisplay()
		return
	end
	menu:clear()
	for _, opt in ipairs(PP.ride.menuOptions(playerObj)) do
		menu:addSlice(opt[1], icon(opt[2]), opt[3], opt[4], opt[5], opt[6])
	end
	if menu:isEmpty() then return end
	menu:setX(getPlayerScreenLeft(playerNum) + getPlayerScreenWidth(playerNum) / 2 - menu:getWidth() / 2)
	menu:setY(getPlayerScreenTop(playerNum) + getPlayerScreenHeight(playerNum) / 2 - menu:getHeight() / 2)
	menu:addToUIManager()
	getSoundManager():playUISound("UIVehicleMenuOpen")
	if menu.sounds then menu.sounds.undisplay = "UIVehicleMenuClose" end
	if JoypadState.players[playerNum + 1] then
		menu:setHideWhenButtonReleased(Joypad.DPadUp)
		setJoypadFocus(playerNum, menu)
		playerObj:setJoypadIgnoreAimUntilCentered(true)
	end
end

local orig_showRadialMenu = ISVehicleMenu.showRadialMenu
function ISVehicleMenu.showRadialMenu(playerObj)
	if playerObj and not playerObj:getVehicle() and PP.ride.isRiding(playerObj) then
		local isPaused = UIManager.getSpeedControls() and UIManager.getSpeedControls():getCurrentGameSpeed() == 0
		if isPaused then return end
		local ok, err = pcall(function()
			local menu = getPlayerRadialMenu(playerObj:getPlayerNum())
			showRiderRadial(playerObj, menu ~= nil and menu:isReallyVisible())
		end)
		if not ok then PP.log("rider radial menu error: " .. tostring(err)) end
		return
	end

	orig_showRadialMenu(playerObj)

	local ok, err = pcall(function()
		if not playerObj then return end
		local menu = getPlayerRadialMenu(playerObj:getPlayerNum())
		if not menu then return end
		local visible = PP.try(menu, "isReallyVisible")
		if visible == false then return end

		local vehicle = playerObj:getVehicle()
		if vehicle then
			if not PP.isRidingInBed(playerObj) then
				-- In the cabin: crawl out through a broken rear window
				for _, opt in ipairs(PP.crawl.optionsFromCabin(playerObj)) do
					menu:addSlice(opt[1], icon(opt[2]), opt[3], opt[4], opt[5], opt[6])
				end
				return
			end
			if PP.bedCovered(vehicle) then return end -- covered bed: plain passenger
			for _, opt in ipairs(buildInsideOptions(playerObj)) do
				menu:addSlice(PP.text(opt[1]), icon(opt[2]), opt[3], opt[4], opt[5], opt[6])
			end
		else
			local near = nil
			if ISVehicleMenu.getVehicleToInteractWith then
				near = ISVehicleMenu.getVehicleToInteractWith(playerObj)
			end
			near = near or PP.try(playerObj, "getNearVehicle") or PP.try(playerObj, "getUseableVehicle")
			if not near then return end
			local info = PP.getInfo(near)
			if not info or not info.hasBed then return end
			-- One slice per free bed seat
			for _, seat in ipairs(info.bedSeats) do
				if PP.canEnterSeat(playerObj, near, seat) then
					local key = seatLabelKey(info, seat, "ContextMenu_PP_RideLeft", "ContextMenu_PP_RideRight", "ContextMenu_PP_RideTruckBed")
					local iconName = (info.label[seat] == "Right") and "ride_right" or "ride_left"
					menu:addSlice(PP.text(key), icon(iconName), PP.onRideInBed, playerObj, near, seat)
				end
			end
		end
	end)
	if not ok then PP.log("showRadialMenu hook error: " .. tostring(err)) end
end

-- Right-click menu while seated (only exists in some game versions)
if ISVehicleMenu.FillMenuInsideVehicle then
	local orig_FillMenuInsideVehicle = ISVehicleMenu.FillMenuInsideVehicle
	function ISVehicleMenu.FillMenuInsideVehicle(player, context, vehicle, test)
		local result = orig_FillMenuInsideVehicle(player, context, vehicle, test)
		if test then return result end
		local ok, err = pcall(function()
			local playerObj = playerObjFrom(player)
			if not playerObj or not context then return end
			if not PP.isRidingInBed(playerObj) then return end
			if PP.bedCovered(playerObj:getVehicle()) then return end
			local options = buildInsideOptions(playerObj)
			if #options == 0 then return end
			local parent = context:addOption(PP.text("ContextMenu_PP_TruckBed"), playerObj, nil)
			local sub = ISContextMenu:getNew(context)
			context:addSubMenu(parent, sub)
			for _, opt in ipairs(options) do
				sub:addOption(PP.text(opt[1]), opt[4], opt[3], opt[5], opt[6])
			end
		end)
		if not ok then PP.log("FillMenuInsideVehicle hook error: " .. tostring(err)) end
		return result
	end
end

---------------------------------------------------------------------------
-- No climbing between the cabin and the bed
---------------------------------------------------------------------------
-- The vehicle script already only links the two bed seats to each other, so
-- the engine's canSwitchSeat() says no. This is a second guard in case another
-- mod or UI tries to force it.
local orig_switchIsValid = ISSwitchVehicleSeat.isValid
function ISSwitchVehicleSeat:isValid()
	if not orig_switchIsValid(self) then return false end
	local ok, allowed = pcall(function()
		local character = self.character
		local vehicle = (character and character:getVehicle()) or self.vehicle
		if not vehicle then return true end
		-- Moving from a cabin seat into the cargo area takes room there
		if self.seatTo ~= nil and PP.isCargoSeat(vehicle, self.seatTo)
				and not PP.isCargoSeat(vehicle, vehicle:getSeat(character))
				and not PP.load.roomForRider(character, vehicle) then
			if not self.ppToldNoRoom then
				self.ppToldNoRoom = true
				PP.sayBad(character, PP.hasBed(vehicle) and "IGUI_PP_NoRoomBed" or "IGUI_PP_NoRoomTrunk")
			end
			return false
		end
		local info = PP.getInfo(vehicle)
		if not info or not info.hasBed then return true end
		local seatFrom = vehicle:getSeat(character)
		local seatTo = self.seatTo
		if seatTo == nil then return true end
		local fromBed = info.isBed[seatFrom] == true
		local toBed = info.isBed[seatTo] == true
		return fromBed == toBed
	end)
	if ok and allowed == false then return false end
	return true
end

-- Debug helper: stand next to a truck, type PickupPassengers.diag() in the
-- debug Lua console. Prints what the game knows about each seat to console.txt.
function PP.diag()
	local p = getPlayer()
	local v = p and (p:getVehicle() or ISVehicleMenu.getVehicleToInteractWith(p))
	if not v then PP.log("diag: no vehicle next to the player") return end
	local s = v:getScript()
	PP.log("diag: " .. tostring(s:getFullName()) .. " mech=" .. tostring(s:getMechanicType())
		.. " passengers=" .. tostring(v:getMaxPassengers()) .. " wheels=" .. tostring(s:getWheelCount()))
	for i = 0, v:getMaxPassengers() - 1 do
		local part = v:getPartForSeatContainer(i)
		PP.log("diag: seat " .. i .. " id=" .. tostring(s:getPassenger(i):getId())
			.. " installed=" .. tostring(v:isSeatInstalled(i))
			.. " part=" .. tostring(part and part:getId())
			.. " item=" .. tostring(part and part:getInventoryItem() and part:getInventoryItem():getFullType()))
	end
	for _, id in ipairs({ "SeatTruckBedLeft", "SeatTruckBedRight" }) do
		local part = v:getPartById(id)
		PP.log("diag: " .. id .. " exists=" .. tostring(part ~= nil)
			.. " seatNum=" .. tostring(part and part:getContainerSeatNumber())
			.. " type=" .. tostring(part and part:getItemType()))
	end
end

PP.log("menus loaded")
