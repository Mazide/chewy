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

function FinishedApp({ previewStages, previewArt, previewProvisions, galleryOnlyPreview = false }) {
  const compact = useSyncExternalStore(subscribe, () => compactViewport.matches);
  return <main className="chewy-app" aria-label="Чуви" lang="ru">
    <ScreenStudy previewArt={previewArt} previewProvisions={previewProvisions} previewStages={previewStages} presentation="app" initialScreen="camp" reviewMode="prototype" galleryOnlyPreview={galleryOnlyPreview} reviewDevice={compact ? 'compact' : 'standard'} />
  </main>;
}

export default {
  title: 'Чуви',
  id: 'chewy',
  parameters: { layout: 'fullscreen', controls: { disable: true } },
};
export const App = { name: 'Готовый дизайн', render: () => <FinishedApp /> };
export const WithoutCamera = { name: 'Без доступа к камере', render: () => <FinishedApp galleryOnlyPreview /> };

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

const slots = { shelter: 'workshop', garden: 'garden', fire: 'fuel', light: 'provisions' };
function choice(slot, name) {
  const items = collection.filter(item => item.slot === slot);
  return { name, options: items.map(item => item.id), control: { type: 'select',
    labels: Object.fromEntries(items.map(item => [item.id, item.name])) } };
}

function StyleCamp({ stage, motion, pet, scene, phase, ...picked }) {
  const previewArt = {
    pet: <StyleMotion path={petPath(pet)} label={pets[pet]} enabled={motion} />,
    phase: phase === 'auto' ? undefined : phase,
    background: time => <CampBackdrop plateUrl={stylePlate} id={scene} label={scenes[scene]} phase={time} paused={!motion}/>,
    icons: Object.fromEntries(Object.keys(controls).map(id=>[id,<img className="camp-ink-icon" src={artUrl('icons/'+id)} alt="" draggable={false}/>])),
  };
  for (const [slot, zone] of Object.entries(slots)) {
    const item = collection.find(item => item.id === picked[slot]);
    previewArt[zone] = <StyleMotion path={item.id + '/' + item.stages[stage][0]} label={item.name + ' · ' + item.stages[stage][1]} enabled={motion} />;
  }
  const stills = Object.fromEntries(collection.map(item=>[item.id,artUrl(item.id+'/'+item.stages[2][0])]));
  const media = {
    ...stills, fire:stills.campfire, flowers:stills.daisies, hero:'/camp-svg/chewy/chewy.svg',
    'camp-stones':artUrl('campfire/01-embers'), pet:artUrl(petPath(pet)),
    backpack:artUrl('icons/backpack'), map:artUrl('icons/map'),
    camera:artUrl('icons/camera'), notes:artUrl('icons/notes'), stage:artUrl,
  };
  return <ArtPreview.Provider value={media}><div className="camp-study dock scene-trial hearth art-v1"  data-light={picked.light}
    data-fire={picked.fire} data-shelter={picked.shelter} data-garden={picked.garden}>
    <FinishedApp previewStages={{ protein: stage, carbs: stage, plants: stage, fats: stage }} previewArt={previewArt} />
  </div></ArtPreview.Provider>;
}
export const StyleCampV1 = {
  name: 'B · В стиле Чуви',
  args: { stage: 2, motion: true, pet: 'pet', scene:'08-conifers', phase:'auto', shelter: 'tent', garden: 'daisies', fire: 'campfire', light: 'provisions-basket' },
  parameters: { controls: { disable: false } },
  argTypes: {
    stage: { name: 'Стадия', control: 'radio', options: [0, 1, 2] },
    pet: { name: 'Питомец', options:Object.keys(pets), control:{type:'select',labels:pets} },
    scene: { name: 'Место', options:Object.keys(scenes), control:{type:'select',labels:scenes} },
    phase: { name: 'Время', options:['auto',...Object.keys(DAY_PHASES)], control:{type:'select',labels:{auto:'По часам',...DAY_PHASES}} },
    motion: { name: 'Анимация', control: 'boolean' },
    shelter: choice('shelter', 'Жильё'), garden: choice('garden', 'Растения'),
    fire: choice('fire', 'Очаг'), light: choice('light', 'Припасы или свет'),
  },
  render: args => <StyleCamp {...args} />,
};
