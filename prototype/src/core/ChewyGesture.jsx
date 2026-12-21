import {CustomChewy} from './CustomChewy';
import {sampleGesture} from './chewy-gestures';

function Arm({points,skin,fabric}){
  const [ex,ey,x,y,angle,open]=points;
  const cuff=Math.atan2(y-ey,x-ex)*180/Math.PI-90;
  // Keep both curves tangent through the elbow as the forearm folds back.
  const dx=x-330,dy=y-399;
  const r=Math.min(65,Math.hypot(dx,dy)*.32);
  const tx=dx*r/(Math.hypot(dx,dy)||1),ty=dy*r/(Math.hypot(dx,dy)||1);
  const sleeve=`M330 399 C383 405 ${ex-tx} ${ey-ty} ${ex} ${ey}
    C${ex+tx} ${ey+ty} ${x*.68+ex*.32} ${y*.68+ey*.32} ${x} ${y}`;
  return <g>
    <g fill="none">
      <path d={sleeve} strokeWidth="48"/>
      <path d={sleeve} stroke={fabric} strokeWidth="40"/>
    </g>
    <path d="M303 373 Q318 374 332 377 L335 420 L303 419Z" stroke="none" fill={fabric}/>
    <path d="M303 373 Q318 374 332 377" fill="none"/>
    <g transform={`translate(${x} ${y}) rotate(${angle}) scale(1.17 1.24)`} fill={skin}>
      <path d={`M-16 -6 Q-23 13 -20 ${32+10*open}
        c0 9 10 9 10 0 v${2+5*open}
        c0 9 10 9 10 0 v${-2-3*open}
        c0 9 10 9 10 0 v${-4-4*open}
        c0 8 10 8 10 0 L20 24
        Q${23+24*open} ${33+13*open} ${20+9*open} 14
        L15 -6Z`}/>
      <path fill="none" d={`M20 24 Q${4+14*open} ${35-10*open} ${2+12*open} 21`}/>
    </g>
    <path transform={`translate(${x} ${y}) rotate(${cuff})`} fill={fabric}
      d="M-22 -13 L-22 2 Q0 9 22 2 L22 -13" />
  </g>;
}

export function ChewyGesture({action,time,appearance,headwearId}){
  const frame=sampleGesture(action,time);
  return <CustomChewy gesture={frame} expression={frame.progress<.5?frame.from:frame.to}
    appearance={appearance} headwearId={headwearId} viewBox="-122 -90 750 1170"
    customArms={colors=><>
      <Arm {...colors} points={frame.right}/>
      <g transform="translate(517 0) scale(-1 1)"><Arm {...colors} points={frame.left}/></g>
    </>}/>;
}
