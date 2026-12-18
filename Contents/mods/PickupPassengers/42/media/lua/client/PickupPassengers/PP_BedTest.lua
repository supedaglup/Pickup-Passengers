--[[
	Pickup Passengers - TEST ONLY (v0.3.2-test)

	Answers one question before the "stand up in the bed" feature is built:
	can a normal (on-foot) player be held on a truck bed, standing or sitting
	on the bed wall facing inward, and still aim and fire?

	Use it from the debug Lua console while standing next to a STOPPED pickup:
		PickupPassengers.testBed("stand")         stand in the middle of the bed
		PickupPassengers.testBed("sit", "left")   sit on the left wall, facing in
		PickupPassengers.testBed("sit", "right")  sit on the right wall, facing in
		PickupPassengers.testBed("stop")          climb back down
	Optional: a number after the side changes the height, e.g.
		PickupPassengers.testBed("stand", nil, 0.4)
	Lines starting with [PickupPassengers] bedtest go to console.txt.
]]

PickupPassengers = PickupPassengers or {}
local PP = PickupPassengers
local try = PP.try

local T = { on = false }
PP._bedTest = T

local vIn, vOut = Vector3f.new(), Vector3f.new()

local function log(msg)
	print("[PickupPassengers] bedtest: " .. tostring(msg))
end

-- Local truck position (same units as the seat offsets in the vehicle script)
-- to world x, y, z.
local function toWorld(v, lx, ly, lz)
	vIn:set(lx, ly, lz)
	local w = v:getWorldPos(vIn, vOut)
	return w:x(), w:y(), w:z()
end

local function setVars(p, on)
	if on then
		p:setVariable("PP_BedWallSit", true)
		p:setVariable("PP_BedSitOk", true)
	else
		try(p, "clearVariable", "PP_BedWallSit")
		try(p, "clearVariable", "PP_BedSitOk")
	end
end

local function hold()
	local p, v = T.player, T.vehicle
	if not p or not v or p:isDead() or p:getVehicle() then
		PP.testBed("stop")
		return
	end

	-- Did the game move us since the last tick? (gravity, truck pushing us)
	if T.lastX then
		local dz = T.lastZ - p:getZ()
		local dxy = math.abs(T.lastX - p:getX()) + math.abs(T.lastY - p:getY())
		if dz > T.maxDrop then T.maxDrop = dz end
		if dxy > T.maxPush then T.maxPush = dxy end
	end

	local x, y = toWorld(v, T.lx, 0, T.lz)
	local z = v:getZ() + T.height
	p:setX(x) p:setY(y) p:setZ(z)
	try(p, "setLx", x) try(p, "setLy", y) try(p, "setLz", z)
	T.lastX, T.lastY, T.lastZ = x, y, z

	if T.mode == "sit" then
		local cx, cy = toWorld(v, 0, 0, T.lz)
		-- face the middle of the bed: a point past the centre line
		p:faceLocationF(cx + (cx - x), cy + (cy - y))
		setVars(p, true)
	end

	T.ticks = T.ticks + 1
	if T.ticks % 120 == 0 then
		log(string.format("ticks=%d mode=%s maxDrop=%.3f maxPush=%.3f z=%.3f truckZ=%.3f aiming=%s speed=%.1f",
			T.ticks, T.mode, T.maxDrop, T.maxPush, p:getZ(), v:getZ(),
			tostring(p:isAiming()), v:getCurrentSpeedKmHour()))
		T.maxDrop, T.maxPush = 0, 0
	end
end

function PP.testBed(mode, side, height)
	local p = getPlayer()
	if not p then return end

	if mode == "stop" then
		if T.on then
			Events.OnTick.Remove(hold)
			T.on = false
			setVars(p, false)
			try(p, "setIgnoreMovement", false)
			local v = T.vehicle
			if v then
				local ex, ey = PP.getAreaWorldPos(v, "TruckBedExitLeft")
				if ex then p:setX(ex) p:setY(ey) try(p, "setLx", ex) try(p, "setLy", ey) end
				p:setZ(v:getZ()) try(p, "setLz", v:getZ())
			end
			log("stopped after " .. tostring(T.ticks) .. " ticks")
		end
		return
	end

	if p:getVehicle() then log("get out of the truck first") return end
	local v = p:getNearVehicle()
	if not v and ISVehicleMenu.getVehicleToInteractWith then
		v = ISVehicleMenu.getVehicleToInteractWith(p)
	end
	if not v or not v:getPassengerPosition(2, "inside") then
		log("stand right next to a pickup first")
		return
	end
	if T.on then Events.OnTick.Remove(hold) end

	-- Use the left bed seat's spot as a reference for the bed's length/height.
	local seatPos = v:getPassengerPosition(2, "inside"):getOffset()
	local _, _, seatZ = toWorld(v, seatPos:x(), seatPos:y(), seatPos:z())
	local seatHeight = seatZ - v:getZ()
	log(string.format("truck=%s seatOffset=(%.3f, %.3f, %.3f) seatHeight=%.3f",
		tostring(v:getScript():getFullName()), seatPos:x(), seatPos:y(), seatPos:z(), seatHeight))

	T.mode = (mode == "sit") and "sit" or "stand"
	T.lz = seatPos:z()
	if T.mode == "sit" then
		T.lx = (side == "right") and -0.36 or 0.36
	else
		T.lx = 0
	end
	if type(height) == "number" then
		T.height = height
	elseif seatHeight > 0.05 and seatHeight < 0.8 then
		T.height = seatHeight
	else
		T.height = 0.35
	end
	T.player, T.vehicle = p, v
	T.ticks, T.maxDrop, T.maxPush = 0, 0, 0
	T.lastX, T.lastY, T.lastZ = nil, nil, nil
	if T.mode == "sit" then try(p, "setIgnoreMovement", true) end
	setVars(p, false)
	T.on = true
	Events.OnTick.Add(hold)
	log("started mode=" .. T.mode .. " side=" .. tostring(side) .. " height=" .. tostring(T.height))
end

-- Right-click menu entries, so the test needs no typing.
local function onFillMenu(playerNum, context, worldobjects, test)
	if test then return true end
	local p = getSpecificPlayer(playerNum)
	if not p or p:getVehicle() then return end
	if T.on then
		context:addOption("[TEST] Get down from truck bed", "stop", PP.testBed)
		return
	end
	local v = p:getNearVehicle()
	if not v and ISVehicleMenu.getVehicleToInteractWith then
		v = ISVehicleMenu.getVehicleToInteractWith(p)
	end
	local info = v and PP.getInfo(v)
	if not info or not info.hasBed then return end
	context:addOption("[TEST] Stand in truck bed (free, can aim)", "stand", PP.testBed)
	context:addOption("[TEST] Sit on LEFT bed wall, facing in", "sit", PP.testBed, "left")
	context:addOption("[TEST] Sit on RIGHT bed wall, facing in", "sit", PP.testBed, "right")
end
Events.OnFillWorldObjectContextMenu.Add(onFillMenu)
log("test tools loaded (right-click next to a pickup)")
