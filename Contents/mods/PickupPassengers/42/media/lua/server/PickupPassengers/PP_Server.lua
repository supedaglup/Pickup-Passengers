--[[
	Pickup Passengers - server side
	--------------------------------
	In B42 multiplayer the server owns player health and stats. A rider's
	client sends a small command and the server applies the result here, so
	every player sees the same thing:
	  effects   - endurance lost when losing footing
	  landing   - wounds from jumping / being thrown / dragged off (by speed)
	  truckBang - a zombie banged on a truck with bed riders, passed on to
	              all clients
	  bedHit    - a player hit the bed of a truck with riders (PvP checked),
	              passed on to all clients
	  riderLoad - a rider's weight in a bed / van cargo area, passed on to
	              all clients
	Values are clamped in PP_Core.lua.
]]

require "PickupPassengers/PP_Core"

local PP = PickupPassengers

local function onClientCommand(module, command, player, args)
	if module ~= PP.COMMAND_MODULE or not player or type(args) ~= "table" then return end
	if command == "effects" then
		PP.applyEffects(player, args.scrapes, args.endurance)
	elseif command == "landing" then
		PP.applyLanding(player, args.speed)
	elseif command == "truckBang" then
		-- A zombie banged on a truck with bed riders (PP_ZombieBang.lua): tell
		-- every client, so each rider on that truck can be knocked off.
		sendServerCommand(PP.COMMAND_MODULE, "truckBang", {
			vehicle = tonumber(args.vehicle) or -1, x = tonumber(args.x), y = tonumber(args.y) })
	elseif command == "bedHit" then
		-- A player swung a melee weapon at the bed of a truck with riders
		-- (PP_BedHits.lua). Only with PvP on, outside non-PvP zones, and
		-- standing next to that truck. The riders' games check the rest.
		local opts = getServerOptions()
		if not opts or not opts:getBoolean("PVP") then return end
		if NonPvpZone and NonPvpZone.getNonPvpZone(player:getX(), player:getY()) then return end
		local v = PP.vehicleById(args.vehicle)
		if not v or (v:getX() - player:getX()) ^ 2 + (v:getY() - player:getY()) ^ 2 > 25 then return end
		local safety = player:getSafety()
		sendServerCommand(PP.COMMAND_MODULE, "bedHit", {
			vehicle = v:getId(), x = player:getX(), y = player:getY(),
			attacker = player:getOnlineID(),
			attackerPvp = not (safety and safety:isEnabled()) })
	elseif command == "riderLoad" then
		-- A rider's weight in a bed / van cargo area: pass it on to every
		-- client so all of them count it (PP_Load.lua).
		local load = math.max(0, math.min(1000, tonumber(args.load) or 0))
		-- Also remembered here, so the server lets riders reach that cargo
		-- area (PP_TrunkAccess.lua).
		local vid = tonumber(args.vehicle) or -1
		PP.serverRiders = PP.serverRiders or {}
		PP.serverRiders[player:getOnlineID()] = vid ~= -1 and vid or nil
		sendServerCommand(PP.COMMAND_MODULE, "riderLoad",
			{ id = player:getOnlineID(), vehicle = tonumber(args.vehicle) or -1, load = load })
	end
end

Events.OnClientCommand.Add(onClientCommand)
