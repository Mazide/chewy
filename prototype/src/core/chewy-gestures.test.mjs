import test from 'node:test';
import assert from 'node:assert/strict';
import {gestures,duration,sampleGesture} from './chewy-gestures.js';

for(const [key,{frames,peak}] of Object.entries(gestures)){
  test(key+' returns to rest and follows every landmark',()=>{
    const pose=time=>{
      const {lift,tilt,right,left}=sampleGesture(key,time);
      return [lift,tilt,...right,...left];
    };
    assert.deepEqual(pose(-1),pose(duration(key)+1));
    assert.notDeepEqual(pose(peak),pose(0));
    for(const [i,[ms,,lift,tilt,right,left=right]] of frames.entries()){
      assert.deepEqual(pose(ms),[lift,tilt,...right,...left]);
      if(!i)continue;
      const start=frames[i-1][0],a=pose(start),b=pose(ms);
      assert.ok(ms>start);
      for(let t=start;t<ms;t+=10){
        pose(t).forEach((v,k)=>assert.ok(v>=Math.min(a[k],b[k])&&v<=Math.max(a[k],b[k])));
      }
    }
  });
}
