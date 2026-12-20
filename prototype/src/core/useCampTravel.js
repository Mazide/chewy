import {strideFrame} from './camp-stride';
import {useLayoutEffect,useRef,useState,useSyncExternalStore} from 'react';

const reduced=window.matchMedia('(prefers-reduced-motion: reduce)');
function subscribe(notify){
  reduced.addEventListener('change',notify);
  return ()=>reduced.removeEventListener('change',notify);
}
export const inShelter=action=>['peek','sleep','rest'].includes(action);

export function useMotionEnabled(motion){
  const reduce=useSyncExternalStore(subscribe,()=>reduced.matches);
  return motion&&!reduce;
}

// Read the current foot position before changing the layout. An interrupted
// walk starts at the interpolated position, even if the new goal is behind us.
export function useCampTravel(action,enabled,scene){
  const root=useRef(null);
  const running=useRef(null);
  const driver=useRef(null);
  const [state,setState]=useState({pose:action,scene});

  useLayoutEffect(()=>{
    const hero=root.current?.querySelector('[data-scene-object="hero"]');
    if(state.pose===action&&scene===state.scene&&(!state.origin||enabled))return;
    const fromDoor=inShelter(state.pose)&&!state.origin;
    const sameSpot=!state.origin&&['idle','joy'].includes(action)&&['idle','joy'].includes(state.pose);
    const animate=enabled&&hero&&scene===state.scene&&!sameSpot&&!(fromDoor&&inShelter(action));
    const origin=animate?hero.getBoundingClientRect():null;
    running.current?.cancel();
    setState({pose:action,scene,origin,fromDoor});
  },[state,action,enabled,scene]);
  useLayoutEffect(()=>{
    const hero=root.current.querySelector('[data-scene-object="hero"]');
    if(!state.origin)return;
    if(!hero)return;
    const start=state.origin, goal=hero.getBoundingClientRect();
    const x=start.left+start.width/2-goal.left-goal.width/2;
    const y=start.bottom-goal.bottom;
    const distance=Math.hypot(x,y);
    const steps=Math.max(2,Math.ceil(distance/(goal.width*.32)));
    const duration=Math.min(2250,430+steps*255);
    const entering=inShelter(state.pose);
    const distanceAt=t=>t*t*(3-2*t);
    const frames=Array.from({length:steps*16+1},(_,i)=>{
      const t=i/(steps*16),u=1-distanceAt(t);
      const size=1+u*(start.width/goal.width-1);
      const opacity=entering?Math.min(1,(1-t)*6):state.fromDoor?Math.min(1,t*6):1;
      return {transform:`translate(${x*u}px,${y*u}px) scale(${size})`,opacity};
    });
    const walk=hero.animate(frames,{duration,fill:'both'});
    running.current=walk;
    let frameId;
    function draw(){
      const t=Math.min(1,(walk.currentTime??0)/duration);
      driver.current?.(strideFrame(distanceAt(t),steps,-x,-y,goal.width));
      if(t<1)frameId=requestAnimationFrame(draw);
    }
    draw();
    walk.onfinish=()=>setState(current=>current===state?{pose:state.pose,scene:state.scene}:current);
    return ()=>{cancelAnimationFrame(frameId);walk.cancel();};
  },[state,enabled]);
  return {root,pose:state.pose,walking:!!state.origin,driver};
}
