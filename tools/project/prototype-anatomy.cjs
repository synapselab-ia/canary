'use strict';
// v0.3 offline anatomical action resolver. No runtime, persistence or resource scheduler.
// Run: node tools/project/prototype-anatomy.cjs
const {config:base}=require('./prototype-progression.cjs');
const settings={
  "regions": {
    "head": [
      1,
      0.73
    ],
    "chest": [
      4,
      1
    ],
    "abdomen": [
      3,
      0.94
    ],
    "arms": [
      2,
      0.82
    ],
    "hands": [
      1,
      0.62
    ],
    "legs": [
      3,
      0.84
    ],
    "feet": [
      1,
      0.58
    ]
  },
  "profiles": {
    "humanoid": [
      "head",
      "chest",
      "abdomen",
      "arms",
      "hands",
      "legs",
      "feet"
    ],
    "spectral": [
      "head",
      "chest",
      "arms"
    ]
  },
  "materials": {
    "leather": {
      "blunt": 0.2,
      "cut": 0.38,
      "pierce": 0.22,
      "fire": 0.1
    },
    "mail": {
      "blunt": 0.15,
      "cut": 0.75,
      "pierce": 0.42,
      "fire": 0.12
    },
    "plate": {
      "blunt": 0.42,
      "cut": 0.88,
      "pierce": 0.68,
      "fire": 0.2
    },
    "ward": {
      "blunt": 0,
      "cut": 0,
      "pierce": 0,
      "fire": 0.7
    }
  },
  "weapons": {
    "fist": {
      "range": 1,
      "accuracy": 1,
      "regions": {
        "head": 0.9,
        "chest": 1,
        "abdomen": 1,
        "arms": 0.85,
        "hands": 0.75,
        "legs": 0.65,
        "feet": 0
      }
    },
    "sword": {
      "range": 1,
      "accuracy": 1,
      "regions": {
        "head": 0.82,
        "chest": 1,
        "abdomen": 1,
        "arms": 1,
        "hands": 0.78,
        "legs": 0.85,
        "feet": 0.55
      }
    },
    "mace": {
      "range": 1,
      "accuracy": 0.95,
      "regions": {
        "head": 0.75,
        "chest": 1,
        "abdomen": 0.95,
        "arms": 0.85,
        "hands": 0.65,
        "legs": 0.9,
        "feet": 0.65
      }
    },
    "focus": {
      "range": 4,
      "accuracy": 0.95,
      "regions": {
        "head": 1,
        "chest": 1,
        "abdomen": 1,
        "arms": 1,
        "hands": 0.9,
        "legs": 1,
        "feet": 0.8
      }
    }
  },
  "actions": {
    "punch": {
      "template": "punch",
      "weapon": "fist",
      "base": 20,
      "seconds": 1.2,
      "channels": {
        "blunt": 1
      }
    },
    "thrust": {
      "template": "thrust",
      "weapon": "sword",
      "base": 24,
      "seconds": 1.5,
      "channels": {
        "pierce": 1
      }
    },
    "slash": {
      "template": "thrust",
      "weapon": "sword",
      "base": 24,
      "seconds": 1.5,
      "channels": {
        "cut": 1
      }
    },
    "bash": {
      "template": "punch",
      "weapon": "mace",
      "base": 26,
      "seconds": 1.65,
      "channels": {
        "blunt": 1
      }
    },
    "flamingSlash": {
      "template": "thrust",
      "weapon": "sword",
      "base": 24,
      "seconds": 1.6,
      "channels": {
        "cut": 0.65,
        "fire": 0.35
      },
      "disciplines": {
        "physical": 0.2,
        "blades": 0.45,
        "arcane": 0.15,
        "elemental": 0.2
      },
      "stats": {
        "strength": 0.25,
        "dexterity": 0.35,
        "intelligence": 0.2,
        "spirit": 0.2
      }
    },
    "sweep": {
      "template": "thrust",
      "weapon": "sword",
      "base": 25,
      "seconds": 1.7,
      "channels": {
        "cut": 1
      },
      "fixed": {
        "arms": 0.35,
        "chest": 0.4,
        "abdomen": 0.25
      }
    },
    "lowStrike": {
      "template": "punch",
      "weapon": "fist",
      "base": 17,
      "seconds": 1.3,
      "channels": {
        "blunt": 1
      },
      "fixed": {
        "legs": 1
      }
    },
    "fireball": {
      "template": "fireball",
      "weapon": "focus",
      "base": 32,
      "seconds": 2.1,
      "channels": {
        "fire": 1
      },
      "fixed": {
        "head": 0.15,
        "chest": 0.4,
        "abdomen": 0.25,
        "arms": 0.2
      }
    }
  },
  "injuries": {
    "scale": 1.5,
    "max": 100,
    "penaltyMax": 0.3
  },
  "accuracy": {
    "min": 0.05,
    "max": 0.98,
    "manualFactor": 0.92
  }
};

