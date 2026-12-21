import {OccupiedShelter} from './ShelterCycle';
import {doors} from './shelter-cycle';
import {useArgs} from '@storybook/preview-api';
import {useCampRoutine} from './useCampRoutine';
import {inShelter,useCampTravel,useMotionEnabled} from './useCampTravel';
import {camps,originalCamps,JourneyBackdrop} from './JourneyBackdrop';
import {JourneyHero,PetCharm,Garland,actions,outfits,hats,charms,seasons} from './JourneyLife';
import {stylePlate} from './chewy-style';
import { ArtPreview } from './ArtPreview';
import { StyleMotion } from './StyleMotion';
import { CampBackdrop } from './CampBackdrop';
import { DAY_PHASES } from './journey-world';
import { pets,petPath,controls,scenes } from './style-catalog';
import { collection,artUrl } from './chewy-style';
import { useSyncExternalStore } from 'react';
import { ScreenStudy } from './ScreenStudy.jsx';
import './finished-app.css';
import './camp-layout-study.css';
import basket from './previews/provisions-basket.png';

const compactViewport = window.matchMedia('(max-width: 359px), (max-height: 720px)');
const subscribe = listener => {
  compactViewport.addEventListener('change', listener);
  return () => compactViewport.removeEventListener('change', listener);
};

function FinishedApp({ journalCamp, previewStages, previewArt, previewProvisions, galleryOnlyPreview = false }) {
  const compact = useSyncExternalStore(subscribe, () => compactViewport.matches);
  return <main className="chewy-app" aria-label="Чуви" lang="ru">
    <ScreenStudy journalCamp={journalCamp} previewArt={previewArt} previewProvisions={previewProvisions} previewStages={previewStages} presentation="app" initialScreen="camp" reviewMode="prototype" galleryOnlyPreview={galleryOnlyPreview} reviewDevice={compact ? 'compact' : 'standard'} />
  </main>;
}

export default {
  title: 'Чуви',
  id: 'chewy',
  parameters: { layout: 'fullscreen', controls: { disable: true } },
};
export const App = { name: 'Готовый дизайн', render: () => <FinishedApp journalCamp /> };
export const WithoutCamera = { name: 'Без доступа к камере', render: () => <FinishedApp journalCamp galleryOnlyPreview /> };

export const Dock = { name: 'Лагерь · Камера в центре', render: () => <div className="camp-study dock"><FinishedApp /></div> };
export const Shelf = { name: 'Лагерь · Меню сверху', render: () => <div className="camp-study shelf"><FinishedApp /></div> };

function campScene(name, layout) {
  return {
    name,
    args: { stage: 2 },
    argTypes: { stage: { name: 'Стадия лагеря', control: 'radio', options: [0, 1, 2] } },
    parameters: { controls: { disable: false } },
    render: ({ stage }) => <div className={`camp-study dock scene-trial ${layout}`}>
      <FinishedApp previewStages={{ protein: stage, carbs: stage, plants: stage, fats: stage }} />
    </div>,
  };
}
export const Circle = campScene('A · Вокруг Чуви', 'circle');
export const Hearth = campScene('B · У костра', 'hearth');
export const Clearing = campScene('C · На поляне', 'clearing');

export const Basket = {
  name: 'B · У костра с припасами',
  render: () => <div className="camp-study dock scene-trial hearth basket-preview">
    <FinishedApp previewStages={{ protein: 2, carbs: 2, plants: 2, fats: 2 }}
      previewProvisions={<img src={basket} alt="Корзинка с орехами и маслом" draggable={false} />} />
  </div>,
};

const slots = { shelter: 'workshop', garden: 'garden', fire: 'fuel', supplies: 'provisions' };
function choice(slot, name) {
  const items = collection.filter(item => item.slot === slot);
  return { name, options: items.map(item => item.id), control: { type: 'select',
    labels: Object.fromEntries(items.map(item => [item.id, item.name])) } };
}

