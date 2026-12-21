import {useEffect,useState} from 'react';
import {ChewyGesture} from './ChewyGesture';
import {duration,gestures} from './chewy-gestures';
import {outfits,hats} from './JourneyLife';
import {useMotionEnabled} from './useCampTravel';
import './chewy-gestures.css';

export default {title:'Мастерская/Жесты Чуви',id:'chewy-gestures',parameters:{layout:'fullscreen',controls:{disable:true}}};

const cycle=Math.max(...Object.keys(gestures).map(duration))+450;
export function Lab(){
  const motion=useMotionEnabled(true);
  const [playing,play]=useState(motion);
  const [time,seek]=useState(0);
  const [slow,slowDown]=useState(false);
  const [look,dress]=useState('classic');
  const [hat,wear]=useState('none');
  useEffect(()=>{if(!motion)play(false)},[motion]);
  useEffect(()=>{
    if(!playing)return;
    let id,last=performance.now();
    function tick(now){
      const dt=Math.min(80,Math.max(0,now-last));
      last=now;
      seek(t=>(t+dt*(slow?.35:1))%cycle);
      id=requestAnimationFrame(tick);
    }
    id=requestAnimationFrame(tick);
    return ()=>cancelAnimationFrame(id);
  },[playing,slow]);
  function pauseAt(t){play(false);seek(t)}
  return <main className="gesture-lab">
    <header><h1>Жесты Чуви</h1>
      <select aria-label="Одежда" value={look} onChange={e=>dress(e.target.value)}>
        {Object.entries(outfits).map(([k,[label]])=><option key={k} value={k}>{label}</option>)}
      </select>
      <select aria-label="Головной убор" value={hat} onChange={e=>wear(e.target.value)}>
        {Object.entries(hats).map(([k,label])=><option key={k} value={k}>{label}</option>)}
      </select>
    </header>
    <section>{Object.entries(gestures).map(([key,{label,peak}])=>
      <button key={key} onClick={()=>pauseAt(peak)} title="Показать ключевую позу">
        <ChewyGesture action={key} time={time} appearance={outfits[look][1]} headwearId={hat==='none'?null:hat}/>
        <strong>{label}</strong>
      </button>)}</section>
    <footer>
      <button onClick={()=>play(!playing)}>{playing?'Пауза':'Пуск'}</button>
      <button onClick={()=>{seek(0);play(true)}}>Сначала</button>
      <input type="range" aria-label="Время" min="0" max={cycle} value={Math.round(time)} onChange={e=>pauseAt(+e.target.value)}/>
      <output>{(time/1000).toFixed(2)} с</output>
      <button aria-pressed={slow} onClick={()=>slowDown(!slow)}>×0,35</button>
    </footer>
  </main>;
}
