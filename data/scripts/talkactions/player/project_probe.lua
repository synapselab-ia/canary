-- Temporary development smoke test. No gameplay or database mutation.
local projectProbe = TalkAction("!devcheck")

function projectProbe.onSay(player, words, param)
	local position = player:getPosition()
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format(
		"[MMORPG DEV v1] Lua OK | %s | Level %d | Position %d, %d, %d",
		player:getName(), player:getLevel(), position.x, position.y, position.z
	))
	return true
end

projectProbe:groupType("normal")
projectProbe:register()
