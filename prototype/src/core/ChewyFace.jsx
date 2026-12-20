import {useEffect,useRef,useState} from 'react';

// All poses use the same landmarks in the original 506 × 1060 drawing.
// The eyelid bend is signed. Positive values form a smiling arc.
const base={tilt:0,nod:0,x:0,y:0,height:11.5,width:6.5,lid:0,bend:0,
  blush:0,brow:0,raise:0,span:31.5,round:0,smile:9,open:0,mouthY:247,slant:-1};
export const expressions={
  idle:['Покой',base],
  curious:['Интерес',{tilt:6,x:10,y:-4,height:13,brow:1,raise:9,span:19,smile:6,slant:-4}],
  surprised:['Удивление',{tilt:-2,nod:-5,height:16,width:8,y:-3,brow:1,raise:12,round:1,span:10,mouthY:251,smile:-12,open:28}],
  happy:['Радость',{tilt:-4,nod:-3,lid:1,bend:13,blush:.68,span:36,smile:8,open:28}],
  content:['Довольство',{tilt:3,nod:4,lid:1,bend:8,blush:.52,span:29,smile:13}],
  returning:['Приветствие',{tilt:-6,nod:-2,height:13.5,blush:.4,brow:.72,raise:4,span:33,smile:10,open:15}],
  sleepy:['Сонливость',{tilt:4,nod:7,height:4,width:10,y:4,round:1,span:14,mouthY:253,smile:-11,open:27}],
  sleeping:['Сон',{tilt:8,nod:10,lid:1,bend:-8,y:2,span:18,mouthY:252,smile:5,blush:.22}],
};
const poses=Object.fromEntries(Object.entries(expressions).map(([key,[,pose]])=>[key,{...base,...pose}]));

function useExpression(name,animated){
  const target=poses[name]??base;
  const [pose,set]=useState(target);
  const current=useRef(target);
  useEffect(()=>{
    if(!animated||window.matchMedia('(prefers-reduced-motion: reduce)').matches){
      current.current=target;
      set(target);
      return;
    }
    const from=current.current;
    if(from===target)return;
    const duration=name==='sleeping'?790:name==='surprised'?245:440;
    const start=performance.now();
    let frame;
    function tick(now){
      const time=Math.min(1,Math.max(0,(now-start)/duration));
      const next={};
      for(const key of Object.keys(base)){
        // Look first, then change the mouth and settle the head.
        const delay=['tilt','nod'].includes(key) ? 0.22 : ['smile','open'].includes(key) ? 0.12 : 0;
        const t=Math.max(0,(time-delay)/(1-delay));
        next[key]=from[key]+(target[key]-from[key])*t*t*(3-2*t);
      }
      current.current=time===1?target:next;
      set(current.current);
      if(time<1)frame=requestAnimationFrame(tick);
    }
    frame=requestAnimationFrame(tick);
    return ()=>cancelAnimationFrame(frame);
  },[animated,name,target]);
  return animated?pose:target;
}

export function ExpressiveHead({name,animated,ink,moustache,children}){
  const p=useExpression(name,animated);
  const cx=253+p.x*.32,cy=p.mouthY+p.y*.36+(moustache?10:0);
  const {span,slant,smile,open}=p;
  const handle=span*(.33+p.round*.94);
  const top=4*smile/3, bottom=4*(smile+open)/3;
  const features=<g data-expression={name} fill="none" stroke={ink}>
    {[171,334].map(x=><ellipse key={x} cx={x} cy="246" rx="18" ry="8" fill="#dd785a" stroke="none" opacity={p.blush}/>)}
    <g transform={`translate(${p.x} ${p.y})`}>
      <g className="custom-chewy-eyes" fill={ink} stroke="none" opacity={1-p.lid}>
        {[196,310].map(x=><ellipse key={x} cx={x} cy="218" rx={p.width} ry={p.height}/>)}
      </g>
      {[196,310].map((x,i)=><g key={x}>
        <path strokeWidth="5.5" opacity={p.lid} d={`M${x-17} 219q17 ${-2*p.bend} 34 0`}/>
        <path strokeWidth="4" opacity={p.brow} d={`M${x-14} ${192-p.raise*(i?1:.6)}q13 -8 27 -1`}/>
      </g>)}
    </g>
    <g transform={`translate(${cx} ${cy})`}>
      <path strokeWidth="3.6" fill={open>.1?'#743e31':'none'}
        d={`M${-span} ${-slant} C${-handle} ${top} ${handle} ${top} ${span} ${slant} C${handle} ${bottom} ${-handle} ${bottom} ${-span} ${-slant}Z`}/>
      {open>4&&smile>0&&<path stroke="none" fill="#f39b7b"
        d={`M${-span*.54} ${.71*(smile+open)} Q0 ${smile+open*.03} ${span*.54} ${.71*(smile+open)} Q0 ${1.2*(smile+open)} ${-span*.54} ${.71*(smile+open)}Z`}/>}
    </g>
  </g>;
  return <g transform={`translate(0 ${p.nod}) rotate(${p.tilt} 256 355)`}>{children(features)}</g>;
}
