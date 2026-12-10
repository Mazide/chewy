import { useEffect, useState } from 'react';
import { CAMP_WEATHER, CampBackdrop, backgroundUrl as url, prepareBackdrop } from './CampBackdrop';
import { DAY_PHASES } from './journey-world';
import { CAMP_ART } from './camp-art';
import { CampFittingObjects, FITTING_SLOTS, FittingPlacementControls, useFittingLayout } from './CampFittingObjects';
import './camp-fitting.css';

const backgrounds = [
  ['01-lake', 'Тихое озеро'], ['02-grove', 'Золотая роща'], ['03-meadow', 'Цветущий луг'],
  ['04-coast', 'Морское побережье'], ['05-alpine', 'Горная долина'], ['06-desert', 'Пустыня'],
  ['07-beach', 'Песчаный пляж'], ['08-conifers', 'Хвойный лес'],
];
const animations = {
  '01-lake': { id: 'lake', board: 'LakeTerrain', poses: ['Breeze'], label: 'Лягушка на листе, кувшинка, камыш, рыбка и птица' },
  '02-grove': { id: 'grove', board: 'GroveDetails', poses: ['Autumn'], label: 'Веточка берёзы, падающий лист и две бабочки' },
  '03-meadow': { id: 'meadow', board: 'MeadowDetails', poses: ['Breeze', 'Drizzle'], rainStage: 1, label: 'Одуванчики и три пушинки на ветру' },
  '04-coast': { id: 'coast', board: 'CoastDetails', poses: ['Surf', 'Squall'], rainStage: 1, label: 'Прибой, мокрый песок и брызги у скалистого мыса' },
  '05-alpine': { id: 'alpine', board: 'AlpineDetails', poses: ['Thermal', 'LowCloud'], rainStage: 1, label: 'Туман на горных склонах' },
  '06-desert': { id: 'desert', board: 'DesertDetails', poses: ['Gust', 'WetSand'], rainStage: 1, label: 'Перекати-поле и песок у кустов' },
  '07-beach': { id: 'beach', board: 'BeachDetails', poses: ['Lagoon', 'HighWash'], rainStage: 1, label: 'Рак-отшельник у кромки воды' },
  '08-conifers': { id: 'conifers', board: 'ConifersDetails', poses: ['Drumming', 'Rainfall'], rainStage: 1, label: 'Дятел на стволе и шишка на еловой лапе' },
};
const panel = { margin: '0 auto', padding: 16, color: '#393c32', fontFamily: 'system-ui' };

export default { title: 'Мастерская/Фоны лагеря', id: 'camp-backgrounds', parameters: { layout: 'fullscreen' } };

function useAtmosphere(){
  const [phase,setPhase]=useState('day');
  const [weather,setWeather]=useState('clear');
  const [paused,setPaused]=useState(false);
  return {phase,weather,paused,setPhase,setWeather,setPaused};
}

function Controls({settings}){
  const {phase,setPhase,weather,setWeather,paused,setPaused}=settings;
  return <div className="camp-atmosphere-controls">
    <label>Время суток<select value={phase} onChange={e=>setPhase(e.target.value)}>
      {Object.entries(DAY_PHASES).map(([v,name])=><option key={v} value={v}>{name}</option>)}
    </select></label>
    <label>Погода<select value={weather} onChange={e=>setWeather(e.target.value)}>
      {Object.entries(CAMP_WEATHER).map(([v,name])=><option key={v} value={v}>{name}</option>)}
    </select></label>
    <button onClick={()=>setPaused(!paused)}>{paused?'Воспроизвести':'Пауза'}</button>
  </div>;
}

function BackgroundGallery(){
  const settings=useAtmosphere();
  return <main style={{ ...panel,maxWidth:930 }}>
    <Controls settings={settings}/>
    <div style={{display:'grid',gridTemplateColumns:'repeat(auto-fit,minmax(155px,1fr))',gap:16}}>
      {backgrounds.map(([id,label])=><figure key={id} style={{margin:0}}>
        <a href={url(id)} target="_blank" rel="noreferrer" aria-label={label+' · исходный SVG'}>
          <CampBackdrop id={id} label={label} {...settings}/>
        </a>
        <figcaption style={{paddingTop:4}}>{animations[id]
          ? <a href={'/?path=/story/camp-backgrounds--' + animations[id].id + '-animated'} target="_top">{label} · анимация</a>
          : label}</figcaption>
      </figure>)}
    </div>
  </main>;
}

