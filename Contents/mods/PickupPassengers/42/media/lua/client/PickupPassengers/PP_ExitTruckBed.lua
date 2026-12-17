--[[
	Pickup Passengers - hop out over the side of the bed
	------------------------------------------------------
	Vanilla "Exit vehicle" uses the seat's outside position (for bed seats that
	is behind the tailgate) and refuses to run unless the truck is stopped.

	This action:
	  * lets a bed rider leave over the LEFT or RIGHT side instead,
	  * optionally works while the truck is still moving ("bail out"), with a
	    stagger and some scrapes that scale with speed,
	  * falls back to the normal tailgate exit if the side square is blocked.

	It uses the game's own vehicle:exit() so multiplayer sync is handled by the
	engine exactly as it is for the vanilla exit action.
]]

require "TimedActions/ISBaseTimedAction"

local PP = PickupPassengers

ISExitTruckBed = ISBaseTimedAction:derive("ISExitTruckBed")

-- side: "left" | "right" | "tail"
-- bailOut: true when the player chose to jump out of a moving truck
function ISExitTruckBed:new(character, side, bailOut)
	local o = ISBaseTimedAction.new(self, character)
	o.vehicle = character:getVehicle()
	o.side = side or "tail"
	o.bailOut = bailOut == true
	o.stopOnWalk = false
	o.stopOnRun = false
	o.stopOnAim = false
	o.maxTime = o.bailOut and 10 or 25
	if character:isTimedActionInstant() then o.maxTime = 1 end
	return o
end

function ISExitTruckBed:isValid()
	local vehicle = self.character:getVehicle()
	if not vehicle or vehicle ~= self.vehicle then return false end
	if not PP.isRidingInBed(self.character) then return false end

	local stopped = PP.try(vehicle, "isStopped")
	if stopped == nil then
		stopped = math.abs(vehicle:getCurrentSpeedKmHour()) < 0.5
	end
	if stopped then return true end

	-- Moving: only allowed as a deliberate bail-out, within the speed limit
	if not self.bailOut then return false end
	if not PP.option("AllowBailOutWhileMoving") then return false end
	local speed = math.abs(vehicle:getCurrentSpeedKmHour())
	return speed <= PP.option("BailOutMaxSpeed")
end

function ISExitTruckBed:waitToStart()
	return false
end

function ISExitTruckBed:update()
end

function ISExitTruckBed:start()
	-- Let the engine's exit handling play; a bail-out is near-instant.
end

function ISExitTruckBed:stop()
	ISBaseTimedAction.stop(self)
end

-- Is this square a sane place to put a character down?
local function squareIsFree(x, y, z)
	local sq = getCell():getGridSquare(x, y, z)
	if not sq then return false end
	if PP.try(sq, "isSolid") == true then return false end
	if PP.try(sq, "isSolidTrans") == true then return false end
	-- Another vehicle (or the truck itself) sitting on that square
	local other = PP.try(sq, "getVehicleContainer")
	if other ~= nil then return false end
	return true
end

-- Moves the character from the tailgate to the chosen side, if that square is
-- free. Returns true when moved.
local function moveToSide(character, vehicle, side)
	if side ~= "left" and side ~= "right" then return false end
	local areaName = (side == "left") and PP.EXIT_AREA_LEFT or PP.EXIT_AREA_RIGHT
	local x, y = PP.getAreaWorldPos(vehicle, areaName)
	if not x then return false end
	local z = vehicle:getZ()
	if not squareIsFree(x, y, z) then return false end

	character:setX(x)
	character:setY(y)
	character:setZ(z)
	PP.try(character, "setLx", x)
	PP.try(character, "setLy", y)
	PP.try(character, "setLz", z)
	return true
end

local function applyBailOutConsequences(character, speed)
	if speed < 5 then return end

	-- Stagger: the character stumbles on landing
	PP.try(character, "setBumpType", "stagger")
	PP.try(character, "setBumpDone", false)

	-- Scrapes/bruises that scale with speed. Kept modest on purpose: bailing
	-- out of a moving truck should hurt a little, not end the run.
	local damage = (speed - 5) * 0.35      -- 10 km/h -> ~1.75, 30 km/h -> ~8.75
	if damage > 15 then damage = 15 end
	local bd = PP.try(character, "getBodyDamage")
	if bd and damage > 0 then
		local applied = false
		if BodyPartType and BodyPartType.Torso_Upper then
			local part = PP.try(bd, "getBodyPart", BodyPartType.Torso_Upper)
			if part then
				PP.try(part, "AddDamage", damage)
				applied = true
			end
		end
		if not applied then
			PP.try(bd, "ReduceGeneralHealth", damage)
		end
	end

	-- Harder landings also knock the wind out
	if speed > 20 then
		local stats = PP.try(character, "getStats")
		if stats then
			local endurance = PP.try(stats, "getEndurance") or 1
			PP.try(stats, "setEndurance", math.max(0, endurance - 0.15))
		end
	end
end

function ISExitTruckBed:perform()
	local character = self.character
	local vehicle = self.vehicle

	if character:getVehicle() == vehicle then
		local speed = math.abs(vehicle:getCurrentSpeedKmHour())

		-- Stop aiming first so the character is not left in the standing pose
		PP.try(character, "nullifyAiming")

		-- Engine handles: clearing the seat, placing us at the outside position,
		-- and (in multiplayer) telling the server/other clients.
		vehicle:exit(character)
		PP.try(character, "PlayAnim", "Idle")
		PP.try(vehicle, "updateHasExtendOffsetForExitEnd", character)

		moveToSide(character, vehicle, self.side)

		if self.bailOut then
			applyBailOutConsequences(character, speed)
		end

		-- Same event vanilla fires, so other mods (claims, HUDs...) stay in sync
		if triggerEvent then
			pcall(triggerEvent, "OnExitVehicle", character)
		end
	end

	ISBaseTimedAction.perform(self)
end
