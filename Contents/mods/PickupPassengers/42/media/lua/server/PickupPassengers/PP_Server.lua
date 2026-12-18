--[[
	Pickup Passengers - server side
	--------------------------------
	In B42 multiplayer the server owns player health and stats. When a rider
	bails out, is thrown out, or loses footing, their client sends a small
	command and the server applies the scrapes / endurance loss here, so every
	player sees the same result. Values are clamped in PP.applyEffects.
]]

require "PickupPassengers/PP_Core"

local PP = PickupPassengers

local function onClientCommand(module, command, player, args)
	if module ~= PP.COMMAND_MODULE then return end
	if command == "effects" and player and type(args) == "table" then
		PP.applyEffects(player, args.scrapes, args.endurance)
	end
end

Events.OnClientCommand.Add(onClientCommand)
