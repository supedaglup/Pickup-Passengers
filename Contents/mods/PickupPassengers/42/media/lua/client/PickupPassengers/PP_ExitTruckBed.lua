--[[
	Pickup Passengers - hop out over the side of the bed
	------------------------------------------------------
	Vanilla "Exit vehicle" (ISExitVehicle) uses the seat's outside position (for
	bed seats that is behind the tailgate) and refuses to run unless the truck
	is stopped.

	This action:
	  * lets a bed rider leave over the LEFT or RIGHT side instead,
	  * optionally works while the truck is still moving ("bail out"), with a
	    stagger and some scrapes that scale with speed,
	  * falls back to the normal tailgate spot if the side square is blocked.

	It follows vanilla ISExitVehicle step by step (same animation variables,
	vehicle:exit() + setCharacterPosition("outside"), OnExitVehicle event), so
	multiplayer sync is handled by the engine exactly as for the vanilla exit.
	The only extra step is moving the player from the tailgate spot to the side
	square, which syncs through normal player movement.
]]

require "TimedActions/ISBaseTimedAction"

local PP = PickupPassengers

ISExitTruckBed = ISBaseTimedAction:derive("ISExitTruckBed")

-- side:    "left" | "right" | "tail"
-- bailOut: the player chose to jump out of a moving truck (sandbox-limited)
-- forced:  thrown out by a crash (ignores the stopped / speed rules)
function ISExitTruckBed:new(character, side, bailOut, forced)
	local o = ISBaseTimedAction.new(self, character)
	o.vehicle = character:getVehicle()
	o.side = side or "tail"
	o.bailOut = bailOut == true
	o.forced = forced == true
	o.stopOnWalk = false
	o.stopOnRun = false
	o.stopOnAim = false
	-- Normal hop-out plays the seat's exit (climb) animation and ends when it
	-- finishes, like vanilla. Bail-outs and throws are near-instant.
	o.quick = o.bailOut or o.forced
	o.maxTime = o.quick and 10 or -1
	return o
end

local function isStopped(vehicle)
	local stopped = PP.try(vehicle, "isStopped")
	if stopped == nil then
		stopped = math.abs(vehicle:getCurrentSpeedKmHour()) < 0.5
	end
	return stopped
end

function ISExitTruckBed:isValid()
	local vehicle = self.character:getVehicle()
	if not vehicle or vehicle ~= self.vehicle then return false end
	if not PP.isRidingInBed(self.character) then return false end
	if self.forced then return true end
	if isStopped(vehicle) then return true end

	-- Moving: only allowed as a deliberate bail-out, within the speed limit
	if not self.bailOut then return false end
	if not PP.option("AllowBailOutWhileMoving") then return false end
	return math.abs(vehicle:getCurrentSpeedKmHour()) <= PP.option("BailOutMaxSpeed")
end

function ISExitTruckBed:waitToStart()
	return false
end

function ISExitTruckBed:start()
	local vehicle = self.character:getVehicle()
	if not vehicle then return end
	local seat = vehicle:getSeat(self.character)
	PP.try(self.character, "nullifyAiming")
	if self.quick then return end
	if self.action then PP.try(self.action, "setBlockMovementEtc", true) end
	self.character:SetVariable("bExitingVehicle", "true")
	PP.try(vehicle, "playPassengerSound", seat, "exit")
end

function ISExitTruckBed:update()
	if self.quick then return end
	local vehicle = self.character:getVehicle()
	if not vehicle then return end
	local seat = vehicle:getSeat(self.character)
	vehicle:playPassengerAnim(seat, "exit")
	if self.character:GetVariable("ExitAnimationFinished") == "true" then
		self.character:ClearVariable("ExitAnimationFinished")
		self.character:ClearVariable("bExitingVehicle")
		self:forceComplete()
	end
end