export const Gallery={name:'Фоны · SVG',render:()=> <BackgroundGallery/>};

function DaylightComparison() {
  const [id, setId] = useState(backgrounds[0][0]);
  const [weather, setWeather] = useState('clear');
  const label = backgrounds.find(([value]) => value === id)[1];
  return <main style={{ ...panel, maxWidth: 690 }}>
    <div className="camp-atmosphere-controls">
      <label>Фон<select value={id} onChange={e => setId(e.target.value)}>
        {backgrounds.map(([value, name]) => <option key={value} value={value}>{name}</option>)}
      </select></label>
      <label>Погода<select value={weather} onChange={e => setWeather(e.target.value)}>
        {Object.entries(CAMP_WEATHER).map(([value, name]) => <option key={value} value={value}>{name}</option>)}
      </select></label>
    </div>
    <div style={{display: 'grid', gridTemplateColumns: 'repeat(2,minmax(0,1fr))', gap: 12}}>
      {['morning', 'day'].map(phase => <figure key={phase} style={{margin: 0}}>
        <figcaption style={{marginBottom: 6}}>{DAY_PHASES[phase]}</figcaption>
        <CampBackdrop id={id} label={label + ' · ' + DAY_PHASES[phase]} phase={phase} weather={weather} paused/>
      </figure>)}
    </div>
  </main>;
}

export const MorningAndDay = { name: 'Утро и день', render: () => <DaylightComparison/> };

function AnimatedBackdrop({id, label, settings, foreground, prepared}) {
  const animation = animations[id];
  const stage = settings.weather === 'rain' ? (animation.rainStage ?? 0) : 0;
  return <CampBackdrop id={id} label={label + ' · ' + animation.label} {...settings}
    animation={animation} stage={stage} foreground={foreground} prepared={prepared}/>;
}

function CampFitting() {
  const settings = useAtmosphere();
  const [visible, setVisible] = useState({ id: '05-alpine' });
  const [requested, request] = useState({ id: visible.id });
  const [failed, setFailed] = useState(null);
  const id = visible.id;
  useEffect(() => {
    if (requested.id === id) return;
    let current = true;
    prepareBackdrop(requested.id).then(prepared => {
      if (current) setVisible({ id: requested.id, prepared });
    }, () => {
      if (current) setFailed(requested);
    });
    return () => { current = false; };
  }, [requested, id]);
  const [equipment, setEquipment] = useState(() => Object.fromEntries(
    FITTING_SLOTS.map(slot => [slot.key, CAMP_ART.find(item => item.id === slot.initial)]),
  ));
  const [stages, setStages] = useState(() => Object.fromEntries(FITTING_SLOTS.map(slot => [slot.key, 2])));
  const editing = useFittingLayout(equipment);
  const label = backgrounds.find(([key]) => key === id)[1];
  const changePlace = step => request(previous => {
    const index = backgrounds.findIndex(([key]) => key === previous.id);
    return { id: backgrounds[(index + step + backgrounds.length) % backgrounds.length][0] };
  });

  return <main className="camp-fitting">
    <div className="camp-fitting-preview" data-background={id} aria-busy={requested.id !== id && failed !== requested}>
      <AnimatedBackdrop id={id} label={'Лагерь Чуви · ' + label} settings={settings} prepared={visible.prepared}
        foreground={<CampFittingObjects editing={editing} stages={stages} paused={settings.paused} background={id} phase={settings.phase} weather={settings.weather}/>}/>
      <nav className="camp-fitting-places" aria-label="Смена фона">
        <button type="button" onClick={() => changePlace(-1)} aria-label="Предыдущий фон">←</button>
        <select aria-label="Фон лагеря" value={requested.id} onChange={e => request({ id: e.target.value })}>
          {backgrounds.map(([key, name]) => <option key={key} value={key}>{name}</option>)}
        </select>
        <button type="button" onClick={() => changePlace(1)} aria-label="Следующий фон">→</button>
      </nav>
      {failed === requested && <button type="button" className="camp-backdrop-retry"
        onClick={() => request({ id: requested.id })}>Загрузить фон ещё раз</button>}
    </div>
    <section className="camp-fitting-panel">
      <h1>Примерка лагеря</h1>
      <Controls settings={settings}/>
      <FittingPlacementControls editing={editing}/>
      {FITTING_SLOTS.map(({key, label: slotLabel}) => <fieldset key={key}>
        <legend>{slotLabel}</legend>
        <select aria-label={slotLabel} value={equipment[key].id} onChange={e => {
          const item = CAMP_ART.find(entry => entry.id === e.target.value);
          editing.rememberSlot(key);
          setEquipment(previous => ({...previous, [key]: item}));
        }}>
          {CAMP_ART.filter(item => item.slot === key).map(item =>
            <option key={item.id} value={item.id}>{item.name}</option>)}
        </select>
        <select aria-label={'Стадия · ' + slotLabel} value={stages[key]} onChange={e => {
          const stage = Number(e.target.value);
          setStages(previous => ({...previous, [key]: stage}));
        }}>
          {equipment[key].stages.map(([pose, name], i) => <option key={pose} value={i}>{name}</option>)}
        </select>
      </fieldset>)}
    </section>
  </main>;
}

