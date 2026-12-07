-- Staged offline payload. Copy ONLY to verified isolated data-render-lab/scripts after preflight.
-- No combat, storage, map, inventory, target selection or database effects.
if DATA_DIRECTORY ~= "data-render-lab" then
    return
end

local OPCODE = 240 -- private extended subopcode; installer checks local conflicts
local NAME = "Render Tester"
local lastSecond = nil
local regions = { head=true, chest=true, abdomen=true, arms=true, hands=true, legs=true, feet=true }

local function reply(player, text)
    if type(player.isUsingOtClient) ~= "function" or not player:isUsingOtClient() then return false end
    local msg = NetworkMessage()
    msg:addByte(0x32)
    msg:addByte(OPCODE)
    msg:addString(text)
    return msg:sendToPlayer(player)
end

local probe = CreatureEvent("AuthoralAnatomyProbeV1")
function probe.onExtendedOpcode(player, opcode, buffer)
    if opcode ~= OPCODE or player:getName() ~= NAME then return end
    if type(buffer) ~= "string" or #buffer > 96 then return end
    local nonce, mode, region = buffer:match("^anatomy:v1|req|(%d+)|([a-z]+)|([a-z]+)$")
    if not nonce or #nonce > 9 then return end
    local now = os.time()
    if lastSecond == now then return end
    lastSecond = now
    if (mode == "auto" and region == "none") or (mode == "manual" and regions[region]) then
        reply(player, "anatomy:v1|ack|" .. nonce .. "|" .. mode .. "|" .. region)
    else
        reply(player, "anatomy:v1|reject|" .. nonce .. "|invalid")
    end
end
probe:register()

local login = CreatureEvent("AuthoralAnatomyProbeLoginV1")
function login.onLogin(player)
    if player:getName() == NAME then
        player:registerEvent("AuthoralAnatomyProbeV1")
    end
    return true
end
login:register()
print("[AuthoralAnatomyProbeV1] loaded (opcode 240; no combat effects)")
