import {useEffect,useState} from 'react';
import {CustomChewy} from './CustomChewy';
import {expressions} from './ChewyFace';
import {useMotionEnabled} from './useCampTravel';
import './chewy-face-lab.css';

export default {title:'Мастерская/Мимика Чуви',id:'chewy-face',parameters:{layout:'fullscreen',controls:{disable:true}}};

const looks=[
  ['Чуви',{},null],
  ['Лесничий',{eyewear:'round',freckles:true,topStyle:'vest',shirt:'sage'},'hat-trail'],
  ['В свитере',{skin:'brown',hair:'curls',topStyle:'sweater',shirt:'clay',moustache:true},'hat-beanie'],
  ['В панаме',{hair:'bob',eyewear:'browline',shirt:'blue'},'hat-bucket'],
];
const order=['idle','curious','surprised','happy','content','returning','sleepy','sleeping'];
function Lab(){
  const [look,dress]=useState(0);
  const [name,choose]=useState('idle');
  const [play,toggle]=useState(true);
  const motion=useMotionEnabled(true);
  const [,appearance,headwearId]=looks[look];
  const hero={appearance,headwearId};
  useEffect(()=>{
    if(!play||!motion)return;
    const timer=setTimeout(()=>choose(order[(order.indexOf(name)+1)%order.length]),name==='surprised'?1050:2100);
    return ()=>clearTimeout(timer);
  },[play,motion,name]);
  return <main className="face-lab" lang="ru">
    <header><h1>Мимика Чуви</h1>
      <select aria-label="Образ" value={look} onChange={e=>dress(Number(e.target.value))}>
        {looks.map(([label],i)=><option key={label} value={i}>{label}</option>)}
      </select>
    </header>
    <div className="face-layout">
      <section className="face-stage">
        <div className="face-portrait"><CustomChewy {...hero} viewBox="-70 -40 646 565" expression={name} animated={motion}/></div>
        <div className="face-small" title="В полный рост"><CustomChewy {...hero} expression={name} animated={motion}/></div>
        <footer><strong>{expressions[name][0]}</strong>
          {motion&&<button onClick={()=>toggle(!play)}>{play?'Пауза':'По очереди'}</button>}
        </footer>
      </section>
      <section className="face-sheet" aria-label="Опорные выражения">
        {order.map(key=><button key={key} aria-pressed={key===name} onClick={()=>{toggle(false);choose(key)}}>
          <CustomChewy {...hero} expression={key} viewBox="-72 -44 650 444" aria-hidden="true"/>
          {expressions[key][0]}
        </button>)}
      </section>
    </div>
  </main>;
}
export const Expressions={name:'Выражения и переходы',render:()=><Lab/>};
