--[[
	Pickup Passengers - riding ON the truck bed (v0.4.0)

	B42 vehicle seats always face forward in a car-seat pose and never let a
	passenger stand or fire (tested in game). So a bed rider is NOT a vehicle
	passenger: they stay a normal on-foot player, and this file keeps them on
	the bed every frame, carried along with the truck.

	  Sitting:  on the left or right bed wall, facing inward, using the game's
	            own chair animation (see AnimSets/player/idle/PP_BedWallSit.xml).
	  Standing: hold aim and you stand up in the bed to shoot; let go and you
	            sit back down. Standing in a moving truck can cost your footing.
	  Leaving:  hop out over the left or right side (or jump out while moving).
	  Zombies:  riders are never attacked up on the bed. When zombies bang on
	            the stopped or slow truck (they walk up to the bed and bang on it),
	            each bang can knock riders off, onto the ground beside it.

	Heights and spots are tuned in TUNE below.
]]

PickupPassengers = PickupPassengers or {}
local PP = PickupPassengers
local try = PP.try

-- Heights are in floor levels above the truck. Measured in game (42.23,
-- Chevalier pickup): the bed seat spot is 0.050 above the truck. Riders held
-- at 0.060 (sitting) and 0.035 (standing) were about half a metre too low,
-- sunk into the bed. Tuned in game with Raise/Lower: 0.28 looks right for
-- both sitting on the wall and standing on the bed floor.
local TUNE = {
	sitHeight   = 0.28, -- sitting on the wall
	standHeight = 0.28, -- standing in the bed
	minAbove    = 0.010, -- never lower than this above the truck
	standInset  = 0.55,  -- standing spot: this fraction of the way to the wall
}
PP.rideTune = TUNE

local R = { riders = {} } -- [playerNum] = { vehicle, side, standing, ... }
PP.ride = R

local vIn, vOut = Vector3f.new(), Vector3f.new()

local function toWorld(v, lx, ly, lz)
	vIn:set(lx, ly, lz)
	local w = v:getWorldPos(vIn, vOut)
	return w:x(), w:y(), w:z()
end

local function sideLabel(side) return (side == "right") and "Right" or "Left" end
local function otherSide(side) return (side == "right") and "left" or "right" end

-- The bed seat for a side ("left"/"right"), from the vehicle script.
local function seatFor(v, side)
	local info = PP.getInfo(v)
	if not info or not info.hasBed then return nil end
	for _, seat in ipairs(info.bedSeats) do
		if info.label[seat] == sideLabel(side) then return seat end
	end
	return nil
end

-- Local (truck) position of a side's wall spot: the bed seat's inside
-- position, which sits at the bed wall.
local function wallOffset(v, side)
	local seat = seatFor(v, side)
	if not seat then return nil end
	local pos = v:getPassengerPosition(seat, "inside")
	if not pos then return nil end
	local o = pos:getOffset()
	return o:x(), o:y(), o:z()
end

function R.get(p)
	return p and R.riders[p:getPlayerNum()]
end

function R.isRiding(p)
	return R.get(p) ~= nil
end

local function setSitVars(p, on)
	if on then
		p:setVariable("PP_BedWallSit", true)
		p:setVariable("PP_BedSitOk", true)
	else
		try(p, "clearVariable", "PP_BedWallSit")
		try(p, "clearVariable", "PP_BedSitOk")
	end
end

-- There is no floor under a rider, so the game wants them to fall. Clear
-- its falling state every time we put them back (same calls the Basements
-- mod uses); this also means no fall damage when they get off.
local function noFall(p)
	try(p, "setbFalling", false)
	try(p, "setFallTime", 0)
	try(p, "setLastFallSpeed", 0)
end

local function placeAt(p, x, y, z)
	p:setX(x) p:setY(y) p:setZ(z)
	try(p, "setLx", x) try(p, "setLy", y) try(p, "setLz", z)
	noFall(p)
end

