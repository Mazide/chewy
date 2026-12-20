import {useEffect,useRef,useState} from 'react';
import {ChewyPose} from './ChewyPose';
import {CustomChewy} from './CustomChewy';
import {poses} from './chewy-pose';
import {useMotionEnabled} from './useCampTravel';
import './chewy-poses.css';

export default {title:'Мастерская/Чуви',id:'chewy-poses',parameters:{layout:'fullscreen',controls:{disable:true}}};
const views=['Анфас','Три четверти','Профиль','Со спины в ¾','Спина','Со спины в ¾','Профиль','Три четверти'];
const bestAngle=id=>['stand','jump','stretch','wave'].includes(id)?0:65;
function Board(){
  const [angle,setAngle]=useState(0),[pose,setPose]=useState('stand'),[playing,play]=useState(true);
  const [cycle,tick]=useState(.18);
  const drag=useRef(null);
  const enabled=useMotionEnabled(playing);
  useEffect(()=>{
    if(!enabled)return;
    let last=performance.now(),id;
    function next(now){
      const dt=Math.min(80,now-last);
      if(dt>=30){
        last=now;
        if(pose==='stand')setAngle(n=>(n+dt*.046)%360);
        else tick(n=>(n+dt/(pose==='run'?520:pose==='walk'?850:1800))%1);
      }
      id=requestAnimationFrame(next);
    }
    id=requestAnimationFrame(next);
    return ()=>cancelAnimationFrame(id);
  },[enabled,pose]);
  function rotate(n){setAngle(n);if(pose==='stand')play(false)}
  return <main className="chewy-board" lang="ru">
    <header><h1>Чуви в движении</h1><button onClick={()=>play(!playing)}>{enabled?'Пауза':pose==='stand'?'Вращать':'Оживить'}</button></header>
    <div className="pose-stage" onPointerDown={e=>{
      drag.current={x:e.clientX,angle};
      e.currentTarget.setPointerCapture(e.pointerId);
      if(pose==='stand')play(false);
    }} onPointerMove={e=>{
      if(drag.current)rotate(((drag.current.angle+(e.clientX-drag.current.x)*.8)%360+360)%360);
    }} onLostPointerCapture={()=>{drag.current=null}}>
      <ChewyPose angle={angle} pose={pose} cycle={cycle}/></div>
    <label>Ракурс <input type="range" min="0" max="360" value={Math.round(angle)} onChange={e=>rotate(+e.target.value)}/><b>{Math.round(angle)}°</b></label>
    <section>{views.map((label,i)=><button key={i} aria-label={label} onClick={()=>rotate(i*45)} aria-pressed={Math.round(angle/45)%8===i}>
      <ChewyPose angle={i*45}/>{label}</button>)}</section>
    <h2>Основные позы</h2>
    <section className="pose-list">{Object.entries(poses).map(([id,label])=><button key={id} aria-label={label} aria-pressed={pose===id} onClick={()=>{setPose(id);setAngle(bestAngle(id));tick(id==='run'?.11:.22);play(true)}}>
      <ChewyPose angle={bestAngle(id)} pose={id} cycle={id==='run'?.11:.22}/>{label}</button>)}</section>
    <h2>Слева оригинал, справа поворотная модель</h2><div className="pose-pair"><CustomChewy/><ChewyPose/></div>
  </main>;
}
export const Turn={name:'Поворот и позы',render:()=><Board/>};

import quarter from '../../../content-pipeline/art-review/for-review/chewy-quarter.png';
import profile from '../../../content-pipeline/art-review/for-review/chewy-profile.png';
import front from '../../../content-pipeline/rive/hero-video-pilot/chewy/assets/frame-000.png';
import rearQuarter from '../../../content-pipeline/art-review/for-review/chewy-rear-quarter.png';
import back from '../../../content-pipeline/art-review/for-review/chewy-back.png';

