--[[
	Pickup Passengers - standing in a moving truck bed
	----------------------------------------------------
	Standing up and firing is handled by the game itself: a seat with
	"hasRoof = false" lets the rider aim, which stands the character up, and
	fire like on foot. Nothing here enables or disables that.

	What this file adds is the cost of doing it while the truck is moving:

	  * Bumps: above the "stumble speed" (sandbox) there is a small, speed-based
	    chance every half second to lose footing, higher when off-road.
	  * Crashes: a sudden drop in speed (hitting a wall, a car, a big tree) makes
	    a standing rider lose footing for certain. Hitting a zombie is a much
	    smaller jolt and normally does not count.
	  * Losing footing = aiming is cancelled (the rider drops back down), a short
	    cool-down before they can aim again, and a bit of endurance drain.
	    Optionally (sandbox, off by default) a hard crash throws a standing rider
	    out of the truck.

	Seated riders are never affected. Everything runs on the rider's own client,
	using local player state only, so there is nothing to synchronise.
]]

require "PickupPassengers/PP_ExitTruckBed"

local PP = PickupPassengers

PP.standing = PP.standing or {}
local state = PP.standing

local CHECK_INTERVAL_MS = 500
local COOLDOWN_MS = 1500

local function getState(playerObj)
	local num = playerObj:getPlayerNum()
	local st = state[num]
	if not st then
		st = { lastSpeed = 0, nextCheck = 0, noAimUntil = 0 }
		state[num] = st
	end
	return st
end

local function haloText(playerObj, key)
	if HaloTextHelper and HaloTextHelper.addText then
		local color = HaloTextHelper.getColorRed and HaloTextHelper.getColorRed() or nil
		pcall(HaloTextHelper.addText, playerObj, PP.text(key), color)
	end
end

local function isStanding(playerObj)
	return PP.try(playerObj, "isAiming") == true
end

local function cancelAim(playerObj)
	if not PP.try(playerObj, "nullifyAiming") then
		PP.try(playerObj, "setIsAiming", false)
	end
end

local function loseFooting(playerObj, st, now, severe)
	cancelAim(playerObj)
	st.noAimUntil = now + COOLDOWN_MS
	haloText(playerObj, "IGUI_PP_LostFooting")

	local stats = PP.try(playerObj, "getStats")
	if stats then
		local endurance = PP.try(stats, "getEndurance") or 1
		PP.try(stats, "setEndurance", math.max(0, endurance - (severe and 0.10 or 0.03)))
	end
end

local function throwOut(playerObj, now)
	local vehicle = playerObj:getVehicle()
	if not vehicle then return end
	-- Pick whichever side is free; the action falls back to the tailgate.
	local side = "left"
	if ZombRand(2) == 1 then side = "right" end
	haloText(playerObj, "IGUI_PP_ThrownOut")
	ISTimedActionQueue.clear(playerObj)
	ISTimedActionQueue.add(ISExitTruckBed:new(playerObj, side, true))
end

local function onPlayerUpdate(playerObj)
	if not playerObj or not playerObj:isLocalPlayer() then return end
	if PP.try(playerObj, "isDead") then return end

	local vehicle = playerObj:getVehicle()
	if not vehicle then
		state[playerObj:getPlayerNum()] = nil
		return
	end
	if not PP.isRidingInBed(playerObj) then return end
	if not PP.option("StumbleEnabled") then return end

	local st = getState(playerObj)
	local now = getTimestampMs()
	local speed = math.abs(vehicle:getCurrentSpeedKmHour())

	-- Per-frame crash detection: a big drop in speed in a single frame
	local drop = st.lastSpeed - speed
	st.lastSpeed = speed

	-- During the cool-down, keep the rider seated
	if now < st.noAimUntil then
		if isStanding(playerObj) then cancelAim(playerObj) end
		return
	end

	if not isStanding(playerObj) then return end

	local crashThreshold = PP.option("CrashThreshold")
	if drop >= crashThreshold then
		loseFooting(playerObj, st, now, true)
		if PP.option("ThrownOnCrash") and st.lastSpeed + drop >= 30 then
			throwOut(playerObj, now)
		end
		return
	end

	-- Periodic balance check while standing in a moving truck
	if now < st.nextCheck then return end
	st.nextCheck = now + CHECK_INTERVAL_MS

	local stumbleSpeed = PP.option("StumbleSpeed")
	if speed <= stumbleSpeed then return end

	-- Chance per check grows with how far above the threshold we are:
	-- 10 km/h over -> ~3%, 30 km/h over -> ~9%, capped at 25%. Off-road triples it.
	local over = speed - stumbleSpeed
	local chance = over * 0.3
	if PP.try(vehicle, "isDoingOffroad") == true then chance = chance * 3 end
	if chance > 25 then chance = 25 end

	if ZombRand(100) < chance then
		loseFooting(playerObj, st, now, false)
	end
end

Events.OnPlayerUpdate.Add(onPlayerUpdate)

PP.log("standing/stumble system loaded")