function clamp(x,min,max){return Math.min(max,Math.max(min,x));}

function sum(xs){return xs.reduce((a,b)=>a+b,0);}

function effect(x,curve){if(!Number.isFinite(x)||x<0)throw Error("invalid progression");if(curve==="linear")return x/160;if(curve==="sublinear")return .625*(x/100)**.8;if(curve==="original")return x/(x+60);throw Error("unknown curve");}

function mean(values,weights,curve){return sum(Object.entries(weights).map(([k,w])=>w*effect(values[k],curve)));}

function actor(base,c){return {stats:Object.fromEntries(base.stats.map(k=>[k,40])),disciplines:Object.fromEntries(base.disciplines.map(k=>[k,60])),techniques:Object.fromEntries(Object.keys(c.actions).map(k=>[k,60])),mass:80,weapon:"sword",fatigue:1,injuries:{}};}

function target(c,profile="humanoid",armor=[]){if(!Object.hasOwn(c.profiles,profile))throw Error("unknown profile");return {profile,hp:1000,maxHp:1000,evasion:.10,armor,injuries:{}};}

function penalties(inj,c){const v=k=>clamp((inj[k]||0)/c.injuries.max,0,1),p=c.injuries.penaltyMax;return {power:1-p*Math.max(v("arms"),.6*v("hands")),accuracy:1-p*Math.max(v("hands"),.6*v("head")),movement:1-p*Math.max(v("legs"),.8*v("feet")),concentration:1-p*Math.max(v("head"),.5*v("chest")),staminaRegen:1-p*Math.max(v("abdomen"),v("chest"))};}

function power(a,key,base,c,curve){
 const d=c.actions[key],t=base.actions[d.template],w=d.disciplines||t.disciplines,s=mean(a.stats,d.stats||t.stats,curve),disc=mean(a.disciplines,w,curve),skill=effect(a.techniques[key],curve),speed=mean(a.stats,t.tempo,curve),p=penalties(a.injuries,c);
 const body=d.weapon==="fist"?1+t.massWeight*(2*a.mass/(a.mass+80)-1):1, fatigue=clamp(a.fatigue,.65,1);
 return {raw:d.base*(1+base.magnitude.stats*s+base.magnitude.discipline*disc+base.magnitude.technique*skill)*body*fatigue*(d.weapon==="focus"?p.concentration:p.power),seconds:d.seconds/(1+base.tempo.stats*speed+base.tempo.technique*skill)/fatigue,accuracyBase:.64+.16*effect(a.stats.dexterity,"original")+.14*effect(a.stats.perception,"original")+.12*effect(a.techniques[key],"original")+.08*mean(a.disciplines,w,"original")};
}

function validate(a,t,i,c){
 if(!Object.hasOwn(c.actions,i.action))throw Error("unknown action");
 const d=c.actions[i.action],w=c.weapons[d.weapon],profile=c.profiles[t.profile];
 if(a.weapon!==d.weapon)throw Error("wrong weapon");
 if(!Object.hasOwn(c.profiles,t.profile)||!Number.isFinite(t.hp)||!Number.isFinite(t.maxHp)||t.hp<=0||t.hp>t.maxHp||!Number.isFinite(t.evasion)||t.evasion<0||t.evasion>1)throw Error("invalid target");
 if(!["auto","manual"].includes(i.mode))throw Error("invalid mode");
 if(!Number.isFinite(i.distance)||i.distance<0||i.distance>w.range||i.lineOfSight!==true)throw Error("out of reach");
 if(!Number.isFinite(a.mass)||a.mass<=0||!Number.isFinite(a.fatigue)||a.fatigue<0||a.fatigue>1)throw Error("invalid actor");
 for(const map of [a.injuries,t.injuries])for(const v of Object.values(map))if(!Number.isFinite(v)||v<0||v>c.injuries.max)throw Error("invalid injury");
 const eligible=profile.filter(k=>w.regions[k]>0);
 if(!eligible.length)throw Error("no eligible region");
 if(!d.fixed&&i.mode==="manual"&&!eligible.includes(i.region))throw Error("invalid manual region");
 if(d.fixed&&!Object.keys(d.fixed).some(k=>eligible.includes(k)))throw Error("no eligible fixed region");
 return {d,w,eligible};
}

