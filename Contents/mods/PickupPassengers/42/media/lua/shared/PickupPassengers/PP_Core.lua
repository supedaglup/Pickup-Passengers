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

PP.VERSION = "0.5.0"

-- Naming conventions (see the vehicle script file for the full explanation)
PP.SEAT_ID_PREFIX   = "TruckBed"      -- passenger id prefix        -> bed seat
PP.TRUNK_ID_PREFIX  = "VanTrunk"      -- passenger id prefix        -> van cargo seat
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
	StumbleEnabled          = true,
	StumbleSpeed            = 25,
	CrashThreshold          = 12,
	ThrownOnCrash           = false,
	JumpFractureSpeed       = 50,
	ZombieAttack            = true,
	ZombieGrab              = true,
	ZombieGrabSpeed         = 8,
	ZombieGrabChanceStopped = 30,
	RiderSpace              = 5,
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

---------------------------------------------------------------------------
-- Bed cover and cargo seats
---------------------------------------------------------------------------
-- Vanilla 42.23 has no pickup bed cover. Mods that add one (a cap, shell,
-- topper, canopy or tonneau part) are recognised by the part id while an
-- item is installed in it. Another mod can also replace this function.
local COVER_WORDS = { "cover", "cap", "shell", "topper", "canopy", "tonneau" }

function PP.bedCovered(vehicle)
	if not vehicle then return false end
	local count = try(vehicle, "getPartCount") or 0
	for i = 0, count - 1 do
		local part = try(vehicle, "getPartByIndex", i)
		local id = part and try(part, "getId")
		if id and part:getInventoryItem() then
			local lower = string.lower(id)
			if not string.find(lower, "seat", 1, true) and not string.find(lower, "hubcap", 1, true) then
				for _, w in ipairs(COVER_WORDS) do
					if string.find(lower, w, 1, true) then return true end
				end
			end
		end
	end
	return false
end

-- Is this a van cargo seat (one of the 4 added to the back of vans)?
function PP.isTrunkSeat(vehicle, seat)
	if not vehicle or seat == nil or seat < 0 then return false end
	local script = vehicle:getScript()
	local passenger = script and try(script, "getPassenger", seat)
	local id = passenger and try(passenger, "getId")
	return id ~= nil and startsWith(id, PP.TRUNK_ID_PREFIX)
end

-- A seat that rides in the cargo area like a normal passenger: a van cargo
-- seat, or a bed seat while the bed is covered.
function PP.isCargoSeat(vehicle, seat)
	if PP.isTrunkSeat(vehicle, seat) then return true end
	return PP.isBedSeat(vehicle, seat) and PP.bedCovered(vehicle)
end

-- The cargo container riders take room from (pickup bed / van trunk).
function PP.cargoContainer(vehicle)
	if not vehicle then return nil end
	for _, id in ipairs({ "TruckBedOpen", "TruckBed" }) do
		local part = try(vehicle, "getPartById", id)
		local container = part and try(part, "getItemContainer")
		if container then return container end
	end
	return nil
end

-- Is this bed seat free for this character? (The tailgate being blocked is
-- checked separately, so the menu can still offer the seat and explain.)
function PP.canEnterSeat(character, vehicle, seat)
	if not character or not vehicle or seat == nil then return false end
	if character:getVehicle() then return false end
	if not vehicle:isSeatInstalled(seat) then return false end
	if vehicle:isSeatOccupied(seat) then return false end
	return true
end

-- Is the climb-in spot (behind the tailgate) blocked by a wall, car, etc.?
function PP.isEnterBlocked(character, vehicle, seat)
	return try(vehicle, "isEnterBlocked", character, seat) == true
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
	ContextMenu_PP_HopOut          = "Hop out",
	ContextMenu_PP_JumpOut         = "Jump out!",
	IGUI_PP_NoRoomBed              = "Not enough room in the truck bed",
	IGUI_PP_NoRoomTrunk            = "Not enough room in the back",
	ContextMenu_PP_MoveOtherSide   = "Move to other side of bed",
	ContextMenu_PP_ExitTailgate    = "Climb out (tailgate)",
	ContextMenu_PP_CrawlToCabin    = "Crawl into the cabin (%1)",
	ContextMenu_PP_CrawlToBedLeft  = "Crawl into the truck bed (left)",
	ContextMenu_PP_CrawlToBedRight = "Crawl into the truck bed (right)",
	ContextMenu_PP_SmashRearWindow = "Smash rear window",
	IGUI_PP_SideTaken              = "Someone is already there",
	IGUI_PP_BedBlocked             = "Tailgate blocked",
	IGUI_PP_TruckMoving            = "The truck is moving",
}

function PP.text(key)
	if getTextOrNull then
		local s = getTextOrNull(key)
		if s and s ~= "" then return s end
	end
	return PP.TEXT[key] or key
end