function StyleCamp({ stage, motion, pet, scene, phase, action:manual='idle', autonomous=false, original=false, onAction, outfit='classic', hat='none', charm='none', season='plain', atmosphere=true, ...picked }) {
  const camp=original?originalCamps.find(c=>c.plate===scene):camps.find(c=>c.id===scene);
  const enabled=useMotionEnabled(motion);
  const {target,report,setJournal,choose,time,automatic}=useCampRoutine({manual,auto:autonomous&&!!camp,enabled,scene,phase,stage,shelter:picked.shelter,onAction});
  const {root,pose:action,walking,driver}=useCampTravel(target,enabled,scene);
  const inside=inShelter(action);
  const hit=key=>onAction&&<button type="button" className="journey-hit" aria-label={actions[key]}
    aria-pressed={target===key} onClick={()=>choose(key)}/>;
  if(inside && action==='rest') picked.shelter='hammock';
  else if(inside && !doors[picked.shelter]) picked.shelter='tent';
  const occupied=inside&&!walking&&doors[picked.shelter];
  const progress={
    protein:inside?2:stage, plants:stage,
    carbs:action==='warm'?Math.max(1,stage):stage,
    fats:action==='stock'?Math.max(1,stage):stage,
  };
  const levels={shelter:progress.protein,fire:progress.carbs,garden:progress.plants,supplies:progress.fats};
  const hero=<JourneyHero action={action} {...{outfit,hat,motion,walking,driver}}/>;
  const events={garden:'water',fuel:'warm',provisions:'stock',workshop:picked.shelter==='hammock'?'rest':time==='night'?'sleep':'peek'};
  const light=collection.find(item=>item.slot==='light' && item.id===picked.light);
  const supplies=collection.find(item=>item.id===picked.supplies);
  const previewArt = {
    reportCamp:camp?report:undefined,
    reportJournal:camp?setJournal:undefined,
    decor: light && <div className="camp-decor" data-light={light.id}>
      <StyleMotion path={light.id+'/'+light.poses[2]} label={light.name} enabled={motion}/>
    </div>,
    pet: <><StyleMotion path={petPath(pet)} label={pets[pet]} enabled={motion} /><PetCharm kind={charm} pet={pet}/>{hit('pet')}</>,
    hero: camp ? <>{(!inside||walking)&&hero}{!walking&&!inside&&hit(action==='idle'?'joy':'idle')}</> : undefined,
    phase: phase === 'auto' ? undefined : phase,
    background: time => camp ? <JourneyBackdrop {...{camp,atmosphere,motion}} phase={time}/> : <CampBackdrop plateUrl={stylePlate} id={scene} label={scenes[scene]} phase={time} paused={!motion}/>,
    icons: Object.fromEntries(Object.keys(controls).map(id=>[id,<img className="camp-ink-icon" src={artUrl('icons/'+id)} alt="" draggable={false}/>])),
  };
  for (const [slot, zone] of Object.entries(slots)) {
    const item = collection.find(item => item.id === picked[slot]);
    const [pose,label]=item.stages[levels[slot]];
    if(slot==='shelter'&&occupied){
      previewArt[zone]=<><OccupiedShelter key={action} item={item} action={action} motion={enabled}
        appearance={outfits[outfit][1]} headwearId={hat==='none'?null:hat}/>{hit(events[zone])}</>;
      continue;
    }
    previewArt[zone] = <><StyleMotion path={item.id+'/'+pose} label={item.name+' · '+label} enabled={motion} />{hit(events[zone])}</>;
  }
  previewArt.workshop=<>{previewArt.workshop}
    {inside&&!walking&&!occupied&&<div className="journey-inside">{hero}</div>}
    <Garland season={season}/>
  </>;
  const stills = Object.fromEntries(collection.map(item=>[item.id,artUrl(item.id+'/'+item.stages[2][0])]));
  const media = {
    ...stills, looks:picked, supplySkin:supplies, supplies:stills[supplies.id], fire:stills.campfire, flowers:stills.daisies, hero:'/camp-svg/chewy/chewy.svg',
    'camp-stones':artUrl('campfire/01-embers'), pet:artUrl(petPath(pet)),
    backpack:artUrl('icons/backpack'), map:artUrl('icons/map'),
    camera:artUrl('icons/camera'), notes:artUrl('icons/notes'), stage:artUrl,
  };
  return <ArtPreview.Provider value={media}><div ref={root} data-automatic={automatic} data-walking={walking} className="camp-study dock scene-trial hearth art-v1"  data-supplies={picked.supplies}
    data-stop={camp?.id} data-variant={camp?.variant} data-action={action} data-live={motion} data-stage={progress.carbs} data-atmosphere={atmosphere}
    data-fire={picked.fire} data-shelter={picked.shelter} data-garden={picked.garden}>
    <FinishedApp previewStages={progress} previewArt={previewArt} />
  </div></ArtPreview.Provider>;
}
export const StyleCampV1 = {
  name: 'B · В стиле Чуви',
  args: { stage: 2, motion: true, pet: 'pet', scene:'08-conifers', phase:'auto', shelter: 'tent', garden: 'daisies', fire: 'campfire', supplies:'provisions-basket', light:'none' },
  parameters: { controls: { disable: false } },
  argTypes: {
    stage: { name: 'Стадия', control: 'radio', options: [0, 1, 2] },
    pet: { name: 'Питомец', options:Object.keys(pets), control:{type:'select',labels:pets} },
    scene: { name: 'Место', options:Object.keys(scenes), control:{type:'select',labels:scenes} },
    phase: { name: 'Время', options:['auto',...Object.keys(DAY_PHASES)], control:{type:'select',labels:{auto:'По часам',...DAY_PHASES}} },
    motion: { name: 'Анимация', control: 'boolean' },
    shelter: choice('shelter', 'Жильё'), garden: choice('garden', 'Растения'),
    fire: choice('fire', 'Очаг'), supplies:choice('supplies','Припасы · жиры'),
    light:{name:'Декоративный свет', options:['none',...choice('light').options],
      control:{type:'select',labels:{none:'Без фонаря',...choice('light').control.labels}}},
  },
  render: args => <StyleCamp {...args} />,
};


