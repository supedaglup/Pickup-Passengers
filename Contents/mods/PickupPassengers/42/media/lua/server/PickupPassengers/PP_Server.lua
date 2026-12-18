--[[
	Pickup Passengers - server side
	--------------------------------
	In B42 multiplayer the server owns player health and stats. A rider's
	client sends a small command and the server applies the result here, so
	every player sees the same thing:
	  effects   - endurance lost when losing footing
	  landing   - wounds from jumping / being thrown / dragged off (by speed)
	  zombieHit - a zombie on the ground attacking a rider on the bed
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
	elseif command == "zombieHit" then
		PP.applyZombieHit(player, args.standing == true)
	end
end

Events.OnClientCommand.Add(onClientCommand)
