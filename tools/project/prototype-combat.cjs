'use strict';
// Experimental offline combat model. Run node tools/project/prototype-combat.cjs
// Expected-value hits, fixed timestep, no game runtime or DB. All parameters provisional.
const {config:base,vectors} = require('./prototype-progression.cjs');
const settings = {
  "dt": 0.1,
  "limit": 90,
  "healThreshold": 0.55,
  "policies": [
    "original",
    "linear",
    "sublinear"
  ],
  "pools": {
    "hp": [
      140,
      4
    ],
    "stamina": [
      80,
      2,
      1
    ],
    "mana": [
      60,
      3,
      1
    ]
  },
  "regen": {
    "stamina": [
      2.4,
      0.035
    ],
    "mana": [
      1.6,
      0.035,
      0.015
    ]
  },
  "fatigue": {
    "threshold": 0.4,
    "minImpact": 0.65,
    "minTempo": 0.65
  },
  "targets": {
    "neutral": {
      "hp": 1500,
      "physicalResist": 0.15,
      "fireResist": 0.15,
      "evasion": 0.15,
      "incoming": 8,
      "physicalShare": 0.7
    },
    "armored": {
      "hp": 1500,
      "physicalResist": 0.55,
      "fireResist": 0.1,
      "evasion": 0.12,
      "incoming": 8,
      "physicalShare": 0.8
    },
    "fireward": {
      "hp": 1500,
      "physicalResist": 0.1,
      "fireResist": 0.65,
      "evasion": 0.18,
      "incoming": 8,
      "physicalShare": 0.25
    }
  }
};

function effect(x,policy){
 if(!Number.isFinite(x)||x<0)throw Error("invalid stat");
 if(policy==="original")return x/(x+60);
 if(policy==="linear")return x/160;
 if(policy==="sublinear")return .625*Math.pow(x/100,.8);
 throw Error("invalid curve");
}

function mean(record,weights,policy){return Object.entries(weights).reduce((n,[k,w])=>n+w*effect(record[k],policy),0);}

function buildFrom(v,base){const record=(keys,vals)=>Object.fromEntries(keys.map((k,i)=>[k,vals[i]]));return {stats:record(base.stats,v.stats),disciplines:record(base.disciplines,v.disciplines),techniques:record(Object.keys(base.actions),v.techniques),mass:80,weapon:1};}

function pools(b,c){const s=b.stats,p=c.pools,r=c.regen;return {hp:p.hp[0]+p.hp[1]*s.constitution,stamina:p.stamina[0]+p.stamina[1]*s.constitution+p.stamina[2]*s.strength,mana:p.mana[0]+p.mana[1]*s.spirit+p.mana[2]*s.willpower,staminaRegen:r.stamina[0]+r.stamina[1]*s.constitution,manaRegen:r.mana[0]+r.mana[1]*s.spirit+r.mana[2]*s.willpower};}

function action(b,key,base,c,policy,target,state,max){
 const a=base.actions[key];if(!a)throw Error("unknown action");
 const s=mean(b.stats,a.stats,policy),d=mean(b.disciplines,a.disciplines,policy),t=effect(b.techniques[key],policy),speed=mean(b.stats,a.tempo,policy);
 const boundedD=mean(b.disciplines,a.disciplines,"original"),boundedT=effect(b.techniques[key],"original");
 const cost=a.cost*(1-base.efficiency.discipline*boundedD-base.efficiency.technique*boundedT);
 const ratio=state[a.resource]/max[a.resource], fatigue=Math.min(1,Math.max(0,ratio/c.fatigue.threshold));
 const mass=1+a.massWeight*(2*b.mass/(b.mass+80)-1),weapon=1+a.weaponWeight*(2*b.weapon/(b.weapon+1)-1);
 const magnitude=a.base*(1+base.magnitude.stats*s+base.magnitude.discipline*d+base.magnitude.technique*t)*mass*weapon*(c.fatigue.minImpact+(1-c.fatigue.minImpact)*fatigue);
 const seconds=a.seconds/(1+base.tempo.stats*speed+base.tempo.technique*t)/(c.fatigue.minTempo+(1-c.fatigue.minTempo)*fatigue);
 const accuracy=a.kind==="healing"?1:Math.max(.05,Math.min(.99,.65+ .15*effect(b.stats.dexterity,"original")+.15*effect(b.stats.perception,"original")+.2*boundedT-target.evasion));
 const resist=a.kind==="healing"?0:(key==="fireball"?target.fireResist:target.physicalResist);
 return {key,kind:a.kind,resource:a.resource,cost,seconds,accuracy,magnitude,effective:magnitude*accuracy*(1-resist)};
}