-- Is someone (local or online) already on that side of this truck?
function R.sideTaken(v, side, exceptPlayer)
	for _, r in pairs(R.riders) do
		if r.vehicle == v and r.side == side and r.player ~= exceptPlayer then return true end
	end
	local ox, oy, oz = wallOffset(v, side)
	if not ox then return true end
	local x, y = toWorld(v, ox, oy, oz)
	local online = getOnlinePlayers and getOnlinePlayers()
	if online then
		for i = 0, online:size() - 1 do
			local o = online:get(i)
			if o ~= exceptPlayer and not o:getVehicle()
				and math.abs(o:getX() - x) + math.abs(o:getY() - y) < 0.5
				and o:getZ() - v:getZ() > 0.005 then
				return true
			end
		end
	end
	return false
end

-- Where this rider should be right now.
local function targetFor(r)
	local v = r.vehicle
	local ox, oy, oz = wallOffset(v, r.side)
	if not ox then return nil end
	if r.standing then ox = ox * TUNE.standInset end
	local x, y, z = toWorld(v, ox, oy, oz)
	-- the wall spot is 0.050 above the truck; keep the truck's tilt
	z = z - 0.050 + (r.standing and TUNE.standHeight or TUNE.sitHeight)
	local minZ = v:getZ() + TUNE.minAbove
	if z < minZ then z = minZ end
	local cx, cy = toWorld(v, 0, oy, oz)
	return x, y, z, cx, cy
end

local function hold(r)
	local x, y, z, cx, cy = targetFor(r)
	if not x then return false end
	local p = r.player
	placeAt(p, x, y, z)
	-- Face the middle of the bed (a point just past the centre line), except
	-- while doing something (smashing the rear window turns you to the truck).
	if not r.standing and not ISTimedActionQueue.isPlayerDoingAction(p) then
		p:faceLocationF(cx + (cx - x), cy + (cy - y))
	end
	return true
end

