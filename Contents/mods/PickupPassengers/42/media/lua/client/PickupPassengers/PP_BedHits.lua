--[[
	Pickup Passengers - players hitting the truck bed (PvP, v0.5.3)
	----------------------------------------------------------------
	Bed riders are normal on-foot players, so the game's own PvP applies to
	them: they can be shot, and a melee hit that the game lets land on them is
	a normal hit with normal damage. This file adds what the game can't do on
	its own: a player on the ground swinging a melee weapon (or fists) at the
	bed of a truck with riders, without the game's hit landing on a rider,
	counts as a hit on the truck bed. Every rider on that truck then gets the
	same knock-off chance as from a zombie's bang (PP_BedRide.lua,
	R.onTruckBang: speed-scaled, landing on the attacker's side).

	How:
	  1. On the attacker's own game: Events.OnWeaponSwingHitPoint (the moment a
	     swing lands, fired for the player who swings). If the swing reaches
	     the bed of a truck with riders, it is noted.
	  2. A quarter second later: if the game's own hit landed on a rider of
	     that truck (Events.OnWeaponHitCharacter), nothing more happens.
	     Otherwise the bed was hit.
	  3. The attacker's game tells the server ("bedHit"). The server checks
	     PvP is on and the attacker isn't in a non-PvP zone, and passes it on
	     with the attacker's PvP state. Each rider's own game checks the rest
	     of the vanilla PvP rules (safety system: at least one of the two in
	     PvP mode; the rider not in a non-PvP zone) and rolls.
	  Single player (split-screen): only when the game's co-op PvP is on.
]]

require "PickupPassengers/PP_Core"

local PP = PickupPassengers
local try = PP.try

local H = {}
PP.bedHits = H

local RESOLVE_MS = 250   -- wait this long for the game's own hit to show up
local NEAR_BED = 0.75    -- swing point this close to a bed point hits the bed
local MAX_FROM_BED = 2.5 -- attacker at most this far from the bed's middle

local pending = {} -- [playerNum] = { v, x, y, at }
H.pendingCount = 0
local lastHit = {} -- [playerNum] = { target, at }

local function dist2(ax, ay, bx, by)
	return (ax - bx) ^ 2 + (ay - by) ^ 2
end

local function isMelee(weapon)
	if not weapon then return true end -- bare hands
	return try(weapon, "isRanged") ~= true
end

-- Points along the bed: both side walls, the tailgate and the middle.
local function bedPoints(v)
	local lx, ly = PP.getAreaWorldPos(v, PP.EXIT_AREA_LEFT)
	local rx, ry = PP.getAreaWorldPos(v, PP.EXIT_AREA_RIGHT)
	local tlx, tly = PP.getAreaWorldPos(v, "TruckBedSeatLeft")
	local trx, try_ = PP.getAreaWorldPos(v, "TruckBedSeatRight")
	if not lx or not rx then return nil end
	local cx, cy = (lx + rx) / 2, (ly + ry) / 2
	local pts = { { lx, ly }, { rx, ry }, { cx, cy } }
	if tlx and trx then
		local tx, ty = (tlx + trx) / 2, (tly + try_) / 2
		table.insert(pts, { tlx, tly })
		table.insert(pts, { trx, try_ })
		table.insert(pts, { (cx + tx) / 2, (cy + ty) / 2 })
	end
	return pts, cx, cy
end

-- Which truck with riders (if any) does this swing reach?
local function bedHitBy(p, weapon)
	local trucks = PP.bang and PP.bang.trucksWithRiders and PP.bang.trucksWithRiders()
	if not trucks then return nil end
	local dir = try(p, "getForwardDirection")
	if not dir then return nil end
	local dx, dy = dir:getX(), dir:getY()
	local len = math.sqrt(dx * dx + dy * dy)
	if len < 0.001 then return nil end
	dx, dy = dx / len, dy / len
	local reach = tonumber(weapon and try(weapon, "getMaxRange")) or 0.8
	reach = math.max(0.6, math.min(1.6, reach))
	local px, py = p:getX(), p:getY()
	for v, t in pairs(trucks) do
		local onTruck = false
		for _, rp in ipairs(t.riders) do
			if rp == p then onTruck = true end
		end
		if not onTruck and math.floor(p:getZ() + 0.1) == math.floor(v:getZ() + 0.1) then
			local pts, cx, cy = bedPoints(v)
			if pts and dist2(px, py, cx, cy) <= MAX_FROM_BED * MAX_FROM_BED then
				-- along the swing, from half reach out to full reach
				for _, f in ipairs({ 0.5, 0.75, 1.0 }) do
					local hx, hy = px + dx * reach * f, py + dy * reach * f
					for _, pt in ipairs(pts) do
						if dist2(hx, hy, pt[1], pt[2]) <= NEAR_BED * NEAR_BED then
							return v, t
						end
					end
				end
			end
		end
	end
	return nil
