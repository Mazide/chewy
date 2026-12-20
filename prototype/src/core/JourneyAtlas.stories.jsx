import {actions} from './JourneyLife';
import {useState} from 'react';
import {DAY_PHASES,JOURNEY_BIOMES} from './journey-world';
import {camps,JourneyBackdrop} from './JourneyBackdrop';

export default {title:'Мастерская/Стоянки',id:'journey-atlas',parameters:{layout:'fullscreen',controls:{disable:true}}};
const examples=[
  ['idle',14,'day','outfit:ranger;hat:hat-trail;season:harvest;charm:leaf;shelter:branch-hut'],
  ['warm',27,'night','outfit:winter;hat:hat-beanie;season:winter;charm:star'],
  ['pet',3,'day','charm:bow'],
  ['water',8,'day','outfit:summer;hat:hat-cap;season:harvest'],
  ['stock',19,'evening','outfit:ranger;hat:hat-trail;supplies:provisions-crate;shelter:tipi'],
  ['rest',18,'day','outfit:summer;hat:hat-bucket;supplies:provisions-picnic'],
  ['peek',22,'morning','garden:strawberries'],
  ['sleep',5,'night','light:firefly-jar;hat:hat-beanie'],
];
function Atlas(){
  const [phase,setPhase]=useState('day');
  const [motion,play]=useState(true);
  return <main className="journey-atlas" lang="ru">
    <header><h1>Стоянки Чуви</h1>
      {Object.entries(DAY_PHASES).map(([key,title])=><button key={key} aria-pressed={key===phase} onClick={()=>setPhase(key)}>{title}</button>)}
      <button onClick={()=>play(!motion)}>{motion?'Пауза':'Оживить'}</button>
    </header>
    <nav aria-label="Примеры действий">{examples.map(([action,stop,time,extras])=>
      <a key={action} target="_top" href={`/?path=/story/chewy--journey-camp&args=scene:stop-${stop};phase:${time};action:${action};motion:${motion};${extras}`}>{actions[action]}</a>
    )}</nav>
    {Object.entries(JOURNEY_BIOMES).map(([id,{name}])=><section key={id}>
      <h2>{name}</h2>
      {camps.filter(c=>c.biome===id).map(c=><a key={c.id} target="_top" href={'/?path=/story/chewy--journey-camp&args=scene:'+c.id+';phase:'+phase+';motion:'+motion}>
        <div><JourneyBackdrop camp={c} phase={phase} motion={motion}/></div>{c.name}
      </a>)}
    </section>)}
  </main>;
}
export const Stops={name:'Все стоянки',render:()=><Atlas/>};