-- Standing in the bed: no shoving or stomping, because a zombie on the
-- ground is out of reach from up here (the game's tutorial uses this call).
local function setShove(p, allowed)
	try(p, "setAuthorizeShoveStomp", allowed)
end

function R.setStanding(p, standing)
	local r = R.get(p)
	if not r then return end
	r.standing = standing and true or false
	setSitVars(p, not r.standing)
	try(p, "setIgnoreMovement", not r.standing)
	setShove(p, not r.standing)
	hold(r)
end

function R.mount(p, v, side)
	if not p or not v then return end
	if p:getVehicle() then PP.log("mount refused: player is inside a vehicle") return end
	if not wallOffset(v, side) then PP.log("mount refused: no bed seat for side " .. tostring(side)) return end
	if R.sideTaken(v, side, p) then
		PP.log("mount refused: side taken")
		PP.sayBad(p, "IGUI_PP_SideTaken")
		return
	end
	R.riders[p:getPlayerNum()] = {
		player = p, vehicle = v, side = side, standing = false,
		lastSpeed = 0, nextCheck = 0, noStandUntil = 0, mountedAt = getTimestampMs(),
	}
	try(p, "playSound", "VehicleChangeSeat")
	R.setStanding(p, false)
	PP.log("anti-fall calls available: setbFalling=" .. tostring(p.setbFalling ~= nil)
		.. " setFallTime=" .. tostring(p.setFallTime ~= nil) .. " setLastFallSpeed=" .. tostring(p.setLastFallSpeed ~= nil))
	PP.log("riding on the " .. side .. " bed wall of " .. tostring(v:getScript():getFullName()))
end

-- Leave the bed over a side ("left"/"right"); forced = thrown or dragged
-- out; knockDown = land on the ground (dragged off by a zombie).
function R.dismount(p, side, forced, knockDown)
	local r = R.get(p)
	if not r then return end
	local v = r.vehicle
	local speed = 0
	if v and v:getScript() then speed = math.abs(v:getCurrentSpeedKmHour()) end

	-- Jumping out is allowed at any speed; the landing hurts more the faster
	-- the truck goes (see below).

	R.riders[p:getPlayerNum()] = nil
	setSitVars(p, false)
	try(p, "setIgnoreMovement", false)
	try(p, "setAuthorizeShoveStomp", true)

	if not v or not v:getScript() then return end
	-- Land on the chosen side, else the other side, else behind the tailgate.
	local spots = {
		side == "right" and PP.EXIT_AREA_RIGHT or PP.EXIT_AREA_LEFT,
		side == "right" and PP.EXIT_AREA_LEFT or PP.EXIT_AREA_RIGHT,
	}
	local seat = seatFor(v, r.side)
	local tail = seat and v:getPassengerArea(seat)
	if tail then table.insert(spots, tail) end
	local groundZ = math.floor(v:getZ() + 0.1)
	local fromSq = getCell():getGridSquare(p:getX(), p:getY(), groundZ)
	local landed = false
	for i, area in ipairs(spots) do
		local x, y = PP.getAreaWorldPos(v, area)
		local sq = x and getCell():getGridSquare(x, y, groundZ)
		if sq and not try(sq, "isSolid") and not try(sq, "isSolidTrans")
			and not (fromSq and fromSq ~= sq and try(fromSq, "isBlockedTo", sq) == true)
			and (try(sq, "getVehicleContainer") == nil or try(sq, "getVehicleContainer") == v) then
			placeAt(p, x, y, groundZ)
			landed = true
			break
		end
	end
	if not landed then
		local x, y = PP.getAreaWorldPos(v, spots[1])
		if x then placeAt(p, x, y, groundZ) end
	end

	if knockDown then
		-- Pulled backwards off the wall: face the truck and fall on your back
		-- ("pushedFront" plays Bob_StumbleBackFall).
		p:faceLocationF(v:getX(), v:getY())
		try(p, "setBumpType", "stagger")
		try(p, "setVariable", "BumpDone", false)
		try(p, "setVariable", "BumpFall", true)
		try(p, "setVariable", "BumpFallType", "pushedFront")
		if speed >= 5 then PP.requestLandingHurt(p, speed) end
	elseif speed >= 5 then
		try(p, "setBumpType", "stagger")
		try(p, "setVariable", "BumpDone", false)
		try(p, "setVariable", "BumpFall", speed >= 20)
		try(p, "setVariable", "BumpFallType", "pushedFront")
		PP.requestLandingHurt(p, speed)
	end
end

-- Stop riding without moving the player (they are crawling into the cabin).
function R.release(p)
	if not R.get(p) then return end
	R.riders[p:getPlayerNum()] = nil
	setSitVars(p, false)
	try(p, "setIgnoreMovement", false)
	try(p, "setAuthorizeShoveStomp", true)
end

function R.moveOtherSide(p)
	local r = R.get(p)
	if not r then return end
	local side = otherSide(r.side)
	if R.sideTaken(r.vehicle, side, p) then
		PP.sayBad(p, "IGUI_PP_SideTaken")
		return
	end
	r.side = side
	hold(r)
end

---------------------------------------------------------------------------
-- Every frame: keep riders on the bed; balance while standing
---------------------------------------------------------------------------

local CHECK_MS = 1000

local function loseFooting(r, severe)
	local p = r.player
	R.setStanding(p, false)
	r.noStandUntil = getTimestampMs() + 2500
	PP.requestEnduranceLoss(p, severe and 0.10 or 0.03)
end

-- Zombies (v0.5.2): bed riders are never attacked directly (no timer, no
-- scratches or bites up on the bed). Zombies attack the TRUCK, and each bang
-- on it can knock bed riders off:
--   - Zombies after a bed rider walk to the bed next to them and bang on the
--     truck with the vanilla door-bang animation, even with nobody in the
--     cab. That is PP_ZombieBang.lua; it calls R.onTruckBang for each bang.
--   - Vanilla zombies after someone sitting INSIDE the truck bang on it too
--     (their "attackvehicle" state, sound ZombieThumpVehicle). Those bangs
--     are seen by their sound here (R.zombieContact).
--   - Each bang (or player hit, PP_BedHits.lua) on a stopped or slow truck
--     gives each rider a knock-off chance (R.knockChance, v0.5.5):
--       base       KnockOffChance % (default 15) with the truck stopped,
--                  falling steadily to 0 % at ZombieGrabSpeed
--       sitting    x 1
--       standing, truck stopped   x 0.5 (feet planted, holding on)
--       standing, truck moving    x 2   (already off balance)
--     A rider knocked off lands on their back on the side they sat on.
local SCAN_MS = 250
local SCAN_RANGE = 3.5      -- tiles from the truck's centre
local DOOR_BANG_MS = 1700   -- one loop of the zombie door-bang animation (about)
local THUMP_SOUNDS = { "ZombieThumpVehicle", "ZombieThumpVehicleWindow" }

local MOVING_KMH = 0.5
local STAND_STILL_FACTOR = 0.5
local STAND_MOVING_FACTOR = 2

-- Base knock-off chance (%) for one hit: full when stopped, down to 0 at the
-- ZombieGrabSpeed limit (a zombie can hardly shake someone off a moving truck).
function R.grabChance(v)
	local base = tonumber(PP.option("KnockOffChance")) or 15
	local limit = tonumber(PP.option("ZombieGrabSpeed")) or 8
	local speed = v and math.abs(v:getCurrentSpeedKmHour()) or 0
	if limit <= 0 then return speed < MOVING_KMH and base or 0 end
	local scale = 1 - math.min(speed, limit) / limit
	return base * scale
end

-- This rider's chance (%) for one hit, with how they ride.
function R.knockChance(r)
	local v = r.vehicle
	local chance = R.grabChance(v)
	if r.standing then
		local speed = v and math.abs(v:getCurrentSpeedKmHour()) or 0
		chance = chance * (speed < MOVING_KMH and STAND_STILL_FACTOR or STAND_MOVING_FACTOR)
	end
	return math.min(100, chance)
end

local function nearestSide(v, x, y)
	local lx, ly = PP.getAreaWorldPos(v, PP.EXIT_AREA_LEFT)
	local rx, ry = PP.getAreaWorldPos(v, PP.EXIT_AREA_RIGHT)
	if not lx or not rx then return "left" end
	local dl = (lx - x) ^ 2 + (ly - y) ^ 2
	local dr = (rx - x) ^ 2 + (ry - y) ^ 2
	return dl <= dr and "left" or "right"
end
R.nearestSide = nearestSide

-- Something at (x, y) hit this rider's truck (a zombie bang or a player's
-- melee hit). Returns true if knocked off. (x, y) is not used: the rider
-- falls off on the side they sit on.
function R.onTruckBang(r, x, y)
	if not r or not PP.option("ZombieGrab") then return false end
	local p, v = r.player, r.vehicle
	if not v or getTimestampMs() - r.mountedAt < 1500 then return false end
	local speed = math.abs(v:getCurrentSpeedKmHour())
	if speed > PP.option("ZombieGrabSpeed") then return false end
	if not r.loggedBang then
		r.loggedBang = true
		PP.log(string.format("truck hit while riding (speed=%.1f, standing=%s, knock-off chance=%.1f%%)",
			speed, tostring(r.standing), R.knockChance(r)))
	end
	if ZombRand(1000) < R.knockChance(r) * 10 then
		PP.log("knocked off the bed by a hit on the truck")
		R.dismount(p, r.side, true, true)
		return true
	end
	return false
