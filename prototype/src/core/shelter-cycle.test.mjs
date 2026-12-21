import test from 'node:test';
import assert from 'node:assert/strict';
import {cycleLength,doors,shelterFrame,shelterRoutineType,tentPose} from './shelter-cycle.js';
import {activities} from './camp-routine.js';
import {collection} from './style-series.js';

for(const id of Object.keys(doors)){
  test(id+' uses the shared wake and sleep routine only when built',()=>{
    const item=collection.find(item=>item.id===id);
    assert.equal(item.slot,'shelter');
    assert.ok(item.stages[2]);
    for(const [phase,action] of [['morning','peek'],['night','sleep']]){
      for(const stage of [0,1,2]){
        assert.equal(activities(phase,stage,shelterRoutineType(id)).includes(action),stage===2);
      }
    }
  });
}
test('sleep is seamless and the face clears each sill on waking',()=>{
  assert.equal(shelterRoutineType('hammock'),'hammock');
  assert.equal(shelterRoutineType('branch-hut'),'branch-hut');
  for(const t of [0,cycleLength]){
    const {night,rise,sleep,breath}=shelterFrame(t);
    assert.deepEqual([night,rise,sleep,breath],[1,0,1,0]);
  }
  assert.equal(shelterFrame(7830).rise,1);
  for(let t=0;t<=cycleLength;t+=10){
    const {night,rise,sleep,breath,gesture}=shelterFrame(t);
    for(const v of [night,sleep,breath,gesture.progress])assert.ok(v>=0&&v<=1);
    assert.ok(rise>=0&&rise<=1.05);
  }
});

test('the hand pulls first and releases only after the head clears the flap',()=>{
  for(let ms=0;ms<=cycleLength;ms+=10){
    const {push,fingers,forward,reach}=tentPose(ms);
    assert.ok(push<=fingers);
    assert.ok(forward<=reach);
  }
  assert.deepEqual(tentPose(0),tentPose(cycleLength));
  assert.equal(tentPose(7830).forward,1);
});
