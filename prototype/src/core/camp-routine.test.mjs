import {test} from 'node:test';
import assert from 'node:assert/strict';
import {activities,nextActivity} from './camp-routine.js';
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
