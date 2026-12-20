import {useId} from 'react';
import {HatArtwork} from './HatArtwork';
import {skeleton,smooth} from './chewy-pose';
const ink='#24241b', skin='#f3cba5',gold='#ddb84f',linen='#efeacf';
const colors={
  classic:[linen,'#477b98','#c3c1a0'],ranger:[linen,'#826651','#805b41'],
  summer:['#96b2ba','#bca782','#ab6952'],winter:['#c98870','#5c6264','#805b41'],
};
const xy=p=>p.slice(0,2).join(' ');
const mix=(a,b,t)=>a.map((x,i)=>x+(b[i]-x)*t);
const at=(x,y)=>`translate(${x} ${y})`;

function Head({s,c,hat,look,blink}){
  const clip=useId(),mirror=s<0?-1:1;
  const side=Math.abs(s),back=smooth(-c*2.05);
  const cheek=136+side*90;
  const chin=259+side*53;
  const brow=278+side*94;
  const edge=373+side*29;
  const outline='M235 68C178 65 91 120 79 197Q56 275 86 232Q84 266 103 238Q89 291 122 312L128 301Q141 334 181 345L185 336Q232 359 271 343Q309 354 330 332L339 344Q368 342 379 322Q394 340 416 286L429 254Q453 295 442 229C429 108 368 59 279 69Z';
  return <g transform={`translate(255 365) rotate(${look*mirror}) scale(${mirror} 1) translate(-255 -365)`}>
    <defs><clipPath id={clip}><path d="M0 155Q263 60 510 153V380H0Z"/></clipPath></defs>
    <g clipPath={hat!=='none'?'url(#'+clip+')':undefined}>
      <path fill={gold} d={outline}/>
      {c>-.57&&<>
        <path fill={skin} d={`M${cheek} 159Q${cheek-12} 261 ${cheek+3} 271Q${cheek+24} 325 ${chin} 336Q${edge-4} 325 ${edge} 255Q${edge+10} 151 333 109L${cheek} 107Z`}/>
        <path fill={gold} d={`M${cheek-22} 169L${cheek-8} 232Q${cheek+7} 203 ${cheek+4} 183Q${cheek+51} 194 ${brow-62} 156Q${brow-76} 213 ${brow} 119Q${brow+13} 157 ${edge-8} 184L${edge-4} 232L${edge+19} 203L398 121L310 91L198 82Z`} stroke="none"/>
        {side>.36&&<path fill={skin} d={`M${cheek+6} 224q-29 -24 -32 7q0 28 32 29`}/>}
        {[-1,1].map(i=>{
          const x=253+side*103+c*i*57;
          if(c<-.21||i===1&&c<.43)return null;
          return <ellipse key={i} cx={x} cy={211+side*3} rx={i===1?5+1.5*c:6.5} ry={blink?1.5:11.5} fill="#20241b" stroke="none"/>;
        })}
        {c>-.22&&<path fill="none" d={`M${222+side*112} 241q${31-10*side} 17 ${63-side*27} -1`}/>}
      </>}
      <path fill={gold} d={`M86 179C33 203 69 162 84 152C135 107 133 55 236 67C157 34 209 24 276 65C246 21 280 29 296 69C330 31 363 46 314 74C387 61 410 136 447 166Q474 195 425 178Q454 239 435 267L417 231Q428 286 392 237Q399 286 373 265L${edge-13} 188Q${brow+17} 164 ${brow} 119Q${brow-20} 165 ${brow-65} 179Q${brow-73} 180 ${brow-65} 154Q${brow-92} 183 ${cheek+7} 190L${cheek-11} 256Q${cheek-25} 241 ${cheek-20} 208L${cheek-35} 240L${cheek-45} 209Q${cheek-60} 267 87 233Q60 279 86 179Z`} stroke="none"/>
      <path fill="none" d="M86 179C33 203 69 162 84 152C135 107 133 55 236 67C157 34 209 24 276 65C246 21 280 29 296 69C330 31 363 46 314 74C387 61 410 136 447 166Q474 195 425 178"/>
      {c>-.57?<path fill="none" d={`M${cheek-29} 225Q${cheek-25} 278 ${cheek-14} 257L${cheek} 188Q${brow-94} 189 ${brow-65} 154Q${brow-74} 211 ${brow} 119Q${brow+19} 161 ${edge-13} 188L${edge-7} 251${side<.8?'Q399 301 392 237Q428 286 417 231L435 267':''}`}/>:<path fill="none" d="M92 241Q109 283 132 284L126 262Q150 305 185 309M348 296Q378 285 387 256L388 275Q416 263 423 234"/>}
      {c<0&&c>-.57&&<g>
        <path fill={gold} stroke="none" d={`M171 112L${295+82*back} 129Q${203+196*back} 200 ${220+183*back} 248Q${218+163*back} 302 ${274+64*back} 329Q178 334 139 265Z`}/>
        <path opacity={1-back} fill="none" d={`M${240+156*back} 170Q${213+205*back} 243 ${234+166*back} 269L${242+153*back} 248Q${245+158*back} 290 ${293+72*back} 324`}/>
      </g>}
      {c<0&&<path d={`M${265+side*90} 178q11 57 -18 87l2 -25q-7 24 -27 30`} fill="none" stroke="#ad893c" opacity={back*.72}/>}
    </g>
    {hat!=='none'&&<g transform={`translate(${hat==='hat-cap'?7:25} 0) scale(${hat==='hat-cap'?3.29:3.24} 2.42)`}><HatArtwork id={hat}/></g>}
  </g>;
}

