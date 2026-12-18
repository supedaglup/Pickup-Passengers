--[[
	Pickup Passengers - zombies bang on the truck bed (v0.5.2)
	-----------------------------------------------------------
	Vanilla zombies only attack a vehicle when they are after someone sitting
	INSIDE it. A rider on the bed is an on-foot player up where no zombie can
	reach, so on their own zombies just crowd the truck. This file makes them
	attack the truck instead, right where the riders sit, even when nobody is
	in the cab:

	  1. Every truck with someone on its (open) bed has 4 "bang spots": beside
	     the left and right bed walls (where riders land when hopping out) and
	     behind the tailgate on each side. Spots on a side where someone sits
	     are taken first.
	  2. A zombie near the truck that is after a bed rider gets the nearest
	     free spot and walks there (zombie:pathToLocationF, as the Bandits mod
	     does).
	  3. At its spot it faces the rider and bangs on the truck: the vanilla
	     door-bang animation (Zombie_DoorBang), played through the zombie's
	     "bumped" state with BumpType = PP_TruckBang
	     (AnimSets/zombie/bumped/PP_TruckBang.xml, same method as Bandits).
	  4. When the bang lands (end of the animation, which sets the variable
	     PP_TruckBangHit), every player's game is told (server relay in MP):
	     the truck thumps (ZombieThumpVehicle) and each rider on it rolls to be
	     knocked off (PP_BedRide.lua, R.onTruckBang).

	Multiplayer: a zombie is run by one player's game. Only that game drives
	it (zombie:isRemoteZombie(), or else the nearest player, like Bandits), so
	this also works when the zombie is run by the driver's game.
	Above the ZombieGrabSpeed limit zombies are left alone.
]]

require "PickupPassengers/PP_Core"

local PP = PickupPassengers
local try = PP.try

local Z = { claims = {} } -- claims[zombie] = { v, spot, ... }
PP.bang = Z

local BANG = "PP_TruckBang"
local HIT_VAR = "PP_TruckBangHit"
local SCAN_MS = 300
local RANGE = 6          -- tiles from the truck's centre
local AT_SPOT = 0.45     -- close enough to its spot to bang (tiles)
local NEAR_RIDER = 1.3   -- or this close to the rider it's after
local REPATH_MS = 1000
local BANG_GAP_MS = 200  -- pause between two bangs
local BANG_TIMEOUT_MS = 4000

local SPOTS = {
	{ area = "TruckBedExitLeft",  side = "left" },
	{ area = "TruckBedExitRight", side = "right" },
	{ area = "TruckBedSeatLeft",  side = "left" },
	{ area = "TruckBedSeatRight", side = "right" },
}

local logged = {}
local function logOnce(key, msg)
	if logged[key] then return end
	logged[key] = true
	PP.log(msg)
end

local function dist2(ax, ay, bx, by)
	return (ax - bx) ^ 2 + (ay - by) ^ 2
end

local function speedOk(v)
	local limit = tonumber(PP.option("ZombieGrabSpeed")) or 8
	return math.abs(v:getCurrentSpeedKmHour()) <= limit
end

local function vehicleId(v)
	return try(v, "getId") or -1
end

---------------------------------------------------------------------------
-- Who rides where
---------------------------------------------------------------------------

-- { [vehicle] = { v = vehicle, riders = { player, ... }, sides = { left = true } } }
local function trucksWithRiders()
	local list = {}
	local function add(v, p, side)
		if not v or not v:getScript() or PP.bedCovered(v) then return end
		local t = list[v]
		if not t then
			t = { v = v, riders = {}, sides = {} }
			list[v] = t
		end
		table.insert(t.riders, p)
		if side then t.sides[side] = true end
	end
	for _, r in pairs(PP.ride.riders) do
		add(r.vehicle, r.player, r.side)
	end
	-- Other players' bed riders (known from the riderLoad messages, PP_Load.lua)
	if isClient() and PP.load and PP.load.remote and getVehicleById then
		for id, e in pairs(PP.load.remote) do
			local p = getPlayerByOnlineID(id)
			if p and not p:getVehicle() and e.vehicle and e.vehicle >= 0 then
				local ok, v = pcall(getVehicleById, e.vehicle)
				if ok and v and PP.hasBed(v) then
					add(v, p, PP.ride.nearestSide(v, p:getX(), p:getY()))
				end
			end
		end
	end
	return list
end

local function isRiderOf(t, c)
	for _, p in ipairs(t.riders) do
		if p == c then return true end
	end
	return false
end