end

local function onSwingHitPoint(p, weapon)
	if not p or not p:isLocalPlayer() or p:getVehicle() then return end
	if PP.ride.isRiding(p) or not isMelee(weapon) then return end
	if not isClient() and not (IsoPlayer.getCoopPVP and IsoPlayer.getCoopPVP()) then return end
	local v = bedHitBy(p, weapon)
	if not v then return end
	if not pending[p:getPlayerNum()] then H.pendingCount = H.pendingCount + 1 end
	pending[p:getPlayerNum()] = { v = v, x = p:getX(), y = p:getY(), at = getTimestampMs() }
end

local function onHitCharacter(attacker, target)
	if not attacker or not instanceof(attacker, "IsoPlayer") or not attacker:isLocalPlayer() then return end
	if not target or not instanceof(target, "IsoPlayer") then return end
	lastHit[attacker:getPlayerNum()] = { target = target, at = getTimestampMs() }
end

-- Single player / split-screen: apply locally.
local function applyLocal(v, x, y, attacker)
	for _, r in pairs(PP.ride.riders) do
		if r.vehicle == v and r.player ~= attacker then
			PP.log("a player hit the truck bed")
			PP.ride.onTruckBang(r, x, y)
		end
	end
end

local function resolve()
	local now = getTimestampMs()
	for num, s in pairs(pending) do
		if now - s.at >= RESOLVE_MS then
			pending[num] = nil
			H.pendingCount = math.max(0, H.pendingCount - 1)
			local p = getSpecificPlayer(num)
			local h = lastHit[num]
			local hitRider = false
			if h and h.at >= s.at - 100 then
				local trucks = PP.bang.trucksWithRiders()
				local t = trucks[s.v]
				if t then
					for _, rp in ipairs(t.riders) do
						if rp == h.target then hitRider = true end
					end
				end
			end
			if p and not hitRider then
				if isClient() then
					sendClientCommand(p, PP.COMMAND_MODULE, "bedHit",
						{ vehicle = s.v:getId(), x = s.x, y = s.y })
				else
					applyLocal(s.v, s.x, s.y, p)
				end
			end
		end
	end
end

-- MP: the server passed a bed hit on (PP_Server.lua). Each rider's own game
-- checks the PvP rules that depend on the rider, then rolls.
local function onServerCommand(module, command, args)
	if module ~= PP.COMMAND_MODULE or command ~= "bedHit" or type(args) ~= "table" then return end
	local v = PP.vehicleById(args.vehicle)
	if not v then return end
	local x, y = tonumber(args.x) or v:getX(), tonumber(args.y) or v:getY()
	local opts = getServerOptions and getServerOptions()
	local safetySystem = opts and try(opts, "getBoolean", "SafetySystem") == true
	for _, r in pairs(PP.ride.riders) do
		local p = r.player
		if r.vehicle == v and p:getOnlineID() ~= args.attacker then
			local riderSafe = try(try(p, "getSafety"), "isEnabled") == true
			local inSafeZone = NonPvpZone and try(NonPvpZone, "getNonPvpZone", p:getX(), p:getY()) ~= nil
			if inSafeZone then
				-- nothing: non-PvP zone
			elseif safetySystem and args.attackerPvp ~= true and riderSafe then
				-- nothing: neither player is in PvP mode
			else
				PP.log("a player hit the truck bed")
				PP.ride.onTruckBang(r, x, y)
			end
		end
	end
end

local reported = {}
local function safe(where, fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok and not reported[where] then
		reported[where] = true
		PP.log("bed hit error in " .. where .. ": " .. tostring(err))
	end
end

Events.OnWeaponSwingHitPoint.Add(function(p, weapon) safe("swing", onSwingHitPoint, p, weapon) end)
Events.OnWeaponHitCharacter.Add(function(attacker, target) safe("hit", onHitCharacter, attacker, target) end)
-- (Kahlua, the game's Lua, has no next(): keep a count instead.)
Events.OnTick.Add(function() if H.pendingCount > 0 then safe("resolve", resolve) end end)
Events.OnServerCommand.Add(function(module, command, args) safe("server", onServerCommand, module, command, args) end)

PP.log("bed hits loaded")
