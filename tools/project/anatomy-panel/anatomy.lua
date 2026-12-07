-- Experimental client-only UI. Protocol ACK is not a persisted combat preference.
local OPCODE = 240
local names = {none="Automatico", head="Cabeca", chest="Torax", abdomen="Abdomen", arms="Bracos", hands="Maos", legs="Pernas", feet="Pes"}
local regions = {"head","chest","abdomen","arms","hands","legs","feet"}
local window, pending, confirmed, timeoutEvent, cooldownEvent
local owned, connected = false, false
local nonce = 0
local status = "Nenhuma selecao confirmada"

local function normalized(path)
    return path:gsub("\\","/"):lower():gsub("/+$","")
end

local function isolated()
    return normalized(g_resources.getWorkDir()) == "c:/mmorpg/art-lab/client-render"
        and normalized(g_resources.getWriteDir()) == "c:/mmorpg/art-lab/profile-render"
end

local function eligible()
    if not isolated() or not g_game.isOnline() or g_game.getProtocolVersion() ~= 1511 then return false end
    local player = g_game.getLocalPlayer()
    return player and player:getName() == "Render Tester" and g_game.getWorldName() == "Render Lab"
end

local function child(id)
    return window:getChildById(id)
end

local function refresh()
    if not window then return end
    local ready = owned and eligible() and not pending and not cooldownEvent
    child("auto"):setEnabled(ready)
    for _, region in ipairs(regions) do child(region):setEnabled(ready) end
    child("confirmed"):setText(confirmed and ("Confirmado: " .. names[confirmed.region]) or "Confirmado: nenhum")
    child("status"):setText(status)
end

local function clearTimeout()
    if timeoutEvent then removeEvent(timeoutEvent); timeoutEvent = nil end
end

local function receive(protocol, opcode, buffer)
    if not owned or not eligible() or opcode ~= OPCODE or not pending or type(buffer) ~= "string" or #buffer > 96 then return end
    local seq, mode, region = buffer:match("^anatomy:v1|ack|(%d+)|([a-z]+)|([a-z]+)$")
    if seq == pending.seq and mode == pending.mode and region == pending.region then
        confirmed = pending
        pending = nil
        clearTimeout()
        status = "Resposta recebida do servidor"
        refresh()
        return
    end
    local rejected = buffer:match("^anatomy:v1|reject|(%d+)|invalid$")
    if rejected == pending.seq then
        pending = nil
        clearTimeout()
        status = "Solicitacao rejeitada"
        refresh()
    end
end

local function request(mode, region)
    if not owned or not eligible() or pending or cooldownEvent then return false end
    if not ((mode == "auto" and region == "none") or (mode == "manual" and region ~= "none" and names[region])) then return false end
    local protocol = g_game.getProtocolGame()
    if not protocol then return false end
    nonce = nonce + 1
    if nonce > 999999999 then status = "Reabra o cliente"; refresh(); return false end
    local seq = tostring(nonce)
    pending = {seq=seq, mode=mode, region=region}
    status = "Aguardando: " .. names[region]
    cooldownEvent = scheduleEvent(function()
        cooldownEvent = nil
        refresh()
    end, 1200)
    timeoutEvent = scheduleEvent(function()
        timeoutEvent = nil
        if pending and pending.seq == seq then
            pending = nil
            status = "Sem resposta. Tente novamente."
            refresh()
        end
    end, 3500)
    refresh()
    local ok = pcall(function()
        protocol:sendExtendedOpcode(OPCODE, "anatomy:v1|req|" .. seq .. "|" .. mode .. "|" .. region)
    end)
    if not ok then
        pending = nil
        clearTimeout()
        status = "Falha ao enviar. Tente novamente."
        refresh()
    end
    return ok
end

local function closeSession()
    clearTimeout()
    if cooldownEvent then removeEvent(cooldownEvent); cooldownEvent = nil end
    pending, confirmed = nil, nil
    status = "Nenhuma selecao confirmada"
    if owned then
        owned = false
        ProtocolGame.unregisterExtendedOpcode(OPCODE)
    end
    if window then window:destroy(); window = nil end
end

function show()
    if not eligible() then return false end
    if window then window:show(); window:raise(); return true end
    local ok = pcall(ProtocolGame.registerExtendedOpcode, OPCODE, receive)
    if not ok then
        g_logger.error("[Authoral Anatomy] Opcode 240 ocupado. Nenhum callback removido.")
        return false
    end
    owned = true
    local built, err = pcall(function()
        window = g_ui.displayUI("anatomy")
        assert(window, "UI ausente")
        child("auto").onClick = function() request("auto","none") end
        for _, region in ipairs(regions) do
            local selected = region
            child(selected).onClick = function() request("manual", selected) end
        end
        child("hide").onClick = function() window:hide() end
        window.onEscape = function() window:hide(); return true end
        refresh()
        window:show()
        window:raise()
    end)
    if not built then
        closeSession()
        g_logger.error("[Authoral Anatomy] UI: " .. tostring(err))
        return false
    end
    return true
end

local function onStart()
    if eligible() then show() end
end

function init()
    if not isolated() then return end
    connect(g_game, {onGameStart=onStart, onGameEnd=closeSession})
    connected = true
    onStart()
end

function terminate()
    if connected then
        disconnect(g_game, {onGameStart=onStart, onGameEnd=closeSession})
        connected = false
    end
    closeSession()
end
