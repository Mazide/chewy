import {TentPeek} from './TentPeek';
import {useId,useEffect,useState} from 'react';
import {CustomChewy} from './CustomChewy';
import {doors,shelterFrame} from './shelter-cycle';
import {stageUrl} from './chewy-style';

export function ShelterCycle({item,time,appearance,headwearId,inCamp=false}){
  const clip=useId();
  const {height,x,sill,width,mask}=doors[item.id];
  const {rise,lean,breath,gesture,night,sleep}=shelterFrame(time);
  const scale=1+.019*breath;
  return <svg viewBox={`0 0 400 ${height}`} style={{position:'relative',overflow:'visible',display:'block',width:'100%'}}
    role="img" aria-label={item.name}>
    <defs><clipPath id={clip}><path d={mask}/></clipPath></defs>
    {!inCamp&&<ellipse cx="200" cy={height*.88} rx="172" ry={height*.077} fill="#342411" opacity=".23"/>}
    <g transform={`translate(0 ${height*(1-scale)}) scale(1 ${scale})`}>
      <image width="400" height={height} href={stageUrl(item,2)} style={{filter:`brightness(${1-(inCamp?0:.38*night)})`}}/>
      {item.id==="tent"?<TentPeek {...{time,gesture,appearance,headwearId,night,inCamp}}/>:<g clipPath={`url(#${clip})`}>
        <path d={mask} fill="#21182a" opacity={.52*night}/>
        {rise>0&&<CustomChewy x={x-width/2+lean*width/100} y={sill+3-width*.89*rise}
          width={width} height={width*1060/506} style={{width,height:width*1060/506}}
          gesture={gesture} expression={gesture.from} appearance={appearance} headwearId={headwearId}/>}
      </g>}
    </g>
    {sleep>0&&[0,1,2].map(i=>{
      const p=(time/2750+i/3)%1;
      const size=1+p*.92;
      return <path key={i} d="M-6 -7H6L-6 7H6" fill="none" stroke="#fff6cf"
        strokeLinecap="round" strokeLinejoin="round" strokeWidth="3.6"
        opacity={sleep*Math.sin(Math.PI*p)}
        transform={`translate(${x+20*Math.sin(4*p)+28*p} ${sill-45-p*199}) rotate(${p*26-12}) scale(${size})`}/>;
    })}
  </svg>;
}

// In the camp the current action owns the clock. Night loops without waking.
export function OccupiedShelter({action,motion,...props}){
  const [elapsed,setElapsed]=useState(0);
  const asleep=action==='sleep';
  useEffect(()=>{
    if(!motion)return;
    const start=performance.now();
    let id;
    function tick(now){
      const t=now-start;
      setElapsed(t);
      if(asleep||t<4280)id=requestAnimationFrame(tick);
    }
    id=requestAnimationFrame(tick);
    return ()=>cancelAnimationFrame(id);
  },[asleep,motion]);
  const time=asleep?(motion?elapsed%2750:1250):motion?Math.min(7830,3550+elapsed):7830;
  return <ShelterCycle {...props} time={time} inCamp/>;
}
