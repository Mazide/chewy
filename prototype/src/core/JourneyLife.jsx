import {useImperativeHandle,useState} from 'react';
import {CustomChewy} from './CustomChewy';

export const actions={idle:'На поляне',joy:'Радуется еде',warm:'Греет руки',water:'Поливает грядку',stock:'Проверяет припасы',peek:'Выглядывает из палатки',rest:'Отдыхает в гамаке',pet:'Гладит питомца',sleep:'Спит в палатке'};
export const outfits={
  classic:['Походная рубашка',{}],
  ranger:['Лесничий',{topStyle:'vest',shirt:'sage',bottomStyle:'cargo',trousers:'brown',shoes:'boots'}],
  summer:['Лето у воды',{shirt:'blue',bottomStyle:'shorts',trousers:'sand',shoes:'sneakers'}],
  winter:['Зимний свитер',{topStyle:'sweater',shirt:'clay',trousers:'slate',shoes:'boots'}],
};
export const hats={none:'Без шапки','hat-cap':'Кепка','hat-trail':'Походная шляпа','hat-bucket':'Панама','hat-beanie':'Вязаная шапка'};
export const charms={none:'Без украшения',leaf:'Листок',bow:'Бант',star:'Звезда'};
export const seasons={plain:'Без декора',harvest:'Осенние листья',winter:'Зимняя гирлянда'};
export function PetCharm({kind,pet}){
  if(kind==='none')return null;
  return <svg className="journey-charm" data-pet={pet} viewBox="-12 -12 24 24" stroke="#30291e" strokeWidth="1.25" strokeLinejoin="round" aria-hidden="true">
    {kind==='leaf'?<><path fill="#99ae5f" d="M-6 6Q-10 -8 10 -9Q8 6 -6 6Z"/><path d="M-10 10L4 -4M-1 1L5 1" fill="none"/></>:
      kind==='bow'?<g fill="#cf6649"><path d="M0 0Q-13 -14 -10 3Q-10 10 0 1Q12 11 10 -4Q9 -10 0 0Z"/><circle r="3" fill="#e9b756"/></g>:
      <path fill="#f3c252" d="M0 -10L3 -3L10 -2L5 3L6 10L0 6L-7 9L-5 2L-11 -3L-3 -4Z"/>}
  </svg>;
}
export function Garland({season}){
  if(season==='plain')return null;
  return <svg className="journey-garland" viewBox="0 0 100 35" stroke="#382e21" strokeWidth=".7" aria-hidden="true">
    <path d="M4 33L7 3Q44 27 93 3L97 33" fill="none"/>
    <path d="M2 34L6 1L9 2L6 34ZM95 34L91 2L94 1L98 34Z" fill="#936844"/>
    {[[15,7],[28,12],[42,14],[55,14],[68,12],[82,8]].map(([x,y],i)=>
      <g key={x} transform={`translate(${x} ${y}) rotate(${i%2?-17:22})`}>
        {season==='winter'?<><path d="M0 0V3"/><circle cy="5" r="2.6" fill={i%2?'#fff6bb':'#ecab50'}/></>:
          <path fill={i%2?'#dda646':'#c6653c'} d="M0 0Q-6 4 0 10Q6 4 0 0ZM0 0V6"/>}
      </g>)}
  </svg>;
}
function Hand({skin,x,y,r=0}){
  return <g data-hand={`translate(${x}px,${y}px) rotate(${r}deg)`} transform={`translate(${x} ${y}) rotate(${r})`}>
    <path fill={skin} d="M-18 -12C-22 4 -20 32 -3 33Q22 35 20 11Q33 5 27 -2Q23 -7 16 -2L15 -14Z"/>
    <path fill="none" d="M-9 32L-10 23M1 33L1 25" strokeWidth="2.6"/>
  </g>;
}
function Can(){
  return <g className="journey-can" fill="#83a89b">
    <path d="M-35 515C-38 424 85 421 95 511L80 517C65 448 -18 448 -21 515Z"/>
    <path d="M-44 506L98 504L101 599Q49 615 -37 602L-42 569L-111 520L-98 504L-40 536Z"/>
    <path d="M-98 515L-111 524L-134 485Q-115 480 -98 502Z" fill="#e7ba65"/>
    <path d="M-21 525L80 523M-17 581Q28 589 87 580" fill="none"/>
    <path className="journey-water" d="M-128 512Q-163 540 -150 801M-141 505Q-187 570 -173 745M-113 529Q-128 575 -119 773" fill="none" stroke="#bfedf4" strokeWidth="7" strokeDasharray="11 20"/>
  </g>;
}
function HappyArms({fabric,skin}){
  return <>{[false,true].map(right=><g key={String(right)} transform={right?'translate(517 0) scale(-1 1)':undefined}>
    <g className="chewy-cheer">
      <path fill={fabric} d="M191 381Q133 388 92 444L50 366L8 384Q52 532 106 506L188 429"/>
      <Hand x={26} y={359} r={166} skin={skin}/>
    </g>
  </g>)}</>;
}

function CampArms({action,skin,fabric}){
  const stock=action==='stock';
  const water=action==='water';
  const pet=action==='pet';
  return <>
    {water&&<Can/>}
    <path fill={fabric} d={water?'M194 381Q131 384 32 427L53 467Q139 449 183 428':'M183 382Q67 422 43 486Q33 529 127 568L146 531Q81 504 107 481Q144 449 179 433'}/>
    {water?<Hand skin={skin} x={38} y={454} r={16}/>:<Hand skin={skin} x={145} y={552} r={-63}/>}
    <path fill={fabric} d={water?'M332 382Q448 423 473 486Q483 528 391 567L372 531Q438 504 411 481Q372 450 336 432':
      pet?'M330 381Q438 413 480 627L434 637Q406 489 333 435':
      stock?'M332 381Q390 395 415 512L488 530L478 573Q383 570 374 545L333 434':
      'M332 381Q411 414 426 497L508 478L518 522Q409 567 391 545L332 434'}/>
    {water?<Hand skin={skin} x={373} y={550} r={64}/>:
      <Hand skin={skin} x={pet?458:stock?487:520} y={pet?642:stock?553:498} r={pet?-20:-85}/>}
    {stock&&<g className="journey-nut">
      <path fill="#b47443" d="M494 553Q485 541 493 525Q513 499 535 529Q550 560 520 574Q502 575 494 553Z"/>
      <path fill="#e4b46e" d="M488 530Q491 510 510 509L517 498L521 511Q541 518 540 534L525 530L517 536L504 529Z"/>
    </g>}
  </>;
}

export function JourneyHero({action,outfit,hat,motion,walking=false,driver}){
  const [step,update]=useState(null);
  useImperativeHandle(driver,()=>update,[]);
  const asleep=action==='sleep'||action==='rest';
  const arms=['water','pet','stock','warm'].includes(action)?props=><CampArms {...props} action={action}/>:action==='joy'?HappyArms:undefined;
  const expression=walking?'idle':({joy:'happy',sleep:'sleeping',rest:'content',warm:'content',peek:'curious',pet:'happy',stock:'curious'})[action]??'idle';
  return <CustomChewy expression={expression} appearance={outfits[outfit][1]} headwearId={hat==='none'?null:hat}
    animated={motion&&!asleep&&!walking} className={!walking&&asleep?'journey-asleep':''}
    stride={walking?step:null} customArms={walking?undefined:arms}/>;
}
