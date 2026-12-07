-- Run from repository root with Lua 5.4: lua tools/project/anatomy-target/test-client.lua
local count=0
local function check(v,label) assert(v,label);count=count+1 end
local online,dead,character,world,version=true,false,'Render Tester','Render Lab',1511
local work,profile='C:/MMORPG/art-lab/client-render/','C:/MMORPG/art-lab/profile-render/'
local hooks,callback,window,button,target
local sent,events,errors={},{},{}
local now=0
local function widget()
 return {visible=true,enabled=true,setVisible=function(s,v)s.visible=v end,isVisible=function(s)return s.visible end,isExplicitlyVisible=function(s)return s.visible end,setEnabled=function(s,v)s.enabled=v end,setText=function(s,v)s.text=v end,setColor=function(s,v)s.color=v end,setImageColor=function(s,v)s.tint=v end,setOn=function(s,v)s.on=v end,isOn=function(s)return s.on end,setTooltip=function(s,v)s.tooltip=v end,setDraggable=function(s,v)s.draggable=v end,setup=function()end,destroy=function(s)s.destroyed=true end,minimize=function(s)s.on=true end,maximize=function(s)s.on=false end}
end
local function creature(id,name)
 return {id=id,name=name,dead=false,removed=false,getId=function(s)return s.id end,getName=function(s)return s.name end,isDead=function(s)return s.dead end,isRemoved=function(s)return s.removed end}
