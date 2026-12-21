import {useId} from 'react';
import {CustomChewy} from './CustomChewy';
import {HERO_OPTIONS,normalizeHeroAppearance} from './hero-appearance';
import {tentPose} from './shelter-cycle';

function Grip({x,y,skin,size,mirror=false}){
  return <g transform={`translate(${x} ${y}) scale(${mirror?-size:size} ${size})`}
    stroke="#24241b" strokeWidth="1" fill={skin} strokeLinecap="round">
    <path d="M-6 4 Q-9 -1 -5 -6 Q-2 -9 4 -7 C9 -7 9 -3 6 -2 C10 -2 9 2 6 2 C9 3 8 6 5 6 Q-3 9 -6 4Z"/>
    <path d="M6 -2L1 -2M6 2H2" fill="none" strokeWidth=".75"/>
  </g>;
}

export function TentPeek({time,gesture,appearance,headwearId,night,inCamp}){
  const clip=useId();
  const {fingers,push,reach,forward,brace,width,cx,top}=tentPose(time);
  const skin=HERO_OPTIONS.skin.find(([id])=>id===normalizeHeroAppearance(appearance).skin)[2];
  const hand=297+31*push;
  const floor=184;
  // A single seam drives the dark opening, the lining and the pulling hand.
  const edge=`M259 33 Q${277+15*push} ${143-32*push} ${hand} 158 Q${305+25*push} 173 ${314+12*push} 182`;
  const opening=edge+' L266 187 L262 56 Z';
  const left=269-16*forward;
  const right=hand+forward*32;
  const unit=width/506;
  function arms({fabric}){
    const sleeve=(side,x,y)=>{
      const sx=side===1?335:179, dx=258+(x-cx)/unit, dy=(y-top)/unit+6.5;
      const elbow=Math.max(425,dy)+64;
      const bend=Math.max(0,Math.min(1,(top-115)/40));
      const d=`M${sx} 399 C${sx+side*60} 396 ${dx-side*(5+bend*102)} ${elbow*(1-bend)+dy*bend} ${dx} ${dy}`;
      return <g fill="none"><path d={d} strokeWidth="51"/><path d={d} stroke={fabric} strokeWidth="43"/><circle cx={sx} cy="399" r="26" fill={fabric} stroke="none"/><path d={side===1?"M303 373L335 375":"M212 373L179 375"}/></g>;
    };
    return <>{sleeve(-1,266,148)}{sleeve(1,hand-3,158)}</>;
  }
  return <>
    <defs><clipPath id={clip}>
      <path d={`M${left-4} 58 H${right+3} V${floor-4} L${left+3} ${floor+2}Z`}/>
    </clipPath></defs>
    <g stroke="#24241b" strokeWidth="1.25" strokeLinejoin="round"
       style={{filter:`brightness(${1-(inCamp?0:.38*night)})`}}>
      <path d={opening} fill="#493629"/>
      <path d={edge+` Q${325+8*push} 183 ${330+10*push} 181 Q${304+49*push} ${146+5*push} ${291+19*push} 103 Q275 63 259 33Z`} fill="#f0c58a"/>
      <path d={`M${305+28*push} 160 Q${313+21*push} 168 ${322+10*push} 170 M${hand+2} 151 l-2 -8`} fill="none" strokeWidth=".85"/>
    </g>
    <ellipse cx={cx} cy="186" rx={forward*42} ry={forward*6} fill="#302010" opacity=".32"/>
    {reach>0&&<g clipPath={`url(#${clip})`}>
      <g transform={`translate(${cx+2} ${top+6}) scale(${unit})`}>
        <ellipse cy="210" rx="190" ry="157" fill="#25160c" opacity=".24"/>
      </g>
      <CustomChewy width={width} height={width*1060/506} x={cx-width/2} y={top} style={{width,height:width*1060/506,overflow:'visible',
        filter:reach===1?"none":`brightness(${.62+.38*reach})`}} gesture={gesture} expression={gesture.from}
        appearance={appearance} headwearId={headwearId} customArms={arms}/>
    </g>}
    <path d="M267 187 Q293 181 321 181 L321 184 Q290 185 267 189Z"
      fill="#694632" stroke="#24241b" strokeWidth="1.2"/>
    <Grip x={hand} y={158} skin={skin} size={fingers}/>
    <Grip x={264} y={148} skin={skin} size={brace} mirror/>
  </>;
}