function chance(a,t,key,region,mode,base,c,curve){
 const d=c.actions[key],w=c.weapons[d.weapon],p=penalties(a.injuries,c),q=power(a,key,base,c,curve);
 if(!c.profiles[t.profile].includes(region)||!(w.regions[region]>0))return 0;
 return clamp((q.accuracyBase-t.evasion)*w.accuracy*w.regions[region]*c.regions[region][1]*(mode==="manual"&&!d.fixed?c.accuracy.manualFactor:1)*p.accuracy*clamp(a.fatigue,.65,1),c.accuracy.min,c.accuracy.max);
}

function protection(t,region,channel,c){
 let residual=1;
 for(const layer of t.armor){
  if(!Object.hasOwn(c.materials,layer.material))throw Error("unknown material");
  const coverage=layer.coverage[region]??0;
  if(!Number.isFinite(coverage)||coverage<0||coverage>1)throw Error("invalid coverage");
  residual*=1-coverage*c.materials[layer.material][channel];
 }return residual;
}

function roll(rng){const x=rng();if(!Number.isFinite(x)||x<0||x>=1)throw Error("invalid roll");return x;}

function pick(eligible,c,rng){let x=roll(rng)*sum(eligible.map(k=>c.regions[k][0]));for(const k of eligible){x-=c.regions[k][0];if(x<0)return k;}throw Error("invalid weight");}

function resolve(a,t,i,base,c,curve="sublinear",rng=Math.random){
 const {d,eligible}=validate(a,t,i,c),p=power(a,i.action,base,c,curve);
 const allocations=d.fixed?Object.entries(d.fixed):[[i.mode==="manual"?i.region:pick(eligible,c,rng),1]];
 const detail=allocations.map(([region,share])=>{
  const budget=p.raw*share,reachable=eligible.includes(region),accuracy=reachable?chance(a,t,i.action,region,i.mode,base,c,curve):0,hit=reachable&&roll(rng)<accuracy;
  const channels=Object.entries(d.channels).map(([channel,fraction])=>{const raw=budget*fraction;return {channel,raw,damage:hit?raw*protection(t,region,channel,c):0};});
  return {region,budget,accuracy,hit,reachable,channels,damage:sum(channels.map(x=>x.damage))};
 });
 const potential=sum(detail.map(x=>x.damage)),applied=Math.min(t.hp,potential),factor=potential>0?applied/potential:0,injuries={...t.injuries};
 for(const d of detail){d.applied=d.damage*factor;if(d.applied>0)injuries[d.region]=clamp((injuries[d.region]||0)+d.applied/t.maxHp*100*c.injuries.scale,0,c.injuries.max);}
 return {raw:p.raw,seconds:p.seconds,mode:d.fixed?"fixed":i.mode,detail,applied,next:{...t,hp:t.hp-applied,injuries},penalties:penalties(injuries,c)};
}