end
local protocol={sendExtendedOpcode=function(_,op,s)assert(op==240);sent[#sent+1]=s end}
g_resources={getWorkDir=function()return work end,getWriteDir=function()return profile end}
g_game={isOnline=function()return online end,isDead=function()return dead end,getProtocolVersion=function()return version end,getWorldName=function()return world end,getLocalPlayer=function()return {getName=function()return character end}end,getAttackingCreature=function()return target end,getProtocolGame=function()return protocol end}
ProtocolGame={registerExtendedOpcode=function(op,f)assert(op==240 and not callback,'occupied');callback=f end,unregisterExtendedOpcode=function(op)assert(op==240 and callback);callback=nil end}
g_logger={error=function(s)errors[#errors+1]=s end}
function connect(_,h)hooks=h end
function disconnect(_,h)assert(hooks.onGameStart==h.onGameStart and hooks.onGameEnd==h.onGameEnd and hooks.onAttackingCreatureChange==h.onAttackingCreatureChange);hooks=nil end
function scheduleEvent(fn,ms)local e={fn=fn,time=now+ms};events[#events+1]=e;return e end
function removeEvent(e)e.cancelled=true end
local function advance(ms)
 local finish=now+ms
 while true do
  local first
  for _,e in ipairs(events)do if not e.cancelled and not e.fired and e.time<=finish and (not first or e.time<first.time)then first=e end end
  if not first then break end
  now=first.time;first.fired=true;first.fn()
 end
 now=finish
end
local ids={'auto','head','chest','abdomen','armL','armR','handL','handR','legL','legR','footL','footR','profileTitle','figure','confirmed','status','closeButton','minimizeButton','miniwindowTopBar','toggleFilterButton','contextMenuButton','newWindowButton','lockButton'}
local dock=widget()
modules={game_interface={getLeftPanel=function()return dock end,getRightPanel=function()return dock end},game_mainpanel={addToggleButton=function(id,desc,icon,toggle)button=widget();button.toggle=toggle;return button end}}
g_ui={loadUI=function(name,parent)assert(name=='anatomy' and parent==dock);window=widget();window.children={};for _,id in ipairs(ids)do window.children[id]=widget()end;window.recursiveGetChildById=function(s,id)return s.children[id]end;return window end}
local function c(id)return window.children[id] end
local function selectTarget(t)target=t;hooks.onAttackingCreatureChange()end
local function receive(s)callback(protocol,240,s)end
local hum='head,chest,abdomen,leftarm,rightarm,lefthand,righthand,leftleg,rightleg,leftfoot,rightfoot'
local spec='head,chest,leftarm,rightarm'
local function last()return sent[#sent]end
local function ack(seq,id,mode,region)receive('anatomy:v3|ack|'..seq..'|'..id..'|'..mode..'|'..region)end
local function answer(seq,id,p,parts)receive('anatomy:v3|profile|'..seq..'|'..id..'|'..p..'|'..parts)end
local a,b=creature(123,'Anatomy Sentinel'),creature(456,'Anatomy Echo')
dofile('tools/project/anatomy-target/anatomy.lua')
init();check(callback and window.visible and button.on,'init');check(not c('figure').visible and c('profileTitle').text=='SEM ALVO' and not c('auto').enabled,'no target');check(#sent==0,'no query without target')
selectTarget(a);check(c('profileTitle').text=='Anatomy Sentinel' and not c('figure').visible,'target title');advance(179);check(#sent==0,'native attack grace');advance(1);check(last()=='anatomy:v3|profile|1|123','profile query')
answer(1,456,'spectral',spec);check(not c('figure').visible,'wrong ID ignored');answer(1,123,'humanoid',hum);check(c('figure').visible and c('footR').visible and c('footL').visible,'humanoid regions');advance(1250);check(c('footR').enabled,'ready');c('footR').onClick();check(last()=='anatomy:v3|req|2|123|manual|leftfoot','left foot request');check(c('footR').tint=='#e8b66f' and c('footL').tint=='#b6c2c8','pending tint');ack(2,123,'manual','leftfoot');check(c('footR').tint=='#72e6bf' and c('footL').tint=='#b6c2c8','ACK independent')
advance(1250);c('footL').onClick();check(last()=='anatomy:v3|req|3|123|manual|rightfoot','right foot request');selectTarget(b);check(c('confirmed').text=='Confirmado: nenhum' and not c('figure').visible,'target switch reset');ack(3,123,'manual','rightfoot');check(c('confirmed').text=='Confirmado: nenhum','old ACK ignored');advance(1250);check(last()=='anatomy:v3|profile|4|456','queued latest profile');answer(4,456,'spectral',spec);advance(1250);check(c('head').visible and c('armL').visible and not c('footL').visible and not c('handR').enabled,'spectral region filter');local before=#sent;c('footL').onClick();check(#sent==before,'invalid region blocked');c('armR').onClick();check(last()=='anatomy:v3|req|5|456|manual|leftarm','spectral arm');
selectTarget(a);selectTarget(b);ack(5,456,'manual','leftarm');check(c('confirmed').text=='Confirmado: nenhum','A-B-A stale ACK ignored');advance(1250);check(last()=='anatomy:v3|profile|6|456','latest same ID new nonce');answer(6,456,'spectral',spec);advance(1250);c('auto').onClick();check(last()=='anatomy:v3|req|7|456|auto|none','auto request');ack(7,456,'auto','none');check(c('confirmed').text=='Confirmado: Automatico','auto ack');b.dead=true;advance(250);check(c('profileTitle').text=='SEM ALVO' and not c('figure').visible and not c('auto').enabled,'death poll reset');b.dead=false
selectTarget(a);advance(1250);check(last()=='anatomy:v3|profile|8|123','query after death');answer(8,123,'unknown','none');advance(1250);check(not c('figure').visible and c('status').text=='Perfil nao cadastrado' and c('auto').text=='Consultar anatomia','unknown no fake profile');c('auto').onClick();check(last()=='anatomy:v3|profile|9|123','manual requery');advance(3500);check(c('status').text=='Sem resposta. Tente consultar.' and c('auto').enabled,'timeout recovery');answer(9,123,'humanoid',hum);check(not c('figure').visible,'late profile ignored');c('auto').onClick();receive('anatomy:v3|reject|10|123|target');check(c('status').text=='Alvo/perfil invalido. Consulte.','reject recovery')
c('closeButton').onClick();check(not window.visible and not button.on,'close');check(show() and window.visible and button.on,'reopen');c('minimizeButton').onClick();check(window.on,'minimize');c('minimizeButton').onClick();check(not window.on,'maximize');online=false;hooks.onGameEnd();check(not callback and window.destroyed,'logout cleanup');local old=#sent;advance(5000);check(#sent==old,'cancel timers');online=true;target=nil;hooks.onGameStart();check(callback and not c('figure').visible,'relogin');terminate();check(not callback and not hooks and button.destroyed,'terminate');
local other=function()end;callback=other;init();check(callback==other and #errors==1,'foreign callback protected');terminate();check(callback==other,'foreign callback retained');callback=nil
character='MVP Administrator';init();check(not callback,'wrong player');terminate();character='Render Tester';version=1525;init();check(not callback,'wrong protocol');terminate();version=1511;world='Other';init();check(not callback,'wrong world');terminate();world='Render Lab';work='C:/MMORPG/otclient';init();check(not callback and not hooks,'wrong workdir');terminate();work='C:/MMORPG/art-lab/client-render';profile='C:/MMORPG/otclient';init();check(not callback and not hooks,'wrong profile');terminate()
print('PASS '..count..' client mock assertions')
