-- Run from Canary repository root: lua tools/project/anatomy-panel/test.lua
-- Mocks UI, protocol, timers and game lifecycle. Does not load OTClient or touch runtime.
local checks=0
local function check(v, msg) assert(v, msg); checks=checks+1 end
local path='C:/MMORPG/art-lab/client-render/'
local profile='C:/MMORPG/art-lab/profile-render/'
local char='Render Tester'
local world='Render Lab'
local version=1511
local online=true
local registered, hooks, win
local events, sent, errors = {}, {}, {}
local throwSend, throwUI=false,false
local protocol={sendExtendedOpcode=function(self,code,msg) if throwSend then error('send failed') end; sent[#sent+1]={code,msg} end}
g_resources={getWorkDir=function() return path end,getWriteDir=function() return profile end}
g_game={isOnline=function() return online end,getProtocolVersion=function() return version end,getWorldName=function() return world end,getLocalPlayer=function() return {getName=function() return char end} end,getProtocolGame=function() return protocol end}
ProtocolGame={registerExtendedOpcode=function(op,fn) assert(op==240); assert(not registered,'collision');registered=fn end,unregisterExtendedOpcode=function(op) assert(op==240); assert(registered);registered=nil end}
g_logger={error=function(s) errors[#errors+1]=s end}
function connect(_,h) hooks=h end
function disconnect(_,h) assert(hooks.onGameStart==h.onGameStart and hooks.onGameEnd==h.onGameEnd);hooks=nil end
function scheduleEvent(fn,ms) local e={fn=fn,ms=ms};events[#events+1]=e;return e end
function removeEvent(e) e.cancelled=true end
local function fire(ms) for _,e in ipairs(events) do if e.ms==ms and not e.cancelled and not e.fired then e.fired=true;e.fn() end end end
local ids={'auto','head','chest','abdomen','arms','hands','legs','feet','confirmed','status','hide'}
g_ui={displayUI=function(name) assert(name=='anatomy');if throwUI then error('UI error') end;local children={};for _,id in ipairs(ids) do children[id]={setEnabled=function(self,v) self.enabled=v end,setText=function(self,v) self.text=v end} end;win={children=children,getChildById=function(self,id) return self.children[id] end,show=function(self) self.visible=true end,raise=function() end,hide=function(self) self.visible=false end,destroy=function(self) self.destroyed=true end};return win end}
local function click(id) win.children[id].onClick() end
local function status() return win.children.status.text end
local function confirmed() return win.children.confirmed.text end
local function ack(msg,op) registered(protocol,op or 240,msg) end
dofile('tools/project/anatomy-panel/anatomy.lua')
init();check(win.visible and registered and hooks,'init');check(confirmed()=='Confirmado: nenhum','initial')
click('chest');check(sent[1][2]=='anatomy:v1|req|1|manual|chest','manual request');check(not win.children.auto.enabled,'pending disabled')
click('auto');check(#sent==1,'pending block');ack('anatomy:v1|ack|1|manual|head');check(confirmed()=='Confirmado: nenhum','wrong region ignored');ack('anatomy:v1|ack|9|manual|chest');check(confirmed()=='Confirmado: nenhum','wrong nonce ignored');ack('anatomy:v1|ack|1|manual|chest',241);check(confirmed()=='Confirmado: nenhum','wrong opcode ignored');ack('anatomy:v1|ack|1|manual|chest');check(confirmed()=='Confirmado: Torax','manual ack');check(not win.children.auto.enabled,'cooldown block');fire(1200);check(win.children.auto.enabled,'cooldown release');fire(3500);check(status()=='Resposta recebida do servidor','timeout cancelled')
click('auto');check(sent[2][2]=='anatomy:v1|req|2|auto|none','auto request');ack('anatomy:v1|ack|2|auto|none');check(confirmed()=='Confirmado: Automatico','auto ack');fire(1200)
click('head');ack('anatomy:v1|reject|3|invalid');check(status()=='Solicitacao rejeitada' and confirmed()=='Confirmado: Automatico','reject preserves confirmation');fire(1200)
click('hands');fire(1200);check(not win.children.auto.enabled,'pending after cooldown');fire(3500);check(status()=='Sem resposta. Tente novamente.' and win.children.auto.enabled,'timeout');ack('anatomy:v1|ack|4|manual|hands');check(confirmed()=='Confirmado: Automatico','late ignored')
throwSend=true;click('feet');check(status()=='Falha ao enviar. Tente novamente.','send failure');throwSend=false;fire(1200);check(win.children.auto.enabled,'send recovery');click('legs');check(sent[#sent][2]=='anatomy:v1|req|6|manual|legs','nonce monotonic and region');click('hide');check(not win.visible,'hide');check(show() and win.visible,'reopen');online=false;hooks.onGameEnd();check(not registered and win.destroyed,'logout cleanup');fire(1200);fire(3500);online=true;hooks.onGameStart();check(registered and confirmed()=='Confirmado: nenhum','new session reset');click('abdomen');check(sent[#sent][2]=='anatomy:v1|req|7|manual|abdomen','nonce across sessions');terminate();check(not hooks and not registered and win.destroyed,'terminate')
local other=function() end;registered=other;init();check(registered==other and #errors==1,'collision protected');terminate();check(registered==other,'foreign callback preserved');registered=nil
char='MVP Administrator';init();check(not registered,'wrong character');terminate();char='Render Tester';world='Other';init();check(not registered,'wrong world');terminate();world='Render Lab';version=1525;init();check(not registered,'wrong version');terminate();version=1511;profile='C:/MMORPG/otclient';init();check(not registered and not hooks,'wrong profile');terminate();profile='C:/MMORPG/art-lab/profile-render';path='C:/MMORPG/otclient';init();check(not registered and not hooks,'wrong workdir');terminate();path='C:/MMORPG/art-lab/client-render';throwUI=true;init();check(not registered and #errors==2,'UI failure unregisters owned callback');terminate()
print('PASS '..checks..' mocked Lua checks')
