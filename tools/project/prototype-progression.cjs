// Standalone experimental model. Run: node tools/project/prototype-progression.cjs
// No game runtime, DB, filesystem writes or dependencies. All values provisional.
'use strict';
const config = {
  "stats": [
    "strength",
    "agility",
    "dexterity",
    "constitution",
    "intelligence",
    "perception",
    "willpower",
    "spirit"
  ],
  "disciplines": [
    "physical",
    "unarmed",
    "blades",
    "arcane",
    "elemental",
    "vital"
  ],
  "curve": {
    "stat": 60,
    "discipline": 60,
    "technique": 60
  },
  "magnitude": {
    "stats": 1,
    "discipline": 0.65,
    "technique": 0.8
  },
  "tempo": {
    "stats": 0.35,
    "technique": 0.15
  },
  "efficiency": {
    "discipline": 0.25,
    "technique": 0.15
  },
  "actions": {
    "punch": {
      "kind": "damage",
      "base": 20,
      "seconds": 1.2,
      "cost": 10,
      "resource": "stamina",
      "stats": {
        "strength": 0.55,
        "agility": 0.25,
        "dexterity": 0.2
      },
      "tempo": {
        "agility": 0.65,
        "dexterity": 0.35
      },
      "disciplines": {
        "physical": 0.3,
        "unarmed": 0.7
      },
      "massWeight": 0.25,
      "weaponWeight": 0
    },
    "thrust": {
      "kind": "damage",
      "base": 24,
      "seconds": 1.5,
      "cost": 12,
      "resource": "stamina",
      "stats": {
        "strength": 0.35,
        "dexterity": 0.45,
        "perception": 0.2
      },
      "tempo": {
        "agility": 0.4,
        "dexterity": 0.6
      },
      "disciplines": {
        "physical": 0.3,
        "blades": 0.7
      },
      "massWeight": 0,
      "weaponWeight": 0.4
    },
    "fireball": {
      "kind": "damage",
      "base": 32,
      "seconds": 2.1,
      "cost": 20,
      "resource": "mana",
      "stats": {
        "intelligence": 0.45,
        "spirit": 0.4,
        "willpower": 0.15
      },
      "tempo": {
        "intelligence": 0.6,
        "dexterity": 0.15,
        "willpower": 0.25
      },
      "disciplines": {
        "arcane": 0.35,
        "elemental": 0.65
      },
      "massWeight": 0,
      "weaponWeight": 0
    },
    "heal": {
      "kind": "healing",
      "base": 28,
      "seconds": 2,
      "cost": 18,
      "resource": "mana",
      "stats": {
        "spirit": 0.5,
        "intelligence": 0.25,
        "willpower": 0.25
      },
      "tempo": {
        "intelligence": 0.45,
        "willpower": 0.4,
        "dexterity": 0.15
      },
      "disciplines": {
        "arcane": 0.35,
        "vital": 0.65
      },
      "massWeight": 0,
      "weaponWeight": 0
    }
  }
};
const vectors = {
  "physical": {
    "stats": [
      65,
      45,
      40,
      45,
      10,
      15,
      10,
      10
    ],
    "disciplines": [
      100,
      90,
      90,
      30,
      25,
      25
    ],
    "techniques": [
      110,
      90,
      20,
      20
    ]
  },
  "magical": {
    "stats": [
      10,
      15,
      15,
      30,
      65,
      15,
      45,
      45
    ],
    "disciplines": [
      30,
      25,
      25,
      100,
      90,
      90
    ],
    "techniques": [
      20,
      20,
      110,
      90
    ]
  },
  "generalist": {
    "stats": [
      30,
      30,
      30,
      30,
      30,
      30,
      30,
      30
    ],
    "disciplines": [
      60,
      60,
      60,
      60,
      60,
      60
    ],
    "techniques": [
      60,
      60,
      60,
      60
    ]
  }
};
function saturation(value,scale) {
  if(!Number.isFinite(value)||value<0||!Number.isFinite(scale)||scale<=0) throw Error("invalid progression input");
  return value/(value+scale);
}

function weighted(values,weights,scale){
  return Object.entries(weights).reduce((sum,[key,weight])=>sum+weight*saturation(values[key],scale),0);
}

function makeBuild(v,c){
  const record=(keys,vals)=>Object.fromEntries(keys.map((k,i)=>[k,vals[i]]));
  return {stats:record(c.stats,v.stats),disciplines:record(c.disciplines,v.disciplines),techniques:record(Object.keys(c.actions),v.techniques),mass:80,weapon:1};
}

