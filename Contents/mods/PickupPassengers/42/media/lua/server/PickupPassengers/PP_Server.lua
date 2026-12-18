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
	elseif command == "riderLoad" then
		-- A rider's weight in a bed / van cargo area: pass it on to every
		-- client so all of them count it (PP_Load.lua).
		local load = math.max(0, math.min(1000, tonumber(args.load) or 0))
		sendServerCommand(PP.COMMAND_MODULE, "riderLoad",
			{ id = player:getOnlineID(), vehicle = tonumber(args.vehicle) or -1, load = load })
	end
end

Events.OnClientCommand.Add(onClientCommand)
