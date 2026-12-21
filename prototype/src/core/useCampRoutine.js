import {shelterRoutineType} from './shelter-cycle';
import {useCallback,useEffect,useRef,useState,useSyncExternalStore} from 'react';
import {nextActivity} from './camp-routine';

function subscribe(fn){
  document.addEventListener('visibilitychange',fn);
  return ()=>document.removeEventListener('visibilitychange',fn);
}
const visible=()=>!document.hidden;

export function useCampRoutine({manual,auto,enabled,scene,phase,stage,shelter,onAction}){
  const [camp,setCamp]=useState({active:false,time:'day'});
  const [activity,setActivity]=useState(null);
  const [journal,setJournal]=useState(false);
  const [meal,setMeal]=useState(false);
  const last=useRef(null);
  const shown=useSyncExternalStore(subscribe,visible);
  const time=phase==='auto'?camp.time:phase;
  const key=[scene,time,stage,shelter].join('/');
  const allow=camp.active&&shown&&!journal&&enabled;
  const autonomous=allow&&auto&&manual==='idle'&&!meal;
  const active=autonomous&&activity?.key===key?activity.name:null;
  const target=meal&&camp.active&&shown&&!journal?'joy':active||manual;
  const report=useCallback((active,time,celebrate)=>{
    setCamp({active,time});
    if(celebrate)setMeal(true);
  },[]);
  const choose=key=>{
    if(key==='joy'){setMeal(true);return;}
    setMeal(false);
    setActivity(null);
    onAction(target===key?'idle':key);
  };
  useEffect(()=>{
    last.current=null;
    setActivity(null);
  },[key]);
  useEffect(()=>{
    if(!meal)return;
    if(!shown||!camp.active){setMeal(false);return;}
    if(journal)return;
    const id=setTimeout(()=>setMeal(false),2600);
    return ()=>clearTimeout(id);
  },[meal,shown,camp.active,journal]);
  useEffect(()=>{
    if(!autonomous){setActivity(null);return;}
    const wait=active?(active==='sleep'?15000:active==='rest'?10500:6200):last.current?14000:8500;
    const id=setTimeout(()=>{
      if(active){setActivity(null);return;}
      last.current=nextActivity(time,stage,shelterRoutineType(shelter),last.current);
      setActivity({name:last.current,key});
    },wait);
    return ()=>clearTimeout(id);
  },[active,autonomous,time,stage,shelter,key]);
  return {target,time,report,setJournal,choose,automatic:!!active};
}