function ISExitTruckBed:stop()
	self.character:ClearVariable("bExitingVehicle")
	self.character:ClearVariable("ExitAnimationFinished")
	local vehicle = self.character:getVehicle()
	if vehicle then
		local seat = vehicle:getSeat(self.character)
		if seat and seat >= 0 then vehicle:playPassengerAnim(seat, "idle") end
		PP.try(vehicle, "updateHasExtendOffsetForExitEnd", self.character)
	end
	ISBaseTimedAction.stop(self)
end

-- Is this square a sane place to put a character down?
local function squareIsFree(fromSq, sq, vehicle)
	if not sq then return false end
	if PP.try(sq, "isSolid") == true then return false end
	if PP.try(sq, "isSolidTrans") == true then return false end
	-- A different vehicle parked there (our own truck overlaps its neighbours)
	local other = PP.try(sq, "getVehicleContainer")
	if other ~= nil and other ~= vehicle then return false end
	-- A wall / fence between the bed and that square
	if fromSq and fromSq ~= sq and PP.try(fromSq, "isBlockedTo", sq) == true then return false end
	return true
end

-- World position of the side hop-out spot, or nil
local function sideSpot(vehicle, side)
	if side ~= "left" and side ~= "right" then return nil end
	local areaName = (side == "left") and PP.EXIT_AREA_LEFT or PP.EXIT_AREA_RIGHT
	local x, y = PP.getAreaWorldPos(vehicle, areaName)
	if not x then return nil end
	local z = vehicle:getZ()
	return x, y, z, getCell():getGridSquare(x, y, z)
end

-- Can a rider currently in the bed land on this side? (used by the menus)
function ISExitTruckBed.sideIsFree(character, vehicle, side)
	local x, y, z, sq = sideSpot(vehicle, side)
	if not x then return false end
	return squareIsFree(character:getCurrentSquare(), sq, vehicle)
end

-- Moves the character from the tailgate spot to the chosen side, if that
-- square is free. Returns true when moved.
local function moveToSide(character, vehicle, side, fromSq)
	local x, y, z, sq = sideSpot(vehicle, side)
	if not x then return false end
	if not squareIsFree(fromSq, sq, vehicle) then return false end

	character:setX(x)
	character:setY(y)
	character:setZ(z)
	PP.try(character, "setLx", x)
	PP.try(character, "setLy", y)
	PP.try(character, "setLz", z)
	return true
end

-- Landing after a bail-out or a throw: a stagger (local animation) plus
-- scrapes and lost endurance. Health and stats belong to the server in B42
-- multiplayer, so those are applied there (see PP_Server.lua).
local function landHard(character, speed)
	if speed < 5 then return end
	PP.try(character, "setBumpType", "stagger")
	PP.try(character, "setVariable", "BumpDone", false)
	PP.try(character, "setVariable", "BumpFall", speed >= 20)
	PP.try(character, "setVariable", "BumpFallType", "pushedFront")
	PP.requestLandingHurt(character, speed)
end

function ISExitTruckBed:perform()
	local character = self.character
	local vehicle = character:getVehicle()

	if vehicle and vehicle == self.vehicle then
		local seat = vehicle:getSeat(character)
		local speed = math.abs(vehicle:getCurrentSpeedKmHour())
		local fromSq = character:getCurrentSquare()

		character:ClearVariable("bExitingVehicle")
		character:ClearVariable("ExitAnimationFinished")
		PP.try(character, "nullifyAiming")

		-- Exactly what vanilla ISExitVehicle:perform does
		vehicle:exit(character)
		vehicle:setCharacterPosition(character, seat, "outside")
		character:PlayAnim("Idle")

		local moved = moveToSide(character, vehicle, self.side, fromSq)
		if not moved and self.side ~= "tail" and not self.quick then
			PP.sayBad(character, "IGUI_PP_SideBlocked")
		end

		triggerEvent("OnExitVehicle", character)
		PP.try(vehicle, "updateHasExtendOffsetForExitEnd", character)

		if self.quick then
			landHard(character, speed)
		end
	end

	ISBaseTimedAction.perform(self)
end
