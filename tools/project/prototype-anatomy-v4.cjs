'use strict';
// v0.4 offline bilateral anatomical action resolver. No runtime, persistence or resource scheduler.
// Run: node tools/project/prototype-anatomy-v4.cjs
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


// Body sides are from the creature's own perspective. Preserve total auto-selection weight.
// This is a provisional offline balance experiment, not native combat.
const sideGroups={arms:["leftarm","rightarm"],hands:["lefthand","righthand"],legs:["leftleg","rightleg"],feet:["leftfoot","rightfoot"]};
function expandBilateral(c){
 const keys=k=>sideGroups[k]||[k];
 const expandMap=(map,divide)=>Object.fromEntries(Object.entries(map).flatMap(([k,v])=>keys(k).map(z=>[z,divide?v/keys(k).length:v])));
 c.regions=Object.fromEntries(Object.entries(c.regions).flatMap(([k,[weight,accuracy]])=>keys(k).map(z=>[z,[weight/keys(k).length,accuracy]])));
 c.profiles=Object.fromEntries(Object.entries(c.profiles).map(([k,v])=>[k,v.flatMap(keys)]));
 for(const w of Object.values(c.weapons))w.regions=expandMap(w.regions,false);
 for(const d of Object.values(c.actions))if(d.fixed)d.fixed=expandMap(d.fixed,true);
 // A low strike is a single-leg action, not an automatic attack on both legs.
 delete c.actions.lowStrike.fixed;
 c.actions.lowStrike.allowed=sideGroups.legs.slice();
 return c;
}
expandBilateral(settings);

function clamp(x,min,max){return Math.min(max,Math.max(min,x));}

function sum(xs){return xs.reduce((a,b)=>a+b,0);}

function effect(x,curve){if(!Number.isFinite(x)||x<0)throw Error("invalid progression");if(curve==="linear")return x/160;if(curve==="sublinear")return .625*(x/100)**.8;if(curve==="original")return x/(x+60);throw Error("unknown curve");}

function mean(values,weights,curve){return sum(Object.entries(weights).map(([k,w])=>w*effect(values[k],curve)));}

function actor(base,c){return {stats:Object.fromEntries(base.stats.map(k=>[k,40])),disciplines:Object.fromEntries(base.disciplines.map(k=>[k,60])),techniques:Object.fromEntries(Object.keys(c.actions).map(k=>[k,60])),mass:80,weapon:"sword",fatigue:1,injuries:{}};}

function target(c,profile="humanoid",armor=[]){if(!Object.hasOwn(c.profiles,profile))throw Error("unknown profile");return {profile,hp:1000,maxHp:1000,evasion:.10,armor,injuries:{}};}

function penalties(inj,c){
 const v=k=>clamp((inj[k]||0)/c.injuries.max,0,1),p=c.injuries.penaltyMax;
 const arm=side=>Math.max(v(side+"arm"),.6*v(side+"hand"));
 const hand=side=>v(side+"hand");
 const step=side=>Math.max(v(side+"leg"),.8*v(side+"foot"));
 const left=step("left"),right=step("right");
 // Symmetric mean is a temporary aggregate; weapon-hand and stance are separate future inputs.
 return {power:1-p*(arm("left")+arm("right"))/2,
 accuracy:1-p*Math.max((hand("left")+hand("right"))/2,.6*v("head")),
 movement:1-p*(left+right)/2,
 leftStep:1-p*left,rightStep:1-p*right,
 leftArm:1-p*arm("left"),rightArm:1-p*arm("right"),
 concentration:1-p*Math.max(v("head"),.5*v("chest")),
 staminaRegen:1-p*Math.max(v("abdomen"),v("chest"))};
}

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
 for(const map of [a.injuries,t.injuries])for(const [k,v] of Object.entries(map))if(!Object.hasOwn(c.regions,k)||!Number.isFinite(v)||v<0||v>c.injuries.max)throw Error("invalid injury");
 for(const k of Object.keys(t.injuries))if(!profile.includes(k))throw Error("injury on absent region");
 for(const layer of t.armor)for(const k of Object.keys(layer.coverage))if(!profile.includes(k))throw Error("coverage on absent region");
 const eligible=profile.filter(k=>w.regions[k]>0&&(!d.allowed||d.allowed.includes(k)));
 if(!eligible.length)throw Error("no eligible region");
 if(!d.fixed&&i.mode==="manual"&&!eligible.includes(i.region))throw Error("invalid manual region");
 if(d.fixed&&!Object.keys(d.fixed).some(k=>eligible.includes(k)))throw Error("no eligible fixed region");
 return {d,w,eligible};
}

