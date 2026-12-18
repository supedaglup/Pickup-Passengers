--[[
	Pickup Passengers - riding ON the truck bed (v0.4.0)

	B42 vehicle seats always face forward in a car-seat pose and never let a
	passenger stand or fire (tested in game). So a bed rider is NOT a vehicle
	passenger: they stay a normal on-foot player, and this file keeps them on
	the bed every frame, carried along with the truck.

	  Sitting:  on the left or right bed wall, facing inward, using the game's
	            own chair animation (see AnimSets/player/idle/PP_BedWallSit.xml).
	  Standing: in the bed; aim and fire like on foot. Aiming while sitting
	            stands you up. Standing in a moving truck can cost your footing.
	  Leaving:  hop out over the left or right side (or jump out while moving).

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
	if not r.standing then
		-- face the middle of the bed (a point just past the centre line)
		p:faceLocationF(cx + (cx - x), cy + (cy - y))
	end
	return true
end

-- Standing in the bed: no shoving or stomping (a zombie on the ground is out
-- of reach from up here), and with a gun in hand you stay aimed, so a click
-- always fires. Same calls the game uses in its tutorial and for fishing.
local function holdingGun(p)
	local w = p:getPrimaryHandItem()
	return w ~= nil and instanceof(w, "HandWeapon") and w:isRanged()
end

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
	if not r.standing then
		-- lower the gun, and do not stand straight back up from the aim
		try(p, "setIsAiming", false)
		r.noStandUntil = math.max(r.noStandUntil or 0, getTimestampMs() + 800)
	end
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

-- Leave the bed over a side ("left"/"right"); forced = thrown out.
function R.dismount(p, side, forced)
	local r = R.get(p)
	if not r then return end
	local v = r.vehicle
	local speed = 0
	if v and v:getScript() then speed = math.abs(v:getCurrentSpeedKmHour()) end

	if not forced and speed > 3 then
		if not PP.option("AllowBailOutWhileMoving") or speed > PP.option("BailOutMaxSpeed") then
			PP.sayBad(p, "IGUI_PP_TooFast")
			return
		end
	end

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
			if i > 1 and not forced then PP.sayBad(p, "IGUI_PP_SideBlocked") end
			landed = true
			break
		end
	end
	if not landed then
		local x, y = PP.getAreaWorldPos(v, spots[1])
		if x then placeAt(p, x, y, groundZ) end
	end

	if speed >= 5 then
		try(p, "setBumpType", "stagger")
		try(p, "setVariable", "BumpDone", false)
		try(p, "setVariable", "BumpFall", speed >= 20)
		try(p, "setVariable", "BumpFallType", "pushedFront")
		PP.requestLandingHurt(p, speed)
	end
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
	PP.sayBad(p, "IGUI_PP_LostFooting")
	PP.requestEnduranceLoss(p, severe and 0.10 or 0.03)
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
	-- Aiming while sitting stands you up (unless you just fell).
	if not r.standing and p:isAiming() then
		if now >= r.noStandUntil then R.setStanding(p, true) end
	end

	if not hold(r) then R.dismount(p, r.side, true) return end
	if r.standing then
		setShove(p, false)
		if holdingGun(p) and not p:isAiming() then try(p, "setIsAiming", true) end
	end

	local speed = math.abs(v:getCurrentSpeedKmHour())
	local drop = r.lastSpeed - speed
	r.n = (r.n or 0) + 1
	if r.n % 120 == 1 then
		PP.log(string.format("ride: side=%s standing=%s z=%.3f truckZ=%.3f falling=%s fallTime=%s aiming=%s speed=%.1f",
			r.side, tostring(r.standing), p:getZ(), v:getZ(), tostring(try(p, "isbFalling")),
			tostring(try(p, "getFallTime")), tostring(p:isAiming()), speed))
	end
	r.lastSpeed = speed
	if not r.standing or not PP.option("StumbleEnabled") then return end

	if drop >= PP.option("CrashThreshold") then
		loseFooting(r, true)
		if PP.option("ThrownOnCrash") and speed + drop >= 30 then
			PP.sayBad(p, "IGUI_PP_ThrownOut")
			R.dismount(p, ZombRand(2) == 1 and "right" or "left", true)
		end
		return
	end

	if now < r.nextCheck then return end
	r.nextCheck = now + CHECK_MS
	local stumbleSpeed = PP.option("StumbleSpeed")
	if speed <= stumbleSpeed then return end
	local chance = (speed - stumbleSpeed) * 0.3
	if try(v, "isDoingOffroad") == true then chance = chance * 3 end
	if chance > 25 then chance = 25 end
	if ZombRand(100) < chance then loseFooting(r, false) end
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

local function onFillMenu(playerNum, context, worldobjects, test)
	if test then return true end
	local p = getSpecificPlayer(playerNum)
	local r = R.get(p)
	if not r then return end
	local v = r.vehicle
	local moving = math.abs(v:getCurrentSpeedKmHour()) > 3

	if r.standing then
		context:addOptionOnTop(PP.text("ContextMenu_PP_SitOnWall"), p, R.setStanding, false)
	else
		context:addOptionOnTop(PP.text("ContextMenu_PP_StandUp"), p, R.setStanding, true)
	end
	context:addOption(PP.text("ContextMenu_PP_MoveOtherSide"), p, R.moveOtherSide)
	local leftKey = moving and "ContextMenu_PP_JumpOutLeft" or "ContextMenu_PP_HopOutLeft"
	local rightKey = moving and "ContextMenu_PP_JumpOutRight" or "ContextMenu_PP_HopOutRight"
	context:addOption(PP.text(leftKey), p, R.dismount, "left", false)
	context:addOption(PP.text(rightKey), p, R.dismount, "right", false)
end
Events.OnFillWorldObjectContextMenu.Add(onFillMenu)

-- Safety net that never needs the right-click menu: the interact key (E by
-- default) sits you down when standing, and hops you off when sitting.
Events.OnKeyPressed.Add(function(key)
	local p = getPlayer()
	local r = R.get(p)
	if not r then return end
	if getTimestampMs() - r.mountedAt < 1000 then return end -- same press that climbed on
	if key ~= getCore():getKey("Interact") then return end
	if r.standing then R.setStanding(p, false) else R.dismount(p, r.side, false) end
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
	if speed > 3 then return refuse(p, "truck is moving " .. tostring(speed), "IGUI_PP_TooFast") end
	if not wallOffset(v, side) then return refuse(p, "no bed seat found for side " .. tostring(side)) end
	if R.sideTaken(v, side, p) then return refuse(p, "side taken", "IGUI_PP_SideTaken") end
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
