-- Target-bound inspector. No combat state is changed.
local OPCODE = 240
local names = {none="Automatico", head="Cabeca", chest="Torax", abdomen="Abdomen", leftarm="Braco E", rightarm="Braco D", lefthand="Mao E", righthand="Mao D", leftleg="Perna E", rightleg="Perna D", leftfoot="Pe E", rightfoot="Pe D", leftforepaw="Pata ant. E", rightforepaw="Pata ant. D", lefthindpaw="Pata post. E", righthindpaw="Pata post. D", tail="Cauda"}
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
local ratPieces = {
    ratHead = "head",
    ratChest = "chest",
    ratBelly = "abdomen",
    ratForeR = "rightforepaw",
    ratForeL = "leftforepaw",
    ratHindR = "righthindpaw",
    ratHindL = "lefthindpaw",
    ratTail = "tail",
}
local function eachPiece(fn)
    for id, region in pairs(pieces) do fn(id,region,false) end
    for id, region in pairs(ratPieces) do fn(id,region,true) end
end
local button, window, pending, confirmed, timeoutEvent, cooldownEvent, pollEvent
local owned, connected = false, false
local nonce = 0
local targetId, targetName, profile, allowed
local status = "Selecione um alvo"
local knownProfiles = {humanoid=true,spectral=true,rat=true,unknown=true}
local syncTarget, queryProfile
local profileRegions = {
    humanoid = {}, spectral = {head=true,chest=true,leftarm=true,rightarm=true}, rat = {}
}
for _, region in pairs(pieces) do profileRegions.humanoid[region] = true end
for _, region in pairs(ratPieces) do profileRegions.rat[region] = true end

local function normalized(path)
    return path:gsub("\\","/"):lower():gsub("/+$","")
end

local function eligible()
    if normalized(g_resources.getWorkDir()) ~= "c:/mmorpg/art-lab/client-render"
        or normalized(g_resources.getWriteDir()) ~= "c:/mmorpg/art-lab/profile-render"
        or not g_game.isOnline() or g_game.isDead() or g_game.getProtocolVersion() ~= 1511 then return false end
    local player = g_game.getLocalPlayer()
    return player and player:getName() == "Render Tester" and g_game.getWorldName() == "Render Lab"
end

local function child(id) return window:recursiveGetChildById(id) end
local function activeTarget()
    if not eligible() then return nil end
    local t = g_game.getAttackingCreature()
    if not t or t:isDead() or t:isRemoved() then return nil end
    return tostring(t:getId()), t:getName()
end

local function refresh()
    if not window then return end
    local ready = owned and eligible() and targetId and not pending and not cooldownEvent
    local supported = profile and profile ~= "unknown"
    child("profileTitle"):setText(targetName or "SEM ALVO")
    child("auto"):setText(not supported and "Consultar anatomia" or "Automatico")
    child("auto"):setEnabled(not not ready)
    child("figure"):setVisible(not not supported)
    eachPiece(function(id, region, isRat)
        local w = child(id)
        local valid = allowed and allowed[region] and ((profile == "rat") == isRat)
        w:setVisible(not not valid)
        w:setEnabled(not not (ready and valid))
        local tint = "#b6c2c8"
        if pending and pending.region == region then tint = "#e8b66f"
        elseif confirmed and confirmed.region == region then tint = "#72e6bf" end
        w:setImageColor(tint)
    end)
    child("auto"):setColor(confirmed and confirmed.region == "none" and "#72e6bf" or "#dedede")
    child("confirmed"):setText(confirmed and ("Confirmado: " .. names[confirmed.region]) or "Confirmado: nenhum")
    child("status"):setText(status)
end

local function cancelPending()
    if timeoutEvent then removeEvent(timeoutEvent); timeoutEvent = nil end
    pending = nil
end