---------------------------------------------------------------------------
-- Effects on the rider's body (bail-out landings, lost footing)
---------------------------------------------------------------------------
-- In B42 multiplayer the server owns health and stats, so a client asks the
-- server (PP_Server.lua) to apply these; in single player they apply locally.
PP.COMMAND_MODULE = "PickupPassengers"

local function removeEndurance(character, amount)
	if not amount or amount <= 0 then return end
	local stats = try(character, "getStats")
	if not stats then return end
	if CharacterStat and CharacterStat.ENDURANCE and stats.remove then
		pcall(stats.remove, stats, CharacterStat.ENDURANCE, amount)
	end
end

local function clamp(v, lo, hi)
	v = tonumber(v) or 0
	if v < lo then return lo end
	if v > hi then return hi end
	return v
end

-- Picks a name from a weighted list { {"Name", weight}, ... }
local function pickWeighted(list)
	local total = 0
	for _, e in ipairs(list) do total = total + e[2] end
	local r = ZombRand(total)
	for _, e in ipairs(list) do
		if r < e[2] then return e[1] end
		r = r - e[2]
	end
	return list[1][1]
end

local function bodyPart(character, name)
	local bd = try(character, "getBodyDamage")
	local partType = BodyPartType and BodyPartType[name]
	if not bd or not partType then return nil end
	return try(bd, "getBodyPart", partType), partType
end

-- Blood on the skin/clothes of that body part, and tell other players.
local function bleedOn(character, partType)
	local idx = BodyPartType.ToIndex(partType)
	local bloodPart = BloodBodyPartType and BloodBodyPartType.FromIndex(idx)
	if bloodPart then pcall(character.addBlood, character, bloodPart, false, true, false) end
	if isServer and isServer() then
		if syncVisuals then pcall(syncVisuals, character) end
		if sendHumanVisual then pcall(sendHumanVisual, character) end
	end
end

-- Removes endurance (lost footing). Runs on the server (MP) or locally (SP).
function PP.applyEffects(character, scrapes, endurance)
	if not character then return end
	removeEndurance(character, clamp(endurance, 0, 0.2))
end

-- Landing after jumping out, being thrown out or dragged off a moving truck.
-- Everything grows with speed (km/h):
--   scrapes      1 per 12 km/h, up to 5
--   cuts         above 35 km/h, 1 more per 20 km/h, up to 3
--   deep wound   above 60 km/h, (speed - 60) x 1.5 % chance
--   damage       (speed - 10) / 2 spread over the hurt body parts
--   fracture     from the sandbox "fracture speed" up: 20 % + 2 % per km/h over
--   endurance    speed x 0.004, up to 0.5
-- Runs on the server (MP) or locally (SP).
local LAND_PARTS = {
	{ "Hand_L", 3 }, { "Hand_R", 3 }, { "ForeArm_L", 3 }, { "ForeArm_R", 3 },
	{ "UpperArm_L", 1 }, { "UpperArm_R", 1 }, { "LowerLeg_L", 3 }, { "LowerLeg_R", 3 },
	{ "UpperLeg_L", 1 }, { "UpperLeg_R", 1 }, { "Foot_L", 1 }, { "Foot_R", 1 },
	{ "Torso_Lower", 1 }, { "Head", 1 },
}
local FRACTURE_PARTS = {
	{ "LowerLeg_L", 4 }, { "LowerLeg_R", 4 }, { "ForeArm_L", 3 }, { "ForeArm_R", 3 },
	{ "UpperLeg_L", 1 }, { "UpperLeg_R", 1 }, { "UpperArm_L", 1 }, { "UpperArm_R", 1 },
	{ "Foot_L", 1 }, { "Foot_R", 1 }, { "Hand_L", 1 }, { "Hand_R", 1 },
}