function evaluate(build,key,c){
  const a=c.actions[key]; if(!a) throw Error("unknown action");
  const s=weighted(build.stats,a.stats,c.curve.stat);
  const d=weighted(build.disciplines,a.disciplines,c.curve.discipline);
  const t=saturation(build.techniques[key],c.curve.technique);
  const tempo=weighted(build.stats,a.tempo,c.curve.stat);
  if(!Number.isFinite(build.mass)||build.mass<=0||!Number.isFinite(build.weapon)||build.weapon<=0) throw Error("invalid body/weapon input");
  const massFactor=1+a.massWeight*(2*saturation(build.mass,80)-1);
  const weaponFactor=1+a.weaponWeight*(2*saturation(build.weapon,1)-1);
  const magnitude=a.base*(1+c.magnitude.stats*s+c.magnitude.discipline*d+c.magnitude.technique*t)*massFactor*weaponFactor;
  const seconds=a.seconds/(1+c.tempo.stats*tempo+c.tempo.technique*t);
  const cost=a.cost*(1-c.efficiency.discipline*d-c.efficiency.technique*t);
  return {kind:a.kind,resource:a.resource,magnitude,seconds,cost,perSecond:magnitude/seconds,resourcePerSecond:cost/seconds};
}

function runTests(c,v){
  const sum=a=>a.reduce((x,y)=>x+y,0);
  const check=(ok,label)=>{if(!ok)throw Error(label);return label};
  const tests=[];
  const builds=Object.fromEntries(Object.entries(v).map(([k,b])=>[k,makeBuild(b,c)]));
  for(const [name,b] of Object.entries(v)) tests.push(check(sum(b.stats)===240&&sum(b.disciplines)===360&&sum(b.techniques)===240,"equal budgets "+name));
  for(const [key,a] of Object.entries(c.actions)){
    for(const weights of [a.stats,a.tempo,a.disciplines]) tests.push(check(Math.abs(sum(Object.values(weights))-1)<1e-9,"normalized weights "+key));
    const p=evaluate(builds.physical,key,c),m=evaluate(builds.magical,key,c),g=evaluate(builds.generalist,key,c);
    const physical=key==="punch"||key==="thrust";
    tests.push(check(physical?p.magnitude>g.magnitude&&g.magnitude>m.magnitude:m.magnitude>g.magnitude&&g.magnitude>p.magnitude,"specialist ordering "+key));
    for(const out of [p,m,g]) tests.push(check([out.magnitude,out.seconds,out.cost,out.perSecond,out.resourcePerSecond].every(x=>Number.isFinite(x)&&x>0),"finite positive "+key));
  }
  const b=builds.generalist;
  const change=(field,key,value)=>({...b,[field]:{...b[field],[key]:value}});
  const e=(build,key)=>evaluate(build,key,c);
  const practiced=change("techniques","punch",100);
  tests.push(check(e(practiced,"punch").magnitude>e(b,"punch").magnitude&&e(practiced,"thrust").magnitude===e(b,"thrust").magnitude,"individual mastery isolation"));
  const shared=change("disciplines","physical",100);
  tests.push(check(e(shared,"punch").magnitude>e(b,"punch").magnitude&&e(shared,"thrust").magnitude>e(b,"thrust").magnitude&&e(shared,"fireball").magnitude===e(b,"fireball").magnitude,"shared discipline transfer"));
  const arcane=change("disciplines","arcane",100);
  tests.push(check(e(arcane,"fireball").magnitude>e(b,"fireball").magnitude&&e(arcane,"heal").magnitude>e(b,"heal").magnitude,"shared magical discipline"));
  const heavy={...b,mass:120};
  tests.push(check(e(heavy,"punch").magnitude>e(b,"punch").magnitude&&e(heavy,"fireball").magnitude===e(b,"fireball").magnitude,"mass specificity"));
  const fast=change("stats","agility",60);
  tests.push(check(e(fast,"punch").seconds<e(b,"punch").seconds&&e(fast,"punch").magnitude>e(b,"punch").magnitude,"agility affects tempo and impact"));
  tests.push(check(saturation(20,60)-saturation(0,60)>saturation(100,60)-saturation(80,60),"diminishing marginal contribution"));
  let rejected=false;try{saturation(-1,60)}catch{rejected=true}tests.push(check(rejected,"invalid input rejected"));
  return {tests,results:Object.fromEntries(Object.entries(builds).map(([name,build])=>[name,Object.fromEntries(Object.keys(c.actions).map(key=>[key,evaluate(build,key,c)]))]))};
}

if (require.main === module) console.log(JSON.stringify(runTests(config,vectors),null,2));
module.exports = {config,vectors,saturation,makeBuild,evaluate,runTests};