local function startRequest(kind, mode, region)
    if not owned or not eligible() or not targetId or pending or cooldownEvent or activeTarget() ~= targetId then return false end
    local protocol = g_game.getProtocolGame()
    if not protocol then return false end
    nonce = nonce + 1
    if nonce > 999999999 then status = "Reabra o cliente"; refresh(); return false end
    local seq, id = tostring(nonce), targetId
    pending = {seq=seq,id=id,kind=kind,mode=mode,region=region}
    status = kind == "profile" and "Consultando anatomia..." or ("Aguardando: " .. names[region])
    -- More than one server wall-clock second between messages; preserve across target switches.
    cooldownEvent = scheduleEvent(function()
        cooldownEvent = nil
        if syncTarget() then return end
        if targetId and not profile and not pending and status == "Novo alvo" then queryProfile() end
        refresh()
    end, 1250)
    timeoutEvent = scheduleEvent(function()
        timeoutEvent = nil
        if pending and pending.seq == seq then
            pending = nil
            status = "Sem resposta. Tente consultar."
            refresh()
        end
    end, 3500)
    local payload = "anatomy:v3|" .. kind .. "|" .. seq .. "|" .. id
    if kind == "req" then payload = payload .. "|" .. mode .. "|" .. region end
    refresh()
    local ok = pcall(function() protocol:sendExtendedOpcode(OPCODE, payload) end)
    if not ok then cancelPending(); status = "Falha no envio"; refresh() end
    return ok
end

queryProfile = function() return startRequest("profile") end

syncTarget = function()
    local id, name = activeTarget()
    if id == targetId then return false end
    cancelPending()
    targetId, targetName, profile, allowed, confirmed = id, name, nil, nil, nil
    status = id and "Novo alvo" or "Selecione um alvo"
    refresh()
    -- Event can precede native attack packet. Delay query; only query latest target.
    if id and not cooldownEvent then
        cooldownEvent = scheduleEvent(function()
            cooldownEvent = nil
            if syncTarget() then return end
            if targetId and not profile and not pending and status == "Novo alvo" then queryProfile() end
            refresh()
        end, 180)
    end
    return true
end