function Tube({a,b,d,color,width=43,curve=.17}){
  const path=`M${xy(a)}L${xy(mix(a,b,1-curve))}Q${xy(b)} ${xy(mix(b,d,curve))}L${xy(d)}`;
  return <g fill="none"><path d={path} strokeWidth={width+7.6}/><path d={path} stroke={color} strokeWidth={width}/></g>;
}
function Arm({limb,color}){
  const {shoulder,elbow,wrist}=limb;
  const r=Math.atan2(elbow[0]-wrist[0],wrist[1]-elbow[1])*180/Math.PI;
  return <g>
    <Tube a={shoulder} b={elbow} d={wrist} color={color} width={40} curve={.54}/>
    <circle cx={shoulder[0]} cy={shoulder[1]} r="22" fill={color} stroke="none"/>
    <g transform={at(...wrist)+' rotate('+r+')'}>
      <path fill={skin} d="M-20 -3Q-23 38 -6 41Q18 44 20 27Q28 24 20 14Q32 4 16 0Q0 -6 -20 -3Z"/>
      <path d="M17 14L8 13M17 26L9 24" fill="none" strokeWidth="2.6"/>
    </g>
  </g>;
}
function Leg({limb,pants,shoe,outfit,s,c}){
  const {side,thigh,knee,foot}=limb;
  const toe=side*c*.86+s;
  const dir=toe<0?-1:1, length=Math.min(1,Math.abs(toe));
  return <g>
    <Tube a={thigh} b={knee} d={foot} color={outfit==='summer'?skin:pants} width={outfit==='ranger'?58:43}/>
    {outfit==='summer'&&<Tube a={thigh} b={mix(thigh,knee,.28)} d={mix(thigh,knee,.46)} color={pants} width={67}/>}
    <g transform={at(...foot)+' scale('+dir+' 1)'}>
      <path fill={shoe} d={`M-30 18L-29 -28Q-53 -49 -29 -66Q-5 -57 33 -65Q55 -43 30 -28L30 4Q${42+51*length} 29 ${42+56*length} 53Q${37+44*length} 72 -22 41Q-33 35 -30 18Z`}/>
      {outfit==='summer'?<><path fill={skin} d="M-23 -72L-23 -3L24 -2L23 -72" stroke="none"/><path fill="#ede9cf" d="M-29 -5Q0 4 30 -6L30 6Q0 13 -30 6Z"/></>:
        <path fill="none" d="M-29 -30Q3 -21 30 -33M-29 -9L30 2M-29 11L30 2" strokeWidth="3"/>}
    </g>
  </g>;
}
export function ChewyPose({angle=0,pose='stand',cycle=0,weight=1,outfit='classic',hat='none',blink=false,transition,children}){
  const {s,c,limbs,hip,neck,tilt}=skeleton(angle,pose,cycle,weight,transition);
  const [fabric,pants,shoe]=colors[outfit];
  const width=1-.23*Math.abs(s);
  const [far,near]=limbs;
  const leg=limb=><Leg {...{limb,pants,shoe,outfit,s,c}}/>;
  const arm=limb=><Arm limb={limb} color={fabric}/>;
  const seated=pose==='sit'||pose==='squat';
  return <svg viewBox="0 0 506 1060" className="custom-chewy pose-rig" role="img" aria-label="Чуви" data-angle={Math.round(angle)} data-stride={pose==='walk'?'body':undefined} style={{overflow:'visible'}}>
    <g stroke={ink} strokeWidth="3.8" strokeLinejoin="round" strokeLinecap="round">
      {arm(far)}{leg(far)}
      {!seated&&leg(near)}
      <g transform={at(255,hip)+' rotate('+tilt*s+') scale('+width+' 1)'}>
        <path fill={pants} d="M-94 -75Q-104 -26 -82 13Q-65 35 3 32Q76 34 90 11Q103 -30 95 -77Z"/>
        <path fill={outfit==='ranger'?'#a7b899':fabric} d="M-74 -267Q1 -314 78 -265Q89 -222 89 -174Q88 -134 111 -76Q107 -39 53 -49Q-2 -28 -55 -49Q-116 -38 -106 -83Q-83 -167 -85 -210Q-89 -245 -74 -267Z"/>
        <path fill="none" d="M-57 -49L-73 -67M54 -49L70 -65"/>
        {outfit==='winter'&&<path fill="none" strokeWidth="5" stroke="#efdbb1" d="M-86 -150l15 12 14 -12 15 12 15 -12 15 12 14 -12 15 12 15 -12 15 12 15 -12 15 12 15 -12"/>}
        {outfit==='ranger'&&<path fill="none" d="M-76 -140L-22 -133L-25 -114L-77 -121ZM22 -133L76 -140L77 -121L25 -114Z"/>}
        <path fill={skin} d={c>0?'M-24 -339L-24 -293Q-53 -292 -40 -279Q0 -250 40 -278Q57 -293 24 -293L24 -339Z':'M-24 -339L-24 -293Q0 -282 24 -293L24 -339Z'}/>
        {c>.1&&<path fill={skin} d={`M${s*39-16} -275L${s*53} -226L${s*39+16} -275`}/>}
      </g>
      {seated&&leg(near)}
      {children}
      {arm(near)}
      <g transform={at(neck[0]-255,neck[1]-365)}>
        <Head s={s} c={c} hat={hat} look={Math.min(tilt*.65,23)+(['warm','stock','water','pet'].includes(pose)?8:0)} blink={blink}/>
      </g>
    </g>
  </svg>;
}
