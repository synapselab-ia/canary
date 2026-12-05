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

-- Bounded search for a free, sector-aligned area. Read-only, no map changes.
local dungeonFind = TalkAction("!dungeonfind")
local candidates = {
	{40000, 40000},
	{40032, 40000},
	{48000, 48000},
	{48032, 48000},
}
local lastSearch = 0

local function sectorIsEmpty(baseX, baseY)
	for z = 0, 15 do
		for y = baseY, baseY + 31 do
			for x = baseX, baseX + 31 do
				if Tile(Position(x, y, z)) then
					return false
				end
			end
		end
	end
	return true
end

function dungeonFind.onSay(player, words, param)
	local now = os.time()
	if now - lastSearch < 10 then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "[DUNGEON FIND] Try again in 10 seconds.")
		return true
	end
	lastSearch = now
	for _, candidate in ipairs(candidates) do
		local x, y = candidate[1], candidate[2]
		if sectorIsEmpty(x, y) then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format(
				"[DUNGEON FIND] FREE sector: %d, %d | Occupied tiles: 0",
				x, y
			))
			return true
		end
	end
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "[DUNGEON FIND] No free candidate found.")
	return true
end

dungeonFind:groupType("normal")
dungeonFind:register()