end

local function playingThump(obj)
	local emitter = try(obj, "getEmitter")
	if not emitter then return false end
	for _, name in ipairs(THUMP_SOUNDS) do
		if try(emitter, "isPlaying", name) == true then return true end
	end
	return false
end

-- The game's attack-vehicle state, if Lua can see it.
local attackState = nil
local function attackVehicleState()
	if attackState == nil then
		attackState = false
		if AttackVehicleState and AttackVehicleState.instance then
			local ok, s = pcall(AttackVehicleState.instance)
			if ok and s then attackState = s end
		end
	end
	return attackState or nil
end

-- Is this zombie in vanilla's attack-a-vehicle state?
local function inAttackState(z)
	local st = attackVehicleState()
	if st and try(z, "isCurrentState", st) == true then return true end
	return try(z, "getVariableBoolean", "bAttackVehicle") == true
end

-- One of the mod's own bangs (PP_ZombieBang.lua): not counted here.
local function modBang(z)
	return try(z, "getBumpType") == "PP_TruckBang"
end

local function zombiesAt(v)
	local vx, vy = v:getX(), v:getY()
	local gz = math.floor(v:getZ() + 0.1)
	local cell = getCell()
	local r = math.ceil(SCAN_RANGE)
	local found = {}
	for dx = -r, r do
		for dy = -r, r do
			local sq = cell:getGridSquare(math.floor(vx) + dx, math.floor(vy) + dy, gz)
			local objs = sq and sq:getMovingObjects()
			if objs then
				for i = 0, objs:size() - 1 do
					local o = objs:get(i)
					if instanceof(o, "IsoZombie") and not o:isDead()
						and (o:getX() - vx) ^ 2 + (o:getY() - vy) ^ 2 <= SCAN_RANGE * SCAN_RANGE then
						table.insert(found, o)
					end
				end
			end
		end
	end
	return found
