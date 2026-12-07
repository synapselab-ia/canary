-- Docked bilateral demo. Left/right from creature perspective, not screen perspective. ACK has no combat effect.
local OPCODE = 240
local names = {none="Automatico", head="Cabeca", chest="Torax", abdomen="Abdomen", leftarm="Braco E", rightarm="Braco D", lefthand="Mao E", righthand="Mao D", leftleg="Perna E", rightleg="Perna D", leftfoot="Pe E", rightfoot="Pe D"}
local pieces = {
    head = "head",
    chest = "chest",
    abdomen = "abdomen",
    armL = "rightarm",
    armR = "leftarm",
    handL = "righthand",
    handR = "lefthand",
    legL = "rightleg",
    legR = "leftleg",
    footL = "rightfoot",
    footR = "leftfoot",
}
local button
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
    return window:recursiveGetChildById(id)
end

local function refresh()
    if not window then return end
    local ready = owned and eligible() and not pending and not cooldownEvent
    child("auto"):setEnabled(ready)
    for id, region in pairs(pieces) do
        local w = child(id)
        w:setEnabled(ready)
        local tint = "#b6c2c8"
        if pending and pending.region == region then tint = "#e8b66f"
        elseif confirmed and confirmed.region == region then tint = "#72e6bf" end
        w:setImageColor(tint)
    end
    child("auto"):setColor(confirmed and confirmed.region == "none" and "#72e6bf" or "#dedede")
    child("confirmed"):setText(confirmed and ("Confirmado: " .. names[confirmed.region]) or "Confirmado: nenhum")
    child("status"):setText(status)
end

local function clearTimeout()
    if timeoutEvent then removeEvent(timeoutEvent); timeoutEvent = nil end
end

local function receive(protocol, opcode, buffer)
    if not owned or not eligible() or opcode ~= OPCODE or not pending or type(buffer) ~= "string" or #buffer > 96 then return end
    local seq, mode, region = buffer:match("^anatomy:v2|ack|(%d+)|([a-z]+)|([a-z]+)$")
    if seq == pending.seq and mode == pending.mode and region == pending.region then
        confirmed = pending
        pending = nil
        clearTimeout()
        status = "Resposta recebida do servidor"
        refresh()
        return
    end
    local rejected = buffer:match("^anatomy:v2|reject|(%d+)|invalid$")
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
        protocol:sendExtendedOpcode(OPCODE, "anatomy:v2|req|" .. seq .. "|" .. mode .. "|" .. region)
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
    if button then button:setOn(false) end
end

function show()
    if not eligible() then return false end
    if window then window:setVisible(true); if button then button:setOn(true) end; return true end
    local ok = pcall(ProtocolGame.registerExtendedOpcode, OPCODE, receive)
    if not ok then
        g_logger.error("[Authoral Anatomy] Opcode 240 ocupado. Nenhum callback removido.")
        return false
    end
    owned = true
    local built, err = pcall(function()
        local parent = modules.game_interface.getLeftPanel()
        if not parent or not parent:isVisible() then parent = modules.game_interface.getRightPanel() end
        assert(parent, "Dock indisponivel")
        window = g_ui.loadUI("anatomy", parent)
        assert(window, "UI ausente")
        child("auto").onClick = function() request("auto","none") end
        for id, region in pairs(pieces) do
            local selected = region
            child(id).onClick = function() request("manual", selected) end
            child(id):setTooltip(names[selected])
        end
        window:setup()
        window.onClose = function() if button then button:setOn(false) end end
        window.onOpen = function() if button then button:setOn(true) end end
        for _, id in ipairs({"toggleFilterButton","contextMenuButton","newWindowButton","lockButton"}) do
            local w = child(id)
            if w then w:setVisible(false) end
        end
        -- Keep this window docked; native close and minimize, without saving layout.
        window:setDraggable(false)
        child("closeButton").onClick = function() window:setVisible(false); if button then button:setOn(false) end end
        child("minimizeButton").onClick = function()
            if window:isOn() then window:maximize(true) else window:minimize(true) end
        end
        child("miniwindowTopBar").onDoubleClick = child("minimizeButton").onClick
        refresh()
        window:setVisible(true)
        if button then button:setOn(true) end
    end)
    if not built then
        closeSession()
        g_logger.error("[Authoral Anatomy] UI: " .. tostring(err))
        return false
    end
    return true
end

local function toggle()
    if window and window:isExplicitlyVisible() then
        window:setVisible(false)
        if button then button:setOn(false) end
    else show() end
end

local function onStart()
    if eligible() then show() end
end

function init()
    if not isolated() then return end
    button = modules.game_mainpanel.addToggleButton("authoralAnatomyButton", "Anatomia", "/authoral_anatomy/art/icon", toggle, false, 99999)
    button:setOn(false)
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
    if button then button:destroy(); button = nil end
end