local function receive(protocol, opcode, buffer)
    if not owned or not eligible() or opcode ~= OPCODE or not pending or type(buffer) ~= "string" or #buffer > 240 then return end
    if activeTarget() ~= targetId then syncTarget(); return end
    local seq,id,p,list = buffer:match("^anatomy:v3|profile|(%d+)|(%d+)|([a-z]+)|([a-z,]+)$")
    if seq == pending.seq and id == targetId and pending.kind == "profile" and knownProfiles[p] then
        local nextAllowed = {}
        if p == "unknown" then
            if list ~= "none" then return end
        else
            local canonical = {}
            for part in list:gmatch("[a-z]+") do
                if not profileRegions[p][part] or nextAllowed[part] then return end
                nextAllowed[part] = true
                canonical[#canonical+1] = part
            end
            if #canonical == 0 or table.concat(canonical,",") ~= list then return end
        end
        profile, allowed = p, nextAllowed
        cancelPending()
        status = p == "unknown" and "Perfil nao cadastrado" or (p == "rat" and "Rato / quadrupede" or (p == "spectral" and "Espectral / teste" or "Humanoide / teste"))
        refresh()
        return
    end
    local aseq,aid,mode,region = buffer:match("^anatomy:v3|ack|(%d+)|(%d+)|([a-z]+)|([a-z]+)$")
    if aseq == pending.seq and aid == targetId and pending.kind == "req" and mode == pending.mode and region == pending.region then
        confirmed = pending
        cancelPending()
        status = "Selecao validada / teste"
        refresh()
        return
    end
    local rseq,rid,reason = buffer:match("^anatomy:v3|reject|(%d+)|(%d+)|([a-z]+)$")
    if rseq == pending.seq and rid == targetId then
        cancelPending()
        if reason == "target" or reason == "profile" then
            profile, allowed, confirmed = nil, nil, nil
            status = "Alvo/perfil invalido. Consulte."
        else status = "Regiao rejeitada" end
        refresh()
    end
end

local function request(mode, region)
    if not profile or profile == "unknown" then return false end
    if not ((mode == "auto" and region == "none") or (mode == "manual" and allowed and allowed[region])) then return false end
    return startRequest("req", mode, region)
end

local function poll()
    pollEvent = nil
    if not owned or not window or not g_game.isOnline() then return end
    syncTarget()
    pollEvent = scheduleEvent(poll,250)
end

local function closeSession()
    cancelPending()
    if cooldownEvent then removeEvent(cooldownEvent); cooldownEvent=nil end
    if pollEvent then removeEvent(pollEvent); pollEvent=nil end
    targetId,targetName,profile,allowed,confirmed=nil,nil,nil,nil,nil
    status="Selecione um alvo"
    if owned then owned=false; ProtocolGame.unregisterExtendedOpcode(OPCODE) end
    if window then window:destroy(); window=nil end
    if button then button:setOn(false) end
end

function show()
    if not eligible() then return false end
    if window then window:setVisible(true); if button then button:setOn(true) end; syncTarget(); return true end
    local ok = pcall(ProtocolGame.registerExtendedOpcode, OPCODE, receive)
    if not ok then g_logger.error("[Authoral Anatomy] Opcode 240 ocupado."); return false end
    owned = true
    local built, err = pcall(function()
        local parent = modules.game_interface.getLeftPanel()
        if not parent or not parent:isVisible() then parent=modules.game_interface.getRightPanel() end
        assert(parent,"Dock indisponivel")
        window=g_ui.loadUI("anatomy",parent)
        assert(window,"UI ausente")
        child("auto").onClick=function()
            if not profile or profile=="unknown" then queryProfile() else request("auto","none") end
        end
        eachPiece(function(id, region, isRat)
            local selected=region
            child(id).onClick=function()
                if (profile == "rat") == isRat then request("manual",selected) end
            end
            child(id):setTooltip(names[selected])
        end)
        window:setup()
        window.onClose=function() if button then button:setOn(false) end end
        window.onOpen=function() if button then button:setOn(true) end end
        for _,id in ipairs({"toggleFilterButton","contextMenuButton","newWindowButton","lockButton"}) do
            local w=child(id); if w then w:setVisible(false) end
        end
        window:setDraggable(false)
        child("closeButton").onClick=function() window:setVisible(false); if button then button:setOn(false) end end
        child("minimizeButton").onClick=function()
            if window:isOn() then window:maximize(true) else window:minimize(true) end
        end
        child("miniwindowTopBar").onDoubleClick=child("minimizeButton").onClick
        refresh()
        window:setVisible(true)
        if button then button:setOn(true) end
        syncTarget()
        pollEvent=scheduleEvent(poll,250)
    end)
    if not built then closeSession(); g_logger.error("[Authoral Anatomy] UI: "..tostring(err)); return false end
    return true
end
local function toggle()
    if window and window:isExplicitlyVisible() then window:setVisible(false); if button then button:setOn(false) end
    else show() end
end
local function onStart() if eligible() then show() end end
local function onTarget() if owned and window then syncTarget() end end
function init()
    if normalized(g_resources.getWorkDir()) ~= "c:/mmorpg/art-lab/client-render"
        or normalized(g_resources.getWriteDir()) ~= "c:/mmorpg/art-lab/profile-render" then return end
    button=modules.game_mainpanel.addToggleButton("authoralAnatomyButton","Anatomia","/authoral_anatomy/art/icon",toggle,false,99999)
    button:setOn(false)
    connect(g_game,{onGameStart=onStart,onGameEnd=closeSession,onAttackingCreatureChange=onTarget})
    connected=true
    onStart()
end
function terminate()
    if connected then disconnect(g_game,{onGameStart=onStart,onGameEnd=closeSession,onAttackingCreatureChange=onTarget}); connected=false end
    closeSession()
    if button then button:destroy(); button=nil end
end
