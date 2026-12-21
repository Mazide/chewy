import {useState,useEffect} from 'react';
import {ShelterCycle} from './ShelterCycle';
import {cycleLength,shelterFrame} from './shelter-cycle';
import {collection,stylePlate} from './chewy-style';
import {outfits,hats} from './JourneyLife';
import {useMotionEnabled} from './useCampTravel';
import './shelter-cycle.css';

export default {title:'Мастерская/Сон Чуви',id:'chewy-sleep',parameters:{layout:'fullscreen',controls:{disable:true}}};
const scenes=[
  ['tent','08-conifers',99],['tipi','03-meadow',76],['wagon','01-lake',82],
].map(([id,plate,width])=>({item:collection.find(a=>a.id===id),plate,width}));
const stops=[['Сон',1250],['Пробуждение',4550],['Зевок',5440],['Доброе утро',7830],['Отбой',9650]];
export function Lab(){
  const motion=useMotionEnabled(true);
  const [close,setClose]=useState(true);
  const [playing,play]=useState(motion);
  const [time,seek]=useState(motion?0:7830);
  const [look,dress]=useState('classic');
  const [hat,wear]=useState('none');
  const [slow,slowDown]=useState(false);
  useEffect(()=>{if(!motion)play(false)},[motion]);
  useEffect(()=>{
    if(!playing)return;
    let id,last=performance.now();
    function tick(now){
      const dt=Math.max(0,Math.min(now-last,90));
      last=now;
      seek(t=>(t+dt*(slow?.35:1))%cycleLength);
      id=requestAnimationFrame(tick);
    }
    id=requestAnimationFrame(tick);
    return ()=>cancelAnimationFrame(id);
  },[playing,slow]);
  function pauseAt(t){play(false);seek(t)}
  const {night}=shelterFrame(time);
  return <main className="sleep-lab">
    <header><h1>Сон Чуви</h1>
      <button onClick={()=>setClose(!close)}>{close?'Все укрытия':'Палатка крупно'}</button>
      <select aria-label="Одежда" value={look} onChange={e=>dress(e.target.value)}>
        {Object.entries(outfits).map(([k,[label]])=><option key={k} value={k}>{label}</option>)}
      </select>
      <select aria-label="Головной убор" value={hat} onChange={e=>wear(e.target.value)}>
        {Object.entries(hats).map(([k,label])=><option key={k} value={k}>{label}</option>)}
      </select>
    </header>
    <section className={close?"sleep-detail":undefined}>
      {scenes.map(({item,plate,width})=><article key={item.id}>
        <div className="sleep-land" style={{backgroundImage:`url(${stylePlate(plate)})`}}/>
        <div className="sleep-shade" style={{opacity:night}}/>
        <div className="sleep-home" style={{width:width+'%'}}>
          <ShelterCycle item={item} time={time} appearance={outfits[look][1]} headwearId={hat==='none'?null:hat}/>
        </div>
      </article>)}
    </section>
    <nav>{stops.map(([name,at])=><button key={name} onClick={()=>pauseAt(at)}>{name}</button>)}</nav>
    <footer>
      <button onClick={()=>play(!playing)}>{playing?'Пауза':'Пуск'}</button>
      <button onClick={()=>{seek(0);play(true)}}>Сначала</button>
      <input type="range" aria-label="Время" min="0" max={cycleLength} value={Math.round(time)} onChange={e=>pauseAt(+e.target.value)}/>
      <button aria-pressed={slow} onClick={()=>slowDown(!slow)}>×0,35</button>
    </footer>
  </main>;
}