end

-- Vanilla bangs (zombies after someone inside the truck) since the last call.
local function vanillaBangs(r, v, now)
	local bangs = {}
	r.thumping = r.thumping or {}
	local still = {}
	for _, z in ipairs(r.zombies) do
		if not modBang(z) and playingThump(z) then
			if not r.thumping[z] then
				table.insert(bangs, z)
				r.seenThump = true
			end
			still[z] = true
		end
	end
	r.thumping = still
	if r.seenThump then return bangs end

	-- No bang sound seen yet: zombies in the attack state bang at the pace of
	-- the door-bang animation.
	r.attackSince = r.attackSince or {}
	local since = {}
	for _, z in ipairs(r.zombies) do
		local target = try(z, "getTarget")
		if not modBang(z) and inAttackState(z) and target and try(target, "getVehicle") == v then
			since[z] = r.attackSince[z] or now
			if now - since[z] >= DOOR_BANG_MS then
				since[z] = now
				table.insert(bangs, z)
				if not r.loggedFallback then
					r.loggedFallback = true
					PP.log("zombie is attacking the truck but its bang sound can't be seen; counting one bang per "
						.. DOOR_BANG_MS .. " ms")
				end
			end
		end
	end
	r.attackSince = since
	return bangs
end

-- Vanilla attacks on the truck. Returns true when the rider was knocked off.
function R.zombieContact(r, speed, now)
	if not PP.option("ZombieGrab") then return false end
	local v = r.vehicle
	if now >= (r.nextScan or 0) then
		r.nextScan = now + SCAN_MS
		r.zombies = zombiesAt(v)
	end
	if not r.zombies or #r.zombies == 0 then return false end
	for _, z in ipairs(vanillaBangs(r, v, now)) do
		if R.onTruckBang(r, z:getX(), z:getY()) then return true end
	end
	return false
end

