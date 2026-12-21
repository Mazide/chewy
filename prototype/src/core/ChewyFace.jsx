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

function blendPose(from,target,time){
  const next={};
  for(const key of Object.keys(base)){
    // Look first, then change the mouth and settle the head.
    const delay=['tilt','nod'].includes(key) ? 0.22 : ['smile','open'].includes(key) ? 0.12 : 0;
    const t=Math.max(0,(time-delay)/(1-delay));
    next[key]=from[key]+(target[key]-from[key])*t*t*(3-2*t);
  }
  return next;
}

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
      const next=blendPose(from,target,time);
      current.current=time===1?target:next;
      set(current.current);
      if(time<1)frame=requestAnimationFrame(tick);
    }
    frame=requestAnimationFrame(tick);
    return ()=>cancelAnimationFrame(frame);
  },[animated,name,target]);
  return animated?pose:target;
}

// Collapse vertically first. Then sweep the same ink out into a curved lid.
function Eye({p,x}){
  const close=Math.min(1,p.lid/.68);
  const sweep=Math.max(0,(p.lid-.32)/.68);
  const radius=p.width-2.75;
  const half=radius+(17-radius)*sweep;
  const handle=radius+(17/3-radius)*sweep;
  const height=(p.height-2.75)*(1-close);
  const bend=p.bend*sweep;
  const top=-4*(bend+height)/3, bottom=4*(height-bend)/3;
  return <path transform={`translate(${x} ${218+p.lid})`} strokeWidth="5.5"
    d={`M${-half} 0 C${-handle} ${top} ${handle} ${top} ${half} 0 C${handle} ${bottom} ${-handle} ${bottom} ${-half} 0Z`}/>;
}

export function ExpressiveHead({frame,name,animated,ink,moustache,children}){
  const live=useExpression(name,animated);
  const p=frame?blendPose(poses[frame.from],poses[frame.to],frame.progress):live;
  const cx=253+p.x*.32,cy=p.mouthY+p.y*.36+(moustache?10:0);
  const {span,slant,smile,open}=p;
  const handle=span*(.33+p.round*.94);
  const top=4*smile/3, bottom=4*(smile+open)/3;
  const tongue=Math.min(1,Math.max(0,(open-4)/10),Math.max(0,smile/5));
  const features=<g data-expression={name} fill="none" stroke={ink}>
    {[171,334].map(x=><ellipse key={x} cx={x} cy="246" rx="18" ry="8" fill="#dd785a" stroke="none" opacity={p.blush}/>)}
    <g transform={`translate(${p.x} ${p.y})`}>
      <g className={p.lid===0?'custom-chewy-eyes':undefined} data-eyes="" fill={ink}>
        {[196,310].map(x=><Eye key={x} p={p} x={x}/>)}
      </g>
      {[196,310].map((x,i)=><path key={x} strokeWidth={4*p.brow}
        transform={`translate(${x} ${192-p.raise*(i?1:.6)}) scale(${p.brow} 1)`}
        d="M-14 0q13 -8 27 -1"/>)}
    </g>
    <g transform={`translate(${cx} ${cy})`}>
      <path strokeWidth="3.6" fill={open>.1?'#743e31':'none'}
        d={`M${-span} ${-slant} C${-handle} ${top} ${handle} ${top} ${span} ${slant} C${handle} ${bottom} ${-handle} ${bottom} ${-span} ${-slant}Z`}/>
      {tongue>0&&<path stroke="none" fill="#f39b7b"
        transform={`translate(0 ${(1-tongue)*(smile+open-2)}) scale(${tongue})`}
        d={`M${-span*.54} ${.71*(smile+open)} Q0 ${smile+open*.03} ${span*.54} ${.71*(smile+open)} Q0 ${1.2*(smile+open)} ${-span*.54} ${.71*(smile+open)}Z`}/>}
    </g>
  </g>;
  return <g transform={`translate(0 ${p.nod}) rotate(${p.tilt} 256 355)`}>{children(features)}</g>;
}
