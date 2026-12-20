import {useEffect,useRef,useState} from 'react';
import {outfits,hats} from './JourneyLife';
import {useMotionEnabled} from './useCampTravel';
import {crossing,endFrame as lastFrame,heading} from '../../../content-pipeline/rive/hero-locomotion/travel.mjs';
import walkDemo from '../../../content-pipeline/rive/hero-locomotion/exports/chewy-motion.mp4';
import boundDemo from '../../../content-pipeline/rive/hero-locomotion/exports/chewy-bound.mp4';
import './chewy-poses.css';

export default {title:'Мастерская/Чуви в Rive',id:'chewy-motion',parameters:{layout:'fullscreen',controls:{disable:true}}};

function Preview(){
  const canvas=useRef(null);
  const [status,report]=useState('preview');
  const [paused,pause]=useState(false);
  const [slow,slower]=useState(false);
  const [route,run]=useState(0);
  const [done,finish]=useState(false);
  const [pose,choose]=useState({view:1,gait:2,outfit:0,hat:0});
  const motion=useMotionEnabled(true);
  const latest=useRef();
  latest.current={pose,slow,paused,motion,route};

  useEffect(()=>{
    if(status!=='preview')return;
    const stop=new AbortController();
    let previous,stamp=0,clock=0,raf,remaining=0,time=0,session=0;
    const context=canvas.current.getContext('2d');
    async function render(now){
      if(stop.signal.aborted)return;
      const {pose,slow,paused,motion,route}=latest.current;
      const changed=pose!==previous?.pose||session!==route;
      const playing=motion&&!paused;
      const delta=stamp?Math.min(100,now-stamp):0;
      stamp=now;
      if(playing)clock+=delta*.06*(slow?.4:1);
      if(!document.hidden&&(changed||(playing&&clock>=2))){
        const frames=playing?Math.max(1,Math.floor(clock)):1;
        const mode=pose.gait===1?1:2;
        const endFrame=lastFrame(mode);
        const next=session!==route?0:Math.min(endFrame,time+frames);
        const controls=route?crossing(next,mode):{...pose,travelX:0,travelY:0};
        // Let a turn finish before starting its return timeline.
        const view=remaining>0&&motion&&session===route?previous.view:controls.view;
        const left=Math.max(0,(previous?.view!==view?40:remaining)-frames);
        // The bounding poses are authored for the three-quarter silhouette.
        const gait=controls.gait===2&&(view!==1||left>0)?0:controls.gait;
        const params=new URLSearchParams({...pose,...controls,gait,view,frames,heading:heading(view,left)});
        try{
          const response=await fetch('http://127.0.0.1:6017/frame?'+params,{signal:AbortSignal.any([stop.signal,AbortSignal.timeout(5000)])});
          if(response.status===429){raf=requestAnimationFrame(render);return;}
          if(!response.ok)throw Error('Preview unavailable');
          const bitmap=await createImageBitmap(await response.blob());
          if(!stop.signal.aborted){
            clock=Math.max(0,clock-frames);
            if(route===latest.current.route){
              const {width,height}=canvas.current;
              context.drawImage(bitmap,0,0,width,height,0,0,width,height);
              canvas.current.dataset.live='true';
              if(route&&time!==endFrame&&next===endFrame)finish(true);
            }
            session=route;
            time=next;
            remaining=left;
            previous={pose,view};
          }
          bitmap.close();
        }catch{
          if(!stop.signal.aborted)report('video');
          return;
        }
      }
      raf=requestAnimationFrame(render);
    }
    raf=requestAnimationFrame(render);
    return ()=>{cancelAnimationFrame(raf);stop.abort();};
  },[status]);

  const groups=[['outfit','Комплект',Object.values(outfits).map(([label])=>label)],['hat','Головной убор',Object.values(hats)]];
  return <main lang="ru" className="chewy-board fitting motion-lab">
    <header><h1>{pose.gait===2?"Чуви вприпрыжку":"Чуви в движении"}</h1>
      {status==='video'?<button onClick={()=>report('preview')}>Подключить Rive</button>:
        <button onClick={()=>pause(!paused)} disabled={!motion}>{paused?'Продолжить':'Пауза'}</button>}
    </header>
    {status==='video'?<>
      <video src={pose.gait===1?walkDemo:boundDemo} autoPlay={motion} loop muted controls playsInline/>
      <p>Запись из Rive. Для управления моделью запусти локальный просмотр и нажми «Подключить Rive».</p>
    </>:<>
      <div className="motion-preview">
        <canvas ref={canvas} width={route?1152:338} height={route?828:684} aria-label="Чуви в Rive"/>
        <span>Загружаю Чуви…</span>
      </div>
      <div className="pivot-tools">
        <button disabled={!motion} onClick={()=>{
          pause(false);finish(false);run(n=>n+1);

        }}>{route?(done?'Повторить проход':'Начать заново'):'Пройтись'}</button>
        {route?<button onClick={()=>{run(0);pause(false);}}>Крупный план</button>:<>
        <button disabled={!motion} onClick={()=>{pause(false);choose({...pose,view:pose.view===1?2:1,gait:pose.gait===2?0:pose.gait});}}>
          {pose.view===1?'Повернуться ко мне':'Повернуться вправо'}
        </button>
        <button disabled={!motion} aria-pressed={pose.gait===1} onClick={()=>{pause(false);choose({...pose,gait:pose.gait===1?0:1});}}>
          {pose.gait===1?'Остановиться':'Шагать'}
        </button>
        <button disabled={!motion} aria-pressed={pose.gait===2} onClick={()=>{
          pause(false);choose({...pose,view:1,gait:pose.gait===2?0:2});
        }}>
          {pose.gait===2?'Остановиться':'Вприпрыжку'}
        </button>
        </>}
        <button disabled={!motion} aria-pressed={slow} onClick={()=>slower(!slow)}>Замедлить</button>
      </div>
      {groups.map(([key,label,items])=><fieldset key={key}><legend>{label}</legend>
        {items.map((name,i)=><button key={name} aria-pressed={pose[key]===i}
          onClick={()=>choose({...pose,[key]:i})}>{name}</button>)}
      </fieldset>)}
    </>}
  </main>;
}
export const Lab={name:'Ходьба и бег вприпрыжку · отложено',render:()=><Preview/>};