local function update(p)
	local r = R.get(p)
	if not r then return end
	local v = r.vehicle
	if p:isDead() or p:getVehicle() or not v or not v:getScript()
		or try(v, "isRemovedFromWorld") == true then
		R.riders[p:getPlayerNum()] = nil
		setSitVars(p, false)
		try(p, "setIgnoreMovement", false)
		try(p, "setAuthorizeShoveStomp", true)
		return
	end

	local now = getTimestampMs()
	-- Aim to stand, let go to sit (like Rideable Truckbed). The aim button is
	-- also read directly, in case the game ignores it while sitting; a short
	-- right-click (the menu) does not count.
	local aimHeld = p:isAiming() or isMouseButtonDown(1)
		or isKeyDown(getCore():getKey("Aim"))
	if aimHeld then
		r.aimSince = r.aimSince or now
		r.freeSince = nil
	else
		r.aimSince = nil
		r.freeSince = r.freeSince or now
	end
	if not r.standing then
		if aimHeld and now - r.aimSince >= 200 and now >= r.noStandUntil then
			R.setStanding(p, true)
		end
	elseif not aimHeld and now - r.freeSince >= 400 then
		R.setStanding(p, false)
	end

	if not hold(r) then R.dismount(p, r.side, true) return end
	-- Movement is locked while sitting, except during an action (it may need
	-- to turn you, e.g. to smash the rear window). The hold keeps you in place.
	local busy = ISTimedActionQueue.isPlayerDoingAction(p)
	if not r.standing then try(p, "setIgnoreMovement", not busy) end
	if r.standing then
		setShove(p, false)
		-- still holding the aim button but the game has not started aiming
		if aimHeld and not p:isAiming() then try(p, "setIsAiming", true) end
	end

	local speed = math.abs(v:getCurrentSpeedKmHour())
	if R.zombieContact(r, speed, now) then return end
	local drop = r.lastSpeed - speed
	r.n = (r.n or 0) + 1
	if r.n % 120 == 1 then
		PP.log(string.format("ride: side=%s standing=%s z=%.3f truckZ=%.3f falling=%s fallTime=%s aiming=%s speed=%.1f",
			r.side, tostring(r.standing), p:getZ(), v:getZ(), tostring(try(p, "isbFalling")),
			tostring(try(p, "getFallTime")), tostring(p:isAiming()), speed))
	end
	r.lastSpeed = speed
	if not r.standing or not PP.option("StumbleEnabled") then return end

	-- Bumps and crashes can throw a standing rider off the truck (on their own
	-- side, landing hurts by speed), not just sit them down: BumpFallOffChance
	-- % of the stumbles, twice that in a crash.
	local fallOff = tonumber(PP.option("BumpFallOffChance")) or 20
	if drop >= PP.option("CrashThreshold") then
		if (PP.option("ThrownOnCrash") and speed + drop >= 30) or ZombRand(100) < fallOff * 2 then
			PP.log("thrown off the bed in a crash")
			R.dismount(p, r.side, true, true)
			return
		end
		loseFooting(r, true)
		return
	end

	if now < r.nextCheck then return end
	r.nextCheck = now + CHECK_MS
	local stumbleSpeed = PP.option("StumbleSpeed")
	if speed <= stumbleSpeed then return end
	local chance = (speed - stumbleSpeed) * 0.3
	if try(v, "isDoingOffroad") == true then chance = chance * 3 end
	if chance > 25 then chance = 25 end
	if ZombRand(100) < chance then
		if ZombRand(100) < fallOff then
			PP.log("thrown off the bed by a bump")
			R.dismount(p, r.side, true, true)
			return
		end
		loseFooting(r, false)
	end
end

