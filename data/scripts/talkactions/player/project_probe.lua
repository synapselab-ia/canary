-- Temporary development smoke test. No gameplay or database mutation.
local projectProbe = TalkAction("!devcheck")

function projectProbe.onSay(player, words, param)
	local position = player:getPosition()
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format(
		"[MMORPG DEV v2] Lua OK | %s | Level %d | Position %d, %d, %d",
		player:getName(), player:getLevel(), position.x, position.y, position.z
	))
	return true
end

projectProbe:groupType("normal")
projectProbe:register()

-- Read-only collision preflight for the entire Dungeon 001 sector on all floors.
local dungeonCheck = TalkAction("!dungeoncheck")

function dungeonCheck.onSay(player, words, param)
	local occupied = 0
	local first = nil
	for z = 0, 15 do
		for y = 32000, 32031 do
			for x = 32000, 32031 do
				if Tile(Position(x, y, z)) then
					occupied = occupied + 1
					first = first or string.format("%d, %d, %d", x, y, z)
				end
			end
		end
	end
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format(
		"[DUNGEON CHECK] Occupied tiles: %d | First: %s",
		occupied, first or "none"
	))
	return true
end

dungeonCheck:groupType("normal")
dungeonCheck:register()
