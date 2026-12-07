-- Staged offline payload. Copy ONLY to verified isolated data-render-lab/scripts after preflight.
-- No combat, storage, map, inventory, target selection or database effects.
if DATA_DIRECTORY ~= "data-render-lab" then
    return
end

local OPCODE = 240 -- private extended subopcode; installer checks local conflicts
local NAME = "Render Tester"
local lastSecond = nil
local regions = {
    v1 = {head=true, chest=true, abdomen=true, arms=true, hands=true, legs=true, feet=true},
    v2 = {head=true, chest=true, abdomen=true, leftarm=true, rightarm=true,
          lefthand=true, righthand=true, leftleg=true, rightleg=true, leftfoot=true, rightfoot=true}
}

local function reply(player, text)
    if type(player.isUsingOtClient) ~= "function" or not player:isUsingOtClient() then return false end
    local msg = NetworkMessage()
    msg:addByte(0x32)
    msg:addByte(OPCODE)
    msg:addString(text)
    return msg:sendToPlayer(player)
end


-- The server selects a registered profile; never infer one from the client sprite.
local profiles = {
    humanoid = "head,chest,abdomen,leftarm,rightarm,lefthand,righthand,leftleg,rightleg,leftfoot,rightfoot",
    spectral = "head,chest,leftarm,rightarm",
    rat = "head,chest,abdomen,rightforepaw,leftforepaw,righthindpaw,lefthindpaw,tail"
}
local monsterProfiles = {["Anatomy Sentinel"]="humanoid", ["Anatomy Echo"]="spectral", ["Rat"]="rat", ["Anatomy Rat"]="rat"}
local function currentProfile(player, id)
    local target = player:getTarget()
    if not target or target:getId() ~= tonumber(id) or target:isRemoved() or target:getHealth() <= 0 then return nil, "target" end
    if not player:canSee(target:getPosition()) or not player:canSeeCreature(target) then return nil, "target" end
    if target:isPlayer() then return "humanoid" end
    if target:isMonster() then
        local mtype = target:getType()
        if mtype then return monsterProfiles[mtype:name()] or "unknown" end
    end
    return "unknown"
end

local function validId(value)
    return value and #value <= 10 and tonumber(value) > 0 and tonumber(value) <= 4294967295
end

local function handleV3(player, buffer)
    local seq, id = buffer:match("^anatomy:v3|profile|(%d+)|(%d+)$")
    local mode, region
    local query = seq ~= nil
    if not query then seq, id, mode, region = buffer:match("^anatomy:v3|req|(%d+)|(%d+)|([a-z]+)|([a-z]+)$") end
    if not seq or #seq > 9 or not validId(id) then return end
    local now = os.time()
    if lastSecond == now then return end
    lastSecond = now
    local function reject(reason)
        reply(player, "anatomy:v3|reject|" .. seq .. "|" .. id .. "|" .. reason)
    end
    local profile, failure = currentProfile(player, id)
    if not profile then reject(failure); return end
    if query then
        reply(player, "anatomy:v3|profile|" .. seq .. "|" .. id .. "|" .. profile .. "|" .. (profiles[profile] or "none"))
        return
    end
    local list = profiles[profile]
    if not list then reject("profile"); return end
    local valid = mode == "auto" and region == "none"
    if mode == "manual" then
        for part in list:gmatch("[a-z]+") do
            if part == region then valid = true; break end
        end
    end
    if not valid then reject("invalid"); return end
    -- This is target-bound validation only. No selection, HP, injury or combat state is stored.
    reply(player, "anatomy:v3|ack|" .. seq .. "|" .. id .. "|" .. mode .. "|" .. region)
end

local probe = CreatureEvent("AuthoralAnatomyProbeV1")
function probe.onExtendedOpcode(player, opcode, buffer)
    if opcode ~= OPCODE or player:getName() ~= NAME then return end
    if type(buffer) ~= "string" or #buffer > 96 then return end
    if buffer:sub(1, 11) == "anatomy:v3|" then handleV3(player, buffer); return end
    local version, nonce, mode, region = buffer:match("^anatomy:(v[12])|req|(%d+)|([a-z]+)|([a-z]+)$")
    if not version or not nonce or #nonce > 9 then return end
    local now = os.time()
    if lastSecond == now then return end
    lastSecond = now
    if (mode == "auto" and region == "none") or (mode == "manual" and regions[version][region]) then
        reply(player, "anatomy:" .. version .. "|ack|" .. nonce .. "|" .. mode .. "|" .. region)
    else
        reply(player, "anatomy:" .. version .. "|reject|" .. nonce .. "|invalid")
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

-- Disposable lab types only; no map spawn, loot, experience or attacks.
-- Spawn manually with the existing GOD /m command in an attackable area.
local function registerFixture(name, lookType, race)
    local mType = Game.createMonsterType(name)
    local monster = {
        description = "an anatomy laboratory target",
        experience = 0, outfit = {lookType=lookType}, health=1000000, maxHealth=1000000,
        race=race, corpse=0, speed=0,
        changeTarget={interval=1000,chance=0},
        flags={summonable=false,attackable=true,hostile=false,convinceable=false,
               illusionable=false,pushable=false,canPushItems=false,canPushCreatures=false,
               rewardBoss=false, targetDistance=1, staticAttackChance=100, isForgeCreature=false},
        loot={}, attacks={}, defenses={defense=0,armor=0}, elements={}, immunities={}
    }
    mType:register(monster)
end
registerFixture("Anatomy Sentinel", 128, "blood")
registerFixture("Anatomy Echo", 48, "undead")
registerFixture("Anatomy Rat", 21, "blood")
print("[AuthoralAnatomyProbeV1] loaded (opcode 240; v1/v2/v3 target validation; rat profile; no combat effects)")