-- The rider on this truck nearest to (x, y)
local function nearestRider(t, x, y)
	local best, bestD = nil, nil
	for _, p in ipairs(t.riders) do
		local d = dist2(p:getX(), p:getY(), x, y)
		if not bestD or d < bestD then best, bestD = p, d end
	end
	return best, bestD and math.sqrt(bestD)
end

---------------------------------------------------------------------------
-- Zombies
---------------------------------------------------------------------------

-- Does this game run the zombie? (MP: each zombie is run by one client)
local function controlled(z)
	if not isClient() then return true end
	local remote = try(z, "isRemoteZombie")
	if remote ~= nil then return remote == false end
	-- Fallback, as the Bandits mod: the nearest player runs it
	local players = getOnlinePlayers()
	if not players then return false end
	local best, bestD = nil, nil
	for i = 0, players:size() - 1 do
		local p = players:get(i)
		local d = dist2(p:getX(), p:getY(), z:getX(), z:getY())
		if not bestD or d < bestD then best, bestD = p, d end
	end
	return best ~= nil and best:isLocalPlayer()
end

local function able(z)
	return z and not z:isDead() and try(z, "isCrawling") ~= true
		and try(z, "isKnockedDown") ~= true and try(z, "isOnFloor") ~= true
end

local function zombiesNear(v)
	local vx, vy = v:getX(), v:getY()
	local gz = math.floor(v:getZ() + 0.1)
	local cell = getCell()
	local found = {}
	for dx = -RANGE, RANGE do
		for dy = -RANGE, RANGE do
			local sq = cell:getGridSquare(math.floor(vx) + dx, math.floor(vy) + dy, gz)
			local objs = sq and sq:getMovingObjects()
			if objs then
				for i = 0, objs:size() - 1 do
					local o = objs:get(i)
					if instanceof(o, "IsoZombie") and able(o)
						and dist2(o:getX(), o:getY(), vx, vy) <= RANGE * RANGE then
						table.insert(found, o)
					end
				end
			end
		end
	end
	return found
end

-- Is this zombie going for someone on this truck's bed?
local function afterRider(t, z)
	local target = try(z, "getTarget")
	if target then return isRiderOf(t, target) end
	-- No target (e.g. lost sight for a moment) but already at the truck
	return dist2(z:getX(), z:getY(), t.v:getX(), t.v:getY()) <= 2.5 * 2.5
end

---------------------------------------------------------------------------
-- Bangs
---------------------------------------------------------------------------

-- Tell everyone a zombie at (x, y) banged on truck v.
local function reportBang(v, x, y)
	if isClient() then
		local p = getSpecificPlayer(0)
		if p then
			sendClientCommand(p, PP.COMMAND_MODULE, "truckBang",
				{ vehicle = vehicleId(v), x = x, y = y })
		end
	else
		Z.onBang(v, x, y)
	end
end

-- A bang landed on truck v (from this game or, in MP, from the server).
function Z.onBang(v, x, y)
	if not v then return end
	local emitter = try(v, "getEmitter")
	if emitter then try(emitter, "playSound", "ZombieThumpVehicle") end
	for _, r in pairs(PP.ride.riders) do
		if r.vehicle == v then
			local ok, err = pcall(PP.ride.onTruckBang, r, x, y)
			if not ok then logOnce("bangErr", "truck bang error: " .. tostring(err)) end
		end
	end
end

local function pathTo(z, x, y, zz)
	if z.pathToLocationF then
		try(z, "pathToLocationF", x, y, zz)
	else
		try(z, "pathToLocation", math.floor(x), math.floor(y), math.floor(zz))
	end
end

-- Hand out the bang spots for one truck.
local function assignSpots(t, now)
	local v = t.v
	local spots = {}
	for i, s in ipairs(SPOTS) do
		local x, y = PP.getAreaWorldPos(v, s.area)
		if x then
			-- spots on a side where someone sits come first
			table.insert(spots, { i = i, x = x, y = y, cost = t.sides[s.side] and 0 or 1.5 })
		end
	end
	if #spots == 0 then return end

	local taken = {}
	-- Keep zombies that already have a spot on this truck
	for z, c in pairs(Z.claims) do
		if c.v == v then
			if able(z) and controlled(z) and afterRider(t, z) then
				for _, s in ipairs(spots) do
					if s.i == c.spot then
						c.x, c.y = s.x, s.y
						taken[s.i] = true
					end
				end
			else
				Z.claims[z] = nil
			end
		end
	end

	-- New zombies, nearest to the truck first
	local list = {}
	for _, z in ipairs(zombiesNear(v)) do
		if not Z.claims[z] and controlled(z) and afterRider(t, z) then
			table.insert(list, { z = z, d = dist2(z:getX(), z:getY(), v:getX(), v:getY()) })
		end
	end
	table.sort(list, function(a, b) return a.d < b.d end)
	for _, e in ipairs(list) do
		local best, bestCost = nil, nil
		for _, s in ipairs(spots) do
			if not taken[s.i] then
				local cost = math.sqrt(dist2(e.z:getX(), e.z:getY(), s.x, s.y)) + s.cost
				if not bestCost or cost < bestCost then best, bestCost = s, cost end
			end
		end
		if not best then break end
		taken[best.i] = true
		Z.claims[e.z] = { v = v, spot = best.i, x = best.x, y = best.y, nextPath = 0, nextBang = now }
		logOnce("claim", "zombie heading for the truck bed to bang on it")
	end