function simulate(b,base,c,policy,target,allowed=["punch","thrust","fireball","heal"]){
 const max=pools(b,c),s={hp:max.hp,stamina:max.stamina,mana:max.mana},counts=Object.fromEntries(Object.keys(base.actions).map(k=>[k,0]));
 let enemy=target.hp,active=null,damage=0,healing=0,spent={mana:0,stamina:0},wait=0,min={mana:s.mana,stamina:s.stamina},trace=[],time=0,hitDamage=0;
 const physicalMit=.25*effect(b.stats.constitution,"original")+.15*effect(b.stats.agility,"original");
 const magicMit=.25*effect(b.stats.willpower,"original")+.10*effect(b.stats.spirit,"original");
 const incoming=target.incoming*(target.physicalShare*(1-physicalMit)+(1-target.physicalShare)*(1-magicMit));
 for(let tick=0;tick<Math.round(c.limit/c.dt)&&enemy>1e-9&&s.hp>0;tick++){
   if(!active){
     const choices=allowed.map(k=>action(b,k,base,c,policy,target,s,max)).filter(a=>s[a.resource]+1e-9>=a.cost);
     const heal=choices.find(a=>a.kind==="healing");
     const best=choices.filter(a=>a.kind==="damage").sort((a,z)=>z.effective/z.seconds-a.effective/a.seconds)[0];
     const next=(s.hp/max.hp<c.healThreshold&&heal)?heal:best;
     if(next){s[next.resource]=Math.max(0,s[next.resource]-next.cost);spent[next.resource]+=next.cost;active={...next,left:next.seconds};min[next.resource]=Math.min(min[next.resource],s[next.resource]);}
     else wait+=c.dt;
   }
   const inc=Math.min(s.hp,incoming*c.dt);s.hp-=inc;hitDamage+=inc;
   s.stamina=Math.min(max.stamina,s.stamina+max.staminaRegen*c.dt);s.mana=Math.min(max.mana,s.mana+max.manaRegen*c.dt);
   time=(tick+1)*c.dt;
   if(active&&s.hp>0){active.left-=c.dt;if(active.left<=1e-9){counts[active.key]++;
     if(active.kind==="damage"){const d=Math.min(enemy,active.effective);enemy-=d;damage+=d;}
     else {const h=Math.min(max.hp-s.hp,active.effective);s.hp+=h;healing+=h;}
     active=null;
   }}
   if((tick+1)%Math.round(10/c.dt)===0)trace.push({time,hp:s.hp,enemy,stamina:s.stamina,mana:s.mana});
 }
 return {outcome:enemy<=1e-9?"win":s.hp<=0?"death":"timeout",time,enemy,hp:s.hp,maxHp:max.hp,mana:s.mana,stamina:s.stamina,min,damage,healing,spent,counts,wait,hitDamage,trace};
}

function run(base,vectors,c){
 const builds=Object.fromEntries(Object.entries(vectors).map(([k,v])=>[k,buildFrom(v,base)]));
 const results={};let tests=0;const check=(ok,label)=>{if(!ok)throw Error(label);tests++};const near=(a,b)=>Math.abs(a-b)<1e-7;
 for(const p of c.policies){check(near(effect(100,p),.625),"normalized at 100");results[p]={};
 for(const [name,target] of Object.entries(c.targets)){results[p][name]={};
 for(const [id,b] of Object.entries(builds)){const out=simulate(b,base,c,p,target),max=pools(b,c);results[p][name][id]=out;
 check(out.hp>=0&&out.hp<=max.hp+1e-7&&out.mana>=0&&out.mana<=max.mana+1e-7&&out.stamina>=0&&out.stamina<=max.stamina+1e-7,"bounds");
 check(near(out.damage+out.enemy,target.hp),"damage ledger");
 check(near(max.hp-out.hitDamage+out.healing,out.hp),"health ledger");
 check(out.time<=c.limit+1e-7&&out.healing>=0&&out.wait>=0,"time ledger");
 check(out.outcome==="win"?out.enemy<1e-7:out.outcome==="death"?out.hp===0:near(out.time,c.limit),"termination");
 }}}
 const b=builds.generalist,max=pools(b,c),target=c.targets.neutral;
 const full=action(b,"punch",base,c,"linear",target,max,max),tired=action(b,"punch",base,c,"linear",target,{...max,stamina:0},max);
 check(tired.effective<full.effective&&tired.seconds>full.seconds,"fatigue penalty");
 check(action(b,"punch",base,c,"linear",c.targets.armored,max,max).effective<full.effective,"physical armor");
 check(action(b,"fireball",base,c,"linear",c.targets.fireward,max,max).effective<action(b,"fireball",base,c,"linear",target,max,max).effective,"fire resist");
 const perceptive={...b,stats:{...b.stats,perception:60}};
 check(action(perceptive,"punch",base,c,"linear",target,max,max).accuracy>full.accuracy,"perception");
 const sturdy={...b,stats:{...b.stats,constitution:60}};
 check(pools(sturdy,c).hp>max.hp&&pools(sturdy,c).staminaRegen>max.staminaRegen,"constitution");
 check(near(effect(1000,"linear")/effect(100,"linear"),10),"linear growth");
 check(effect(1000,"sublinear")>effect(1000,"original"),"sublinear not capped");
 check(JSON.stringify(simulate(b,base,c,"linear",target))===JSON.stringify(simulate(b,base,c,"linear",target)),"deterministic");
 const passive=simulate(b,base,c,"linear",target,[]);
 check(passive.damage===0&&passive.healing===0&&passive.outcome==="death","no free attack");
 const onlyPunch=simulate(b,base,c,"linear",{...target,hp:1e6,incoming:0},["punch"]);
 check(onlyPunch.wait>0&&onlyPunch.min.stamina<max.stamina*.4&&onlyPunch.outcome==="timeout","resource exhaustion");
 return {tests,results,onlyPunch};
}

if(require.main===module) console.log(JSON.stringify(run(base,vectors,settings),null,2));
module.exports={settings,effect,buildFrom,pools,action,simulate,run};
