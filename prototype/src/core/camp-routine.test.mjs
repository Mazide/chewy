import {test} from 'node:test';
import assert from 'node:assert/strict';
import {activities,nextActivity,chosenActivity} from './camp-routine.js';
import {route,poses,skeleton,turn,facing} from './chewy-pose.js';

test('spontaneous actions never build a missing prop or change the shelter',()=>{
  for(const phase of ['morning','day','evening','night']){
    for(const stage of [0,1,2])for(const shelter of ['tent','hammock','tipi','wagon','branch-hut']){
      const choices=activities(phase,stage,shelter);
      assert.ok(choices.length>0);
      for(const choice of choices){
        if(['warm','stock'].includes(choice))assert.ok(stage>0);
        if(['peek','sleep','rest'].includes(choice)){
          assert.equal(stage,2);
          assert.equal(shelter,choice==='rest'?'hammock':'tent');
        }
        if(choices.length>1)assert.notEqual(nextActivity(phase,stage,shelter,choice),choice);
      }
    }
  }
  assert.equal(nextActivity('morning',0,'tent'),'water');
  assert.equal(nextActivity('night',2,'tent','warm'),'sleep');
});
test('pose joints stay finite through each turn and return after one revolution',()=>{
  for(const pose of Object.keys(poses)){
    for(let angle=-180;angle<=180;angle+=5){
      const body=skeleton(angle,pose,.26);
      assert.doesNotMatch(JSON.stringify(body),/null/);
      assert.ok(body.limbs[0].shoulder[2]<=body.limbs[1].shoulder[2]+1e-6);
    }
    const a=skeleton(0,pose,.26),b=skeleton(360,pose,.26);
    assert.ok(Math.abs(a.neck[0]-b.neck[0])<.001);
  }
});
test('walk turns towards travel, then lands facing the object',()=>{
  assert.equal(turn(170,-170,.5),180);
  for(const next of Object.keys(facing)){
    const start=route('idle',next,120,-98,0,5);
    const mid=route('idle',next,120,-98,.5,5);
    const end=route('idle',next,120,-98,1,5);
    assert.equal(start.weight+end.weight,0);
    assert.equal(start.distance,0);
    assert.equal(end.distance,1);
    assert.ok(mid.angle>90&&mid.angle<180);
    assert.ok(Math.abs((end.angle-facing[next])%360)<.0001);
  }
});
test('the app keeps the routine of the story, piece by piece',async()=>{
  const {readFileSync}=await import('node:fs');
  const cases=JSON.parse(readFileSync(new URL('../../../chewy/chewyTests/RoutineCases.json',import.meta.url),'utf8'));
  assert.ok(cases.length>=100);
  for(const {phase,shelter,stages,activities:expected,first,chosen} of cases){
    assert.deepEqual(activities(phase,stages,shelter),expected,JSON.stringify({phase,shelter,stages}));
    assert.equal(nextActivity(phase,stages,shelter,undefined),first);
    for(const piece of ['garden','fire','supplies','shelter','pet'])
      assert.equal(chosenActivity(piece,phase,stages,shelter),chosen[piece]??null,piece+' '+JSON.stringify({phase,shelter,stages}));
  }
  // One stage for the whole camp is the same as that stage for every piece.
  for(const phase of ['morning','day','evening','night'])for(const stage of [0,1,2])
    assert.deepEqual(activities(phase,stage,'tent'),activities(phase,{shelter:stage,fire:stage,supplies:stage,garden:stage},'tent'));
  // The timing of useCampRoutine.js is the app's: chewy/chewy/Logic/CampRoutine.swift.
  const hook=readFileSync(new URL('./useCampRoutine.js',import.meta.url),'utf8');
  const swift=readFileSync(new URL('../../../chewy/chewy/Logic/CampRoutine.swift',import.meta.url),'utf8');
  const [,sleep,rest,act,between,first]=hook.match(/active\?\(active==='sleep'\?(\d+):active==='rest'\?(\d+):(\d+)\):last\.current\?(\d+):(\d+)/).map(Number);
  const [,celebrate]=hook.match(/setTimeout\(\(\)=>setMeal\(false\),(\d+)\)/).map(Number);
  for(const [name,ms] of Object.entries({sleep,rest,activity:act,between,first,celebration:celebrate}))
    assert.match(swift,new RegExp(`static let ${name} = ${ms/1000}\\b`),name);
});

test('Chewy is glad about any recognised meal in both apps', async () => {
  const {readFileSync} = await import('node:fs');
  // Only a ready job reaches the joy: not-food and failures never do. Unclear parts still count.
  const story = readFileSync(new URL('./ScreenStudy.jsx', import.meta.url), 'utf8');
  const session = readFileSync(new URL('../../../chewy/chewy/StorySession.swift', import.meta.url), 'utf8');
  assert.match(story, /if\(job\.status!=='ready'\|\|seenMeals\.current\.has\(job\.id\)\)continue;/);
  assert.match(story, /\n\s*if\(!initial\)pendingSmile\.current=true;/);
  assert.doesNotMatch(story, /mockOutcome!=='uncertain'/);
  assert.match(session, /if evidence\.outcome == \.food \{ gladMeal = true \}/);
});

test('a tap on a piece asks for what is built, in the words of the story', async () => {
  const {readFileSync} = await import('node:fs');
  // A tap never builds anything: what it asks for, the routine could do with the same pieces.
  for (const phase of ['morning', 'day', 'evening', 'night']) for (const stage of [0, 1, 2])
    for (const shelter of ['tent', 'hammock', 'tipi']) for (const piece of ['garden', 'fire', 'supplies', 'shelter', 'pet']) {
      const asked = chosenActivity(piece, phase, stage, shelter);
      if (!asked) continue;
      const anyTime = ['morning', 'day', 'evening', 'night'].flatMap(time => activities(time, stage, shelter));
      assert.ok(anyTime.includes(asked) || (asked === 'peek' && phase !== 'night') || (asked === 'sleep' && phase === 'night'), `${piece} ${phase} ${stage} ${shelter}`);
    }
  // The buttons of the app's pieces say what the story's buttons say, and cover the same part of them.
  const story = readFileSync(new URL('./JourneyLife.jsx', import.meta.url), 'utf8');
  const labels = JSON.parse(story.match(/export const actions=(\{[^}]*\});/)[1].replace(/(\w+):'([^']*)'/g, '"$1":"$2"'));
  const design = JSON.parse(readFileSync(new URL('../../../chewy/chewy/StoryArt/StoryDesign.json', import.meta.url), 'utf8'));
  assert.deepEqual(design.hero.actions.labels, labels);
  const css = readFileSync(new URL('./journey-camp.css', import.meta.url), 'utf8');
  const swift = readFileSync(new URL('../../../chewy/chewy/StoryCampView.swift', import.meta.url), 'utf8');
  assert.match(css, /\[data-scene-object=hero\] \.journey-hit \{width:54%;left:23%;height:68%;top:12%\}/);
  assert.match(swift, /heroArea = \[0\.23, 0\.12, 0\.54, 0\.68\]/);
  assert.match(css, /\[data-scene-object=workshop\] \.journey-hit \{inset:14% 10% 0;width:80%;height:86%\}/);
  assert.match(swift, /Tap\(zone: "workshop", piece: "shelter", area: \[0\.1, 0\.14, 0\.8, 0\.86\]\)/);
  assert.match(css, /\.journey-hit \{position:absolute;inset:0;width:100%;height:100%;[^}]*border-radius:25%/);
});