end

-- Drive one zombie with a spot: walk there, face the rider, bang.
local function drive(z, c, t, now)
	-- The bang just landed (event at the end of the animation)
	if try(z, "getVariableBoolean", HIT_VAR) == true then
		try(z, "setVariable", HIT_VAR, false)
		c.hitSeen = true
		logOnce("hit", "zombie bang animation landed (marker seen)")
		reportBang(c.v, z:getX(), z:getY())
	end

	if c.banging then
		local playing = try(z, "getBumpType") == BANG
		if playing and now - c.bangStarted < BANG_TIMEOUT_MS then return end
		if now - c.bangStarted < 300 then return end
		c.banging = false
		c.nextBang = now + BANG_GAP_MS
		if playing then
			-- The animation never finished: it probably never started
			logOnce("noanim", "zombie bang animation did not play (BumpType stayed set)")
			try(z, "setBumpType", "")
		elseif not c.hitSeen then
			-- Played through, but the end marker wasn't seen: count it now
			logOnce("nomarker", "zombie bang ended without its marker; counting it at the end")
			reportBang(c.v, z:getX(), z:getY())
		end
		return
	end

	local rider, riderD = nearestRider(t, z:getX(), z:getY())
	local spotD = math.sqrt(dist2(z:getX(), z:getY(), c.x, c.y))
	local there = spotD <= AT_SPOT or (riderD and riderD <= NEAR_RIDER and spotD <= 1.2)
	if not there then
		if now >= c.nextPath then
			c.nextPath = now + REPATH_MS
			pathTo(z, c.x, c.y, c.v:getZ())
		end
		return
	end

	-- At the bed: face the rider (or the truck) and bang
	if rider then
		try(z, "faceLocationF", rider:getX(), rider:getY())
	else
		try(z, "faceLocationF", c.v:getX(), c.v:getY())
	end
	if now >= c.nextBang then
		try(z, "setVariable", HIT_VAR, false)
		try(z, "setBumpType", BANG)
		c.banging, c.hitSeen, c.bangStarted = true, false, now
		logOnce("bang", "zombie at the truck bed started banging")
	end
end

local nextScan = 0
local function tick()
	if not PP.option("ZombieGrab") then return end
	if not PP.ride or not PP.ride.riders then return end
	local now = getTimestampMs()
	local trucks = trucksWithRiders()

	-- Let go of zombies whose truck has no riders or goes too fast
	for z, c in pairs(Z.claims) do
		local t = trucks[c.v]
		if not t or not speedOk(c.v) or not able(z) then
			if c.banging and try(z, "getBumpType") == BANG then try(z, "setBumpType", "") end
			Z.claims[z] = nil
		end
	end

	if now >= nextScan then
		nextScan = now + SCAN_MS
		for v, t in pairs(trucks) do
			if speedOk(v) then assignSpots(t, now) end
		end
	end

	for z, c in pairs(Z.claims) do
		local t = trucks[c.v]
		if t then drive(z, c, t, now) end
	end
end

local reported = false
Events.OnTick.Add(function()
	local ok, err = pcall(tick)
	if not ok and not reported then
		reported = true
		PP.log("zombie bang error: " .. tostring(err))
	end
end)

-- MP: the server passes every bang on to all players (PP_Server.lua).
Events.OnServerCommand.Add(function(module, command, args)
	if module ~= PP.COMMAND_MODULE or command ~= "truckBang" or type(args) ~= "table" then return end
	if not getVehicleById then return end
	local ok, v = pcall(getVehicleById, tonumber(args.vehicle) or -1)
	if ok and v then Z.onBang(v, tonumber(args.x) or v:getX(), tonumber(args.y) or v:getY()) end
end)

PP.log("zombie bangs loaded")
