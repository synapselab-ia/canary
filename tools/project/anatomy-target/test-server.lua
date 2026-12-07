-- Run from repository root with Lua 5.4: lua tools/project/anatomy-target/test-server.lua
local n=0
local function check(x,label) assert(x,label); n=n+1 end
DATA_DIRECTORY='data-render-lab'
local events,fixtures,packets={}, {}, {}
local seconds=100
os.time=function() return seconds end
function CreatureEvent(name) local e={};events[name]=e;function e:register() end;return e end
function NetworkMessage() local m={b={}};function m:addByte(b) self.b[#self.b+1]=b end;function m:addString(s) self.s=s end;function m:sendToPlayer(p) assert(self.b[1]==0x32 and self.b[2]==240);packets[#packets+1]=self.s;return true end;return m end
Game={createMonsterType=function(name) return {register=function(self,def) fixtures[name]=def end} end}
local t={id=4294967294,removed=false,hp=100,kind='monster',typeName='Anatomy Sentinel'}
function t:getId() return self.id end
function t:isRemoved() return self.removed end
function t:getHealth() return self.hp end
function t:getPosition() return {} end
function t:isPlayer() return self.kind=='player' end
function t:isMonster() return self.kind=='monster' end
function t:getType() return {name=function() return self.typeName end} end
local p={name='Render Tester',client=true,target=t,see=true,seeCreature=true}
function p:getName() return self.name end
function p:isUsingOtClient() return self.client end
function p:getTarget() return self.target end
function p:canSee() return self.see end
function p:canSeeCreature() return self.seeCreature end
function p:registerEvent(name) self.event=name end
dofile('tools/project/anatomy-target/server.lua')
local event=events.AuthoralAnatomyProbeV1
check(events.AuthoralAnatomyProbeLoginV1.onLogin(p) and p.event=='AuthoralAnatomyProbeV1','login')
check(fixtures['Anatomy Sentinel'].experience==0 and #fixtures['Anatomy Sentinel'].attacks==0,'passive fixture definition')
check(fixtures['Anatomy Echo'].outfit.lookType==48,'spectral fixture definition')
local function send(s,expected,op,advance)
 if advance~=false then seconds=seconds+1 end
 local before=#packets
 event.onExtendedOpcode(p,op or 240,s)
 if expected then check(#packets==before+1 and packets[#packets]==expected,s) else check(#packets==before,s) end
end
local id=tostring(t.id)
local function q(seq) return 'anatomy:v3|profile|'..seq..'|'..id end
local function req(seq,mode,part) return 'anatomy:v3|req|'..seq..'|'..id..'|'..mode..'|'..part end
local function response(kind,seq,suffix) return 'anatomy:v3|'..kind..'|'..seq..'|'..id..'|'..suffix end
send(q(1),response('profile',1,'humanoid|head,chest,abdomen,leftarm,rightarm,lefthand,righthand,leftleg,rightleg,leftfoot,rightfoot'))
send(req(2,'manual','leftfoot'),response('ack',2,'manual|leftfoot'))
send(req(3,'manual','rightfoot'),response('ack',3,'manual|rightfoot'))
send(req(4,'manual','feet'),response('reject',4,'invalid'))
send(req(5,'auto','none'),response('ack',5,'auto|none'))
send(req(6,'auto','head'),response('reject',6,'invalid'))
send(req(7,'manual','head'),nil,nil,false)
t.typeName='Anatomy Echo'
send(q(8),response('profile',8,'spectral|head,chest,leftarm,rightarm'))
send(req(9,'manual','leftfoot'),response('reject',9,'invalid'))
send(req(10,'manual','rightarm'),response('ack',10,'manual|rightarm'))
t.typeName='Other'
send(q(11),response('profile',11,'unknown|none'))
send(req(12,'auto','none'),response('reject',12,'profile'))
t.kind='player';send(q(13),response('profile',13,'humanoid|head,chest,abdomen,leftarm,rightarm,lefthand,righthand,leftleg,rightleg,leftfoot,rightfoot'))
t.kind='monster';t.typeName='Anatomy Sentinel'
p.target=nil;send(q(14),response('reject',14,'target'));p.target=t
t.id=123;send(q(15),response('reject',15,'target'));t.id=tonumber(id)
t.removed=true;send(q(16),response('reject',16,'target'));t.removed=false
t.hp=0;send(q(17),response('reject',17,'target'));t.hp=100
p.see=false;send(q(18),response('reject',18,'target'));p.see=true
p.seeCreature=false;send(q(19),response('reject',19,'target'));p.seeCreature=true
p.name='MVP Administrator';send(q(20),nil);p.name='Render Tester'
p.client=false;send(q(21),nil);p.client=true
send(q(22),nil,201)
send('anatomy:v3|profile|23|4294967296',nil)
send('anatomy:v3|profile|24|0',nil)
send('anatomy:v3|profile|1234567890|'..id,nil)
send(q(25)..string.rep('x',96),nil)
send('anatomy:v2|req|26|manual|leftfoot','anatomy:v2|ack|26|manual|leftfoot')
send('anatomy:v1|req|27|manual|feet','anatomy:v1|ack|27|manual|feet')
check(t.hp==100,'no HP effects')
print('PASS '..n..' server mock assertions')