export const Fitting = { name: 'Примерка лагеря', render: () => <CampFitting/> };

function LandscapeCollection() {
  const settings = useAtmosphere();
  const ids = ['05-alpine', '06-desert', '07-beach', '08-conifers'];
  return <main style={{ ...panel, maxWidth: 1120 }}>
    <Controls settings={settings}/>
    <div style={{display: 'grid', gridTemplateColumns: 'repeat(auto-fit,minmax(min(100%,210px),1fr))', gap: 14}}>
      {backgrounds.filter(([id]) => ids.includes(id)).map(([id,label]) => <figure key={id} style={{margin: 0}}>
        <figcaption style={{marginBottom: 6}}>
          <a href={'/?path=/story/camp-backgrounds--' + animations[id].id + '-animated'} target="_top">{label}</a>
        </figcaption>
        <AnimatedBackdrop id={id} label={label} settings={settings}/>
      </figure>)}
    </div>
  </main>;
}

export const Landscapes = { name: 'Долина, пустыня, пляж и лес', render: () => <LandscapeCollection/> };

function BackgroundPreview({id}) {
  const settings = useAtmosphere();
  const label = backgrounds.find(([value]) => value === id)[1];
  return <main style={{ ...panel, maxWidth: 690 }}>
    <header style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: 10 }}>
      <h1 style={{ fontSize: 20, margin: 0 }}>{label}</h1>
    </header>
    <Controls settings={settings}/>
    <div className="camp-background-preview">
      <figure><figcaption>Исходный SVG</figcaption><img src={url(id)} alt={label}/></figure>
      <figure className="camp-background-animated">
        <figcaption>Анимация</figcaption>
        <AnimatedBackdrop id={id} label={label} settings={settings}/>
      </figure>
    </div>
  </main>;
}
export const LakeAnimated = { name: 'Тихое озеро · анимация', render: () => <BackgroundPreview id="01-lake"/> };
export const GroveAnimated = { name: 'Золотая роща · анимация', render: () => <BackgroundPreview id="02-grove"/> };
export const MeadowAnimated = { name: 'Цветущий луг · анимация', render: () => <BackgroundPreview id="03-meadow"/> };
export const CoastAnimated = { name: 'Морское побережье · анимация', render: () => <BackgroundPreview id="04-coast"/> };
export const AlpineAnimated = { name: 'Горная долина · анимация', render: () => <BackgroundPreview id="05-alpine"/> };
export const DesertAnimated = { name: 'Пустыня · анимация', render: () => <BackgroundPreview id="06-desert"/> };
export const BeachAnimated = { name: 'Песчаный пляж · анимация', render: () => <BackgroundPreview id="07-beach"/> };
export const ConifersAnimated = { name: 'Хвойный лес · анимация', render: () => <BackgroundPreview id="08-conifers"/> };