local reported = {}
local function safe(where, fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok and not reported[where] then
		reported[where] = true
		PP.log("ride error in " .. where .. ": " .. tostring(err))
	end
end

Events.OnPlayerUpdate.Add(function(p)
	if p and p:isLocalPlayer() then safe("update", update, p) end
end)

-- Again just before drawing, so riders do not lag behind a fast truck.
Events.OnRenderTick.Add(function()
	for _, r in pairs(R.riders) do
		if r.vehicle and r.vehicle:getScript() then safe("render", hold, r) end
	end
end)

---------------------------------------------------------------------------
-- Right-click menu while riding
---------------------------------------------------------------------------

-- Options for a rider: { text, iconName, func, arg1, arg2, arg3 }.
-- Used by the right-click menu below and the V radial menu (PP_Menu.lua).
function R.menuOptions(p)
	local r = R.get(p)
	if not r then return {} end
	local v = r.vehicle
	local moving = math.abs(v:getCurrentSpeedKmHour()) > 3
	local options = {}
	-- Out over the wall you sit on (same as the interact key)
	local outKey = moving and "ContextMenu_PP_JumpOut" or "ContextMenu_PP_HopOut"
	local outIcon = (r.side == "right") and "hopout_right" or "hopout_left"
	table.insert(options, { PP.text(outKey), outIcon, R.dismount, p, r.side, false })
	if PP.crawl then
		for _, opt in ipairs(PP.crawl.optionsFromBed(p, v)) do table.insert(options, opt) end
	end
	if not R.sideTaken(v, otherSide(r.side), p) then
		table.insert(options, { PP.text("ContextMenu_PP_MoveOtherSide"), "switch_bed", R.moveOtherSide, p })
	end
	return options
end

local function onFillMenu(playerNum, context, worldobjects, test)
	if test then return true end
	local p = getSpecificPlayer(playerNum)
	if not R.get(p) then return end
	for _, opt in ipairs(R.menuOptions(p)) do
		context:addOption(opt[1], opt[4], opt[3], opt[5], opt[6])
	end
end
Events.OnFillWorldObjectContextMenu.Add(onFillMenu)

-- The interact key (E by default) hops you off over your side, so getting
-- off never depends on the right-click menu.
Events.OnKeyPressed.Add(function(key)
	local p = getPlayer()
	local r = R.get(p)
	if not r then return end
	if getTimestampMs() - r.mountedAt < 1000 then return end -- same press that climbed on
	if key ~= getCore():getKey("Interact") then return end
	R.dismount(p, r.side, false)
end)

---------------------------------------------------------------------------
-- Getting on: walk to the tailgate, then climb onto the wall
---------------------------------------------------------------------------

local function refuse(p, why, textKey)
	PP.log("climb-in refused: " .. why)
	if textKey then PP.sayBad(p, textKey) end
end

local function walkAndMount(p, v, side)
	PP.log("climb-in requested: side=" .. tostring(side) .. " truck=" .. tostring(v:getScript():getFullName()))
	if R.isRiding(p) then return refuse(p, "already riding") end
	if p:getVehicle() then return refuse(p, "player is inside a vehicle") end
	local speed = math.abs(v:getCurrentSpeedKmHour())
	if speed > 3 then return refuse(p, "truck is moving " .. tostring(speed), "IGUI_PP_TruckMoving") end
	if not wallOffset(v, side) then return refuse(p, "no bed seat found for side " .. tostring(side)) end
	if R.sideTaken(v, side, p) then return refuse(p, "side taken", "IGUI_PP_SideTaken") end
	if PP.load and not PP.load.roomForRider(p, v) then return refuse(p, "bed too full", "IGUI_PP_NoRoomBed") end
	local seat = seatFor(v, side)
	-- Same walk the game uses for entering a seat (it worked for bed seats).
	local action = ISPathFindAction:pathToVehicleSeat(p, v, seat)
	action:setOnComplete(function()
		local ok, err = pcall(R.mount, p, v, side)
		if not ok then PP.log("climb-in error: " .. tostring(err)) end
	end)
	action:setOnFail(function()
		refuse(p, "could not walk to the tailgate", "IGUI_PP_BedBlocked")
	end)
	ISTimedActionQueue.add(action)
	PP.log("climb-in: walking to the tailgate of seat " .. tostring(seat))
end

function R.walkAndMount(p, v, side)
	local ok, err = pcall(walkAndMount, p, v, side)
	if not ok then PP.log("climb-in error: " .. tostring(err)) end
end

PP.log("bed ride (sit on wall / stand) loaded")

---------------------------------------------------------------------------
-- The game's "walk there first" actions (to a seat, a window, a container)
-- can never arrive while the mod holds a rider on the bed, so they would run
-- forever. Cancel them for riders; the mod's own options cover the bed.
---------------------------------------------------------------------------
local function cancelForRiders(actionClass)
	if not actionClass or not actionClass.isValid then return end
	local orig = actionClass.isValid
	actionClass.isValid = function(self)
		if self.character and R.isRiding(self.character) then return false end
		return orig(self)
	end
end
Events.OnGameStart.Add(function()
	cancelForRiders(ISPathFindAction)
	cancelForRiders(ISWalkToTimedAction)
end)