const select=(name,labels)=>({name,options:Object.keys(labels),control:{type:'select',labels}});
export const JourneyCamp={
  ...StyleCampV1,
  name:'Путешествие · Живой лагерь',
  render: function Render(args){
    const [,update]=useArgs();
    return <StyleCamp {...args} onAction={action=>update({action})}/>;
  },
  args:{...StyleCampV1.args,scene:'stop-1',phase:'day',action:'idle',autonomous:true,outfit:'classic',hat:'none',charm:'none',season:'plain',atmosphere:true},
  argTypes:{
    scene:select('Стоянка',Object.fromEntries(camps.map(({id,name},i)=>[id,(i+1)+' · '+name]))),
    action:select('Действие Чуви',actions),
    autonomous:{name:'Самостоятельные занятия',control:'boolean'},
    atmosphere:{name:'Атмосфера',control:'boolean'},
    outfit:select('Одежда',Object.fromEntries(Object.entries(outfits).map(([id,[label]])=>[id,label]))),
    hat:select('Головной убор',hats),charm:select('Украшение питомца',charms),season:select('Декор жилья',seasons),
    ...Object.fromEntries(Object.entries(StyleCampV1.argTypes).filter(([key])=>key!=='scene')),
  },
};

export const OriginalCamp={
  ...JourneyCamp,
  name:'Путешествие · Исходные фоны',
  args:{...JourneyCamp.args,scene:'08-conifers',original:true},
  argTypes:{
    ...JourneyCamp.argTypes,
    scene:select('Место',scenes),
    original:{table:{disable:true}},
  },
};