const drawings=[front,quarter,profile,rearQuarter,back];
function DrawingBoard(){
  const [index,select]=useState(0);
  const frame=Math.min(index,8-index);
  return <main className="chewy-board" lang="ru">
    <h1>Поворот Чуви</h1>
    <div className="chewy-drawings">
      {drawings.map((src,i)=><button key={src} onClick={()=>select(i)}>
        <img src={src} alt=""/>{views[i]}
      </button>)}
    </div>
    <div className="chewy-angles">
      <button aria-label="Предыдущий ракурс" onClick={()=>select((index+7)%8)}>←</button>
      <img src={drawings[frame]} alt={views[index]} style={{transform:index>4?'scaleX(-1)':undefined}}/>
      <button aria-label="Следующий ракурс" onClick={()=>select((index+1)%8)}>→</button>
    </div>
    <label>Ракурс<input type="range" min="0" max="360" step="45" value={index*45}
      onChange={e=>select(Number(e.target.value)/45)}/><b>{index*45}°</b></label>
  </main>;
}
export const Drawing={name:'Поворот по рисункам',render:()=><DrawingBoard/>};

import {QuarterChewy} from './QuarterChewy';
import {outfits,hats} from './JourneyLife';

function Pivot({look}){
  const [progress,setProgress]=useState(0);
  const position=useRef(0);
  const [goal,aim]=useState(0);
  const [loop,repeat]=useState(false);
  const [slow,slowDown]=useState(false);
  const motion=useMotionEnabled(true);
  useEffect(()=>{
    if(position.current===goal)return;
    function update(p){
      position.current=p;
      setProgress(p);
    }
    if(!motion){update(goal);return;}
    const start=performance.now();
    const from=position.current;
    const duration=Math.abs(goal-from)*(slow?2100:680);
    let frame;
    function draw(now){
      const t=Math.max(0,(now-start)/duration);
      update(t>=1?goal:from+(goal-from)*t);
      if(t<1)frame=requestAnimationFrame(draw);
    }
    frame=requestAnimationFrame(draw);
    return ()=>cancelAnimationFrame(frame);
  },[goal,slow,motion]);
  useEffect(()=>{
    if(!motion||!loop||progress!==goal)return;
    const pause=setTimeout(()=>aim(goal===1?0:1),480);
    return ()=>clearTimeout(pause);
  },[motion,loop,progress,goal]);
  const jump=p=>{repeat(false);position.current=p;aim(p);setProgress(p);};
  return <>
    <div className="pivot-stage" data-progress={progress}>
      <QuarterChewy {...look} progress={progress}/>
    </div>
    <div className="pivot-tools">
      <button onClick={()=>aim(goal>=.5?0:1)}>{goal>=.5?'Вернуться в анфас':'Повернуться вправо'}</button>
      <button aria-pressed={loop&&motion} disabled={!motion} onClick={()=>repeat(!loop)}>Повтор</button>
      <button aria-pressed={slow} disabled={!motion} onClick={()=>slowDown(!slow)}>Замедлить</button>
    </div>
    <label>Поворот<input type="range" min="0" max="1" step="0.001" value={progress} onChange={e=>jump(Number(e.target.value))}/>{Math.round(progress*45)}°</label>
  </>;
}

function Fitting({pivot=false}){
  const [outfit,dress]=useState('classic');
  const [hat,wear]=useState('none');
  const props={appearance:outfits[outfit][1],headwearId:hat==='none'?null:hat};
  return <main className="chewy-board fitting" lang="ru">
    <header><h1>{pivot?'Поворот в три четверти':'Примерка в три четверти'}</h1>
      {!pivot&&<a href="/iframe.html?id=chewy-poses--pivot-study&amp;viewMode=story" target="_top">Посмотреть поворот</a>}
    </header>
    {pivot?<Pivot look={props}/>:
    <div className="fitting-row">
      <figure><img src={quarter} alt="Исходный рисунок"/><figcaption>Эскиз</figcaption></figure>
      <figure><QuarterChewy {...props}/><figcaption>Три четверти</figcaption></figure>
      <figure><CustomChewy {...props}/><figcaption>Анфас</figcaption></figure>
    </div>}
    {[[outfits,outfit,dress,'Комплект'],[hats,hat,wear,'Головной убор']].map(([items,value,set,label])=>
      <fieldset key={label}><legend>{label}</legend>
        {Object.entries(items).map(([id,item])=><button key={id} aria-pressed={value===id} onClick={()=>set(id)}>
          {Array.isArray(item)?item[0]:item}
        </button>)}
      </fieldset>)}
  </main>;
}
export const Wardrobe={name:'Примерка в три четверти',render:()=><Fitting/>};
export const PivotStudy={name:'Переход в три четверти',render:()=><Fitting pivot/>};