function PP.applyLanding(character, speed)
	if not character then return end
	speed = clamp(speed, 0, 200)
	if speed < 5 then return end

	local scrapes = math.min(5, math.floor(speed / 12))
	local cuts = 0
	if speed > 35 then cuts = math.min(3, 1 + math.floor((speed - 35) / 20)) end
	local hurt = {}

	for _ = 1, scrapes do
		local part, partType = bodyPart(character, pickWeighted(LAND_PARTS))
		if part then
			pcall(part.setScratched, part, true, true)
			table.insert(hurt, { part, partType })
		end
	end
	for _ = 1, cuts do
		local part, partType = bodyPart(character, pickWeighted(LAND_PARTS))
		if part then
			pcall(part.setCut, part, true)
			table.insert(hurt, { part, partType })
		end
	end
	if speed > 60 and ZombRand(100) < (speed - 60) * 1.5 then
		local part, partType = bodyPart(character, pickWeighted(LAND_PARTS))
		if part then
			pcall(part.generateDeepWound, part)
			table.insert(hurt, { part, partType })
		end
	end

	local fractureSpeed = PP.option("JumpFractureSpeed")
	if speed >= fractureSpeed then
		local chance = math.min(95, 20 + (speed - fractureSpeed) * 2)
		if ZombRand(100) < chance then
			local part, partType = bodyPart(character, pickWeighted(FRACTURE_PARTS))
			if part and (try(part, "getFractureTime") or 0) <= 0 then
				pcall(part.setFractureTime, part, 20 + ZombRand(15) + math.floor((speed - fractureSpeed) * 0.3))
				table.insert(hurt, { part, partType })
			end
		end
	end

	local damage = math.max(0, speed - 10) / 2
	if #hurt > 0 and damage > 0 then
		for _, h in ipairs(hurt) do
			pcall(h[1].AddDamage, h[1], damage / #hurt)
			bleedOn(character, h[2])
		end
	end
	removeEndurance(character, math.min(0.5, speed * 0.004))
end

-- A zombie on the ground attacking a rider up on the truck bed. It can only
-- reach some body parts, depending on whether the rider sits on the wall
-- (back to the zombie) or stands in the bed. Clothing protects as usual, and
-- infection follows the world's Transmission setting (bite always, laceration
-- 25 %, scratch 7 % when blood also infects). Runs on the server (MP) or
-- locally (SP).
local REACH_SITTING = {
	{ "Torso_Lower", 4 }, { "Torso_Upper", 2 }, { "Groin", 1 }, { "UpperLeg_L", 2 }, { "UpperLeg_R", 2 },
	{ "Hand_L", 2 }, { "Hand_R", 2 }, { "ForeArm_L", 2 }, { "ForeArm_R", 2 }, { "Neck", 1 },
}
local REACH_STANDING = {
	{ "LowerLeg_L", 4 }, { "LowerLeg_R", 4 }, { "UpperLeg_L", 2 }, { "UpperLeg_R", 2 },
	{ "Foot_L", 2 }, { "Foot_R", 2 }, { "Hand_L", 1 }, { "Hand_R", 1 }, { "Groin", 1 },
}

local function infect(character, part)
	pcall(part.SetInfected, part, true)
	local bd = try(character, "getBodyDamage")
	if bd then pcall(bd.setInfected, bd, true) end
end

function PP.applyZombieHit(character, standing)
	if not character then return end
	local list = standing and REACH_STANDING or REACH_SITTING
	local part, partType = bodyPart(character, pickWeighted(list))
	if not part then return end

	local roll = ZombRand(100)
	local kind = "scratch"
	if roll < 15 then kind = "bite" elseif roll < 45 then kind = "laceration" end

	-- Clothing protection, as for any zombie attack
	local idx = BodyPartType.ToIndex(partType)
	local def = try(character, "getBodyPartClothingDefense", idx, kind == "bite", false) or 0
	if ZombRand(100) < def then
		local bloodPart = BloodBodyPartType and BloodBodyPartType.FromIndex(idx)
		if bloodPart then pcall(character.addHole, character, bloodPart) end
		if isServer and isServer() and syncVisuals then pcall(syncVisuals, character) end
		return
	end

	local lore = SandboxVars and SandboxVars.ZombieLore
	local transmission = (lore and lore.Transmission) or 1
	if kind == "bite" then
		pcall(part.SetBitten, part, true)
		pcall(part.AddDamage, part, 15)
		if transmission ~= 4 then infect(character, part) end
	elseif kind == "laceration" then
		pcall(part.setCut, part, true)
		pcall(part.AddDamage, part, 8)
		if transmission == 1 and ZombRand(100) < 25 then infect(character, part) end
	else
		pcall(part.setScratched, part, true, true)
		pcall(part.AddDamage, part, 4)
		if transmission == 1 and ZombRand(100) < 7 then infect(character, part) end
	end
	bleedOn(character, partType)
end

local function sendOrApply(character, command, args, apply)
	if isClient and isClient() then
		sendClientCommand(character, PP.COMMAND_MODULE, command, args)
	else
		apply()
	end
end

function PP.requestLandingHurt(character, speed)
	sendOrApply(character, "landing", { speed = speed }, function() PP.applyLanding(character, speed) end)
end

function PP.requestEnduranceLoss(character, amount)
	sendOrApply(character, "effects", { scrapes = 0, endurance = amount }, function() PP.applyEffects(character, 0, amount) end)
end

function PP.requestZombieHit(character, standing)
	sendOrApply(character, "zombieHit", { standing = standing and true or false },
		function() PP.applyZombieHit(character, standing) end)
end

-- Red text above the character's head (vanilla HaloTextHelper.addBadText).
function PP.sayBad(playerObj, key)
	if playerObj and HaloTextHelper and HaloTextHelper.addBadText then
		pcall(HaloTextHelper.addBadText, playerObj, PP.text(key))
	end
end

PP.log("core loaded v" .. PP.VERSION)