function runTests(base,c){
 let tests=0;const check=(ok,label)=>{if(!ok)throw Error(label);tests++},near=(x,y)=>Math.abs(x-y)<1e-8;
 const a=actor(base,c),bare=target(c),plate=target(c,"humanoid",[{material:"plate",coverage:{chest:1,abdomen:1}}]),spectral=target(c,"spectral"),hit=()=>0,miss=()=>.999999;
 const fire=(key,t=bare,mode="manual",region="chest",rng=hit,over={})=>resolve({...a,weapon:c.actions[key].weapon},t,{action:key,mode,region,distance:1,lineOfSight:true,...over},base,c,"sublinear",rng);
 const rejects=(fn,label)=>{let yes=false;try{fn()}catch{yes=true}check(yes,label);};
 for(const [k,d] of Object.entries(c.actions)){
  check(near(sum(Object.values(d.channels)),1),k+" channels");
  if(d.fixed)check(near(sum(Object.values(d.fixed)),1),k+" regions");
  for(const t of [bare,plate,spectral]){
   if(d.fixed&&!Object.keys(d.fixed).some(z=>c.profiles[t.profile].includes(z)&&c.weapons[d.weapon].regions[z]>0)){rejects(()=>fire(k,t,"auto"),k+" incompatible profile");continue;}
   const x=fire(k,t,"auto");
   check(x.detail.every(d=>d.accuracy>=0&&d.accuracy<=1),k+" accuracy");
   check(near(x.raw,sum(x.detail.map(d=>d.budget))),k+" budget");
   check(x.applied<=x.raw+1e-8&&x.applied>=0,k+" conservation");
   check(near(t.hp-x.applied,x.next.hp),k+" hp ledger");
   check(x.detail.every(d=>near(d.budget,sum(d.channels.map(y=>y.raw)))),k+" channels ledger");
   check(Object.values(x.next.injuries).every(v=>v>=0&&v<=100),k+" injury bounds");
  }
 }
 const slash=fire("slash"),armored=fire("slash",plate);
 check(armored.applied<slash.applied,"armor");
 check(near(fire("slash",plate,"manual","arms").applied,fire("slash",bare,"manual","arms").applied),"exposed region");
 check(fire("thrust",plate).applied>armored.applied,"pierce vs cut on plate");
 check(fire("bash",plate).applied>armored.applied,"blunt vs cut on plate");
 check(fire("slash",bare,"manual","chest").detail[0].accuracy>fire("slash",bare,"manual","hands").detail[0].accuracy,"regional accuracy");
 check(!near(fire("punch",bare,"manual","hands").detail[0].accuracy,fire("slash",bare,"manual","hands").detail[0].accuracy),"weapon accuracy");
 check(fire("slash",bare,"auto","feet",()=>.1).detail[0].region!=="feet","auto ignores manual region");
 const forced=fire("lowStrike",bare,"manual","head");check(forced.detail[0].region==="legs"&&forced.mode==="fixed","fixed region");
 const multi=fire("sweep");check(multi.detail.length===3&&near(multi.applied,multi.raw),"multi no amplification");
 const partial=fire("sweep",spectral);check(partial.detail.some(d=>!d.reachable)&&partial.applied<partial.raw,"unavailable share not reassigned");
 const mixed=fire("flamingSlash",plate);check(mixed.detail[0].channels.length===2&&mixed.detail[0].channels[1].damage>mixed.detail[0].channels[0].damage,"mixed mitigated independently");
 const missed=fire("slash",bare,"manual","chest",miss);check(missed.applied===0&&Object.keys(missed.next.injuries).length===0&&missed.next.hp===bare.hp,"miss");
 const lethal=fire("sweep",{...bare,hp:1});check(near(lethal.applied,1)&&lethal.next.hp===0&&near(sum(lethal.detail.map(d=>d.applied)),1),"overkill ledger");
 check(Object.keys(bare.injuries).length===0,"immutable target");
 rejects(()=>fire("punch",bare,"manual","feet"),"unreachable region");
 rejects(()=>fire("slash",spectral,"manual","legs"),"missing region");
 rejects(()=>fire("lowStrike",spectral),"missing fixed region");
 rejects(()=>fire("slash",bare,"manual","chest",hit,{distance:2}),"range");
 rejects(()=>fire("slash",bare,"manual","chest",hit,{lineOfSight:false}),"visibility");
 rejects(()=>resolve({...a,weapon:"fist"},bare,{action:"slash",mode:"auto",distance:1,lineOfSight:true},base,c),"weapon");
 rejects(()=>fire("slash",bare,"bad"),"mode");
 rejects(()=>fire("slash",{...bare,hp:0}),"dead");
 rejects(()=>fire("slash",target(c,"humanoid",[{material:"plate",coverage:{chest:1.1}}])),"coverage");
 const injured={...a,injuries:{arms:100,hands:100}};
 check(power(injured,"slash",base,c,"sublinear").raw<power(a,"slash",base,c,"sublinear").raw,"injury power");
 check(chance(injured,bare,"slash","chest","manual",base,c,"sublinear")<chance(a,bare,"slash","chest","manual",base,c,"sublinear"),"injury accuracy");
 check(near(penalties({legs:100,feet:100},c).movement,.7),"bounded penalty");
 const trained={...a,techniques:{...a.techniques,slash:100}};
 check(power(trained,"slash",base,c,"sublinear").raw>power(a,"slash",base,c,"sublinear").raw&&near(power(trained,"thrust",base,c,"sublinear").raw,power(a,"thrust",base,c,"sublinear").raw),"individual proficiency");
 const rows={};for(const k of ["punch","slash","thrust","bash","flamingSlash"]){rows[k]={};for(const [id,t] of [["bare",bare],["leather",target(c,"humanoid",[{material:"leather",coverage:{chest:1}}])],["mail",target(c,"humanoid",[{material:"mail",coverage:{chest:1}}])],["plate",plate]]){const x=fire(k,t);rows[k][id]={raw:x.raw,damage:x.applied,accuracy:x.detail[0].accuracy,expected:x.applied*x.detail[0].accuracy};}}
 const accuracy={};for(const k of ["punch","slash","thrust","bash"]){accuracy[k]={};for(const z of ["head","chest","hands","legs"])accuracy[k][z]=fire(k,bare,"manual",z).detail[0].accuracy;}
 return {tests,rows,accuracy,multi:multi.detail.map(d=>({region:d.region,budget:d.budget,applied:d.applied})),multiRaw:multi.raw,partialRaw:partial.raw,partialApplied:partial.applied,mixed:mixed.detail[0].channels,injury:penalties({arms:70,hands:40,legs:50},c)};
}

if(require.main===module) console.log(JSON.stringify(runTests(base,settings),null,2));
module.exports={settings,actor,target,power,chance,protection,resolve,penalties,runTests};