function chance(a,t,key,region,mode,base,c,curve){
 const d=c.actions[key],w=c.weapons[d.weapon],p=penalties(a.injuries,c),q=power(a,key,base,c,curve);
 if(!c.profiles[t.profile].includes(region)||!(w.regions[region]>0)||(d.allowed&&!d.allowed.includes(region)))return 0;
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
 let tests=0;const check=(ok,label)=>{if(!ok)throw Error(label);tests++},near=(a,b)=>Math.abs(a-b)<1e-8;
 const a=actor(base,c),bare=target(c),hit=()=>0,miss=()=>.999999;
 const fire=(key,t=bare,region="leftfoot",mode="manual",rng=hit)=>resolve({...a,weapon:c.actions[key].weapon},t,{action:key,mode,region,distance:1,lineOfSight:true},base,c,"sublinear",rng);
 const reject=(fn,label)=>{let ok=false;try{fn()}catch{ok=true}check(ok,label)};
 check(c.profiles.humanoid.length===11,"eleven regions");
 check(c.profiles.spectral.length===4,"spectral regions");
 check(near(sum(Object.values(c.regions).map(r=>r[0])),15),"total auto weight conserved");
 for(const [g,[l,r]] of Object.entries(sideGroups)){
  check(near(c.regions[l][0],c.regions[r][0]),g+" symmetric weight");
  const x=fire("slash",bare,l),y=fire("slash",bare,r);
  check(x.detail.length===1&&x.detail[0].region===l&&x.next.injuries[l]>0&&!Object.hasOwn(x.next.injuries,r),g+" left isolated");
  check(y.detail[0].region===r&&y.next.injuries[r]>0&&!Object.hasOwn(y.next.injuries,l),g+" right isolated");
  check(near(x.applied,y.applied),g+" symmetric baseline");
  const both=fire("slash",x.next,r);
  check(both.next.injuries[l]===x.next.injuries[l]&&both.next.injuries[r]>0,g+" independent accumulation");
  check(near(bare.hp-both.next.hp,x.applied+both.applied),g+" single global hp");
  const armor=target(c,"humanoid",[{material:"plate",coverage:{[l]:1}}]);
  check(fire("slash",armor,l).applied<x.applied,g+" left armor works");
  check(near(fire("slash",armor,r).applied,y.applied),g+" right unarmored");
 }
 const foot=fire("slash"),both=fire("slash",foot.next,"rightfoot");
 check(foot.penalties.leftStep<1&&foot.penalties.rightStep===1,"one foot step");
 check(both.penalties.movement<foot.penalties.movement,"bilateral mobility");
 check(near(penalties({leftfoot:100},c).movement,.88),"one foot illustrative cap");
 check(near(penalties({leftfoot:100,rightfoot:100},c).movement,.76),"both feet illustrative cap");
 check(near(penalties({leftleg:100,rightleg:100},c).movement,.7),"bounded legs");
 check(penalties({lefthand:100},c).rightArm===1,"opposite arm unaffected");
 check(penalties({leftarm:100},c).leftArm<1,"left arm local penalty");
 for(const key of Object.keys(c.actions)){
  const d=c.actions[key],t=fire(key,bare,"chest","auto");
  check(near(sum(Object.values(d.channels)),1),key+" channel fractions");
  check(near(sum(t.detail.map(z=>z.budget)),t.raw),key+" damage budget");
  check(t.applied<=t.raw+1e-8&&near(t.next.hp,bare.hp-t.applied),key+" HP ledger");
  check(t.detail.every(z=>c.profiles.humanoid.includes(z.region)),key+" valid regions");
 }
 const low=fire("lowStrike",bare,"leftleg");
 check(low.detail.length===1&&low.detail[0].region==="leftleg","single low strike");
 reject(()=>fire("lowStrike",bare,"chest"),"low strike wrong region");
 const sweep=fire("sweep",bare);
 check(sweep.detail.length===4&&near(sweep.detail.find(d=>d.region==="leftarm").budget,sweep.raw*.175)&&near(sweep.detail.find(d=>d.region==="rightarm").budget,sweep.raw*.175),"sweep explicitly bilateral, budget split");
 const partial=fire("sweep",target(c,"spectral"));
 check(partial.detail.some(d=>!d.reachable)&&partial.applied<partial.raw,"missing regions not redistributed");
 reject(()=>fire("slash",bare,"feet"),"group id rejected");
 reject(()=>fire("slash",target(c,"spectral"),"leftfoot"),"absent limb rejected");
 reject(()=>fire("punch",bare,"leftfoot"),"unreachable foot rejected");
 reject(()=>fire("slash",{...bare,injuries:{feet:20}}),"legacy injury key rejected");
 reject(()=>fire("slash",target(c,"humanoid",[{material:"plate",coverage:{feet:1}}])),"legacy coverage rejected");
 check(fire("slash",bare,"leftfoot","manual",miss).applied===0,"miss no injury");
 check(Object.keys(bare.injuries).length===0,"immutable initial target");
 const lethal=fire("sweep",{...bare,hp:1});
 check(near(lethal.applied,1)&&lethal.next.hp===0,"lethal global HP capped");
 return {tests,example:{oneFoot:foot.next.injuries,bothFeet:both.next.injuries,oneMovement:foot.penalties.movement,bothMovement:both.penalties.movement}};
}
if(require.main===module)console.log(JSON.stringify(runTests(base,settings),null,2));
module.exports={settings,actor,target,power,chance,protection,resolve,penalties,runTests};
