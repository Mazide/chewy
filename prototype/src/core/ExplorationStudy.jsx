import { useEffect, useRef, useState } from 'react';
import { StudyContentContext, StudyMedia } from './StudyMedia.jsx';
import { Mark, BackChip, RecordPage } from './RecordPage.jsx';
import { artUrl } from './chewy-style.js';
import { usePhoneDialog } from './usePhoneDialog.js';
import { Headwear, HeroAppearance } from './Headwear.jsx';
import { FoundWardrobe } from './FoundWardrobe.jsx';
import { SANDBOX_DEVICES } from './sandbox-scene-layout.js';
import { JOURNEY_STOPS } from './journey-world.js';
import { createExplorationStudy, EXPLORATION_ACTIVITIES, EXPLORATION_DEMO, EXPLORATION_ROUTES, observeExplorationActivity, placeExplorationFinding, selectExplorationRoute } from './exploration-study.js';
import './screen-study.css';
import './screen-study-content.css';
import './exploration-study.css';

export function ExplorationControls({ state, dayKey, onActivity, source, onSource }) {
  const [kind, setKind] = useState('steps');
  const [amount, setAmount] = useState('0');
  const [error, setError] = useState('');
  const activity = EXPLORATION_ACTIVITIES.find(item => item.id === kind);
  const peak = state.activityPeaks[dayKey]?.[kind] ?? 0;
  useEffect(() => { setAmount(String(peak)); setError(''); }, [kind, dayKey, peak]);
  const send = value => {
    const total = Number(value);
    if (String(value).trim() === '' || total < 0 || !Number.isSafeInteger(total)
      || !Number.isSafeInteger(total * (EXPLORATION_DEMO.progressPerDiscovery / activity.samplePerDiscovery))) {
      setError('Введи допустимое целое неотрицательное значение.'); return;
    }
    if (onActivity({ kind, amount: total }) === false) { setError('Активность не сохранена. Проверь доступ к сессии и попробуй ещё раз.'); return; }
    setAmount(String(total)); setError('');
  };
  return <section className="exploration-inspector" aria-label="Подставная активность">
    <h2>Активность · демо</h2>
    <label>Вид активности<select value={kind} onChange={event => setKind(event.target.value)}>{EXPLORATION_ACTIVITIES.map(item => <option value={item.id} key={item.id}>{item.label}</option>)}</select></label>
    <label>Состояние источника<select value={source} onChange={event => onSource(event.target.value)}><option value="sample">Пример активности доступен</option><option value="not-connected">Данные не подключены</option><option value="no-data">Новых данных нет</option></select></label>
    <form onSubmit={event => { event.preventDefault(); if (source === 'sample') send(amount); }}><label>{activity.inputLabel}<input type="number" min="0" step="1" value={amount} onChange={event => setAmount(event.target.value)} /></label><button type="submit" disabled={source !== 'sample'}>Передать активность</button></form>
    <p>{dayKey}. {activity.label}: уже учтено {peak} {activity.unit}.</p>
    <button type="button" disabled={source !== 'sample'} onClick={() => send(peak + activity.increment)}>Ещё {activity.increment} {activity.unit}</button>
    {error && <p role="alert">{error}</p>}
    <p>Условный пример открытия: {activity.samplePerDiscovery} {activity.unit}. Это тюнинг пробы, не норма нагрузки. Health не подключён.</p>
    <p>Виды пока не складываются: учитываем наибольший условный вклад за день. Объединение независимых занятий и реальных источников ещё открыто.</p>
  </section>;
}

function VicinityMap({ route, progress, found, headwearId }) {
  const fraction = found ? .58 : .58 * Math.min(1, progress / EXPLORATION_DEMO.progressPerDiscovery);
  const [x, y] = route?.id === 'brook' ? [27, 47] : [77, 49];
  const position = t => ({ left:(50 + (x - 50) * t) + '%', top:(80 + (y - 80) * t) + '%' });
  return <div className={'exploration-map exploration-map-' + (route?.id ?? 'all')} role="img"
    aria-label={found ? 'Место исследовано' : fraction ? 'Чуви идёт по тропинке' : 'Две тропинки рядом с лагерем'}>
    <img src={artUrl('maps/vicinity')} alt="" />
    {found && <span style={position(1)}><Mark name="star" /></span>}
    <div className="exploration-map-hero" style={position(fraction)}><HeroAppearance headwearId={found ? route.findingId : headwearId} /></div>
  </div>;
}

function ActivityInfo({ trigger, onClose, children }) {
  const dialog = usePhoneDialog(trigger);
  return <dialog ref={dialog} className="record-details" aria-label="Окрестности"
    onClick={event => { if (event.target === event.currentTarget) onClose(); }}
    onCancel={event => { event.preventDefault(); onClose(); }}>
    <section className="record-paper">
      <header><h3>Окрестности</h3><button type="button" className="record-button record-chip" aria-label="Закрыть" onClick={onClose}><Mark name="close" /></button></header>
      {children}
    </section>
  </dialog>;
}

export function ExplorationView({ state, headwearId, inventory = { applied:{headwear:headwearId} }, landscape, source = 'sample', onSelectRoute, onFindings, onBack, currentStopIndex = 0 }) {
  const heading = useRef(null);
  const [error, setError] = useState('');
  useEffect(() => { heading.current?.focus(); }, []);
  const route = EXPLORATION_ROUTES.find(item => item.id === state.selectedRouteId);
  const found = route && state.found.includes(route.findingId);
  const progress = route ? state.progress[route.id] : 0;
  const origin = route ? state.originStops?.[route.id] : null;
  const oldStop = origin != null && origin !== currentStopIndex;
  const sourceCopy = source === 'not-connected' ? 'Данные активности пока не подключены. Можно осмотреть окрестности и свои находки.' : source === 'no-data' ? 'Новых данных об активности пока нет. Всё, что уже открыли, остаётся с нами.' : 'Прогулки, велосипед, плавание и другие занятия помогают Чуви исследовать окрестности.';
  const [info, setInfo] = useState(null);
  const tools = <>
    <BackChip label="К карте" onBack={onBack} />
    <h1 ref={heading} tabIndex={-1} className="capture-sr-only">Окрестности</h1>
    <button type="button" className="record-button record-chip" aria-label="Подробнее" aria-haspopup="dialog" onClick={event => setInfo(event.currentTarget)}><Mark name="info" /></button>
    <button type="button" className="record-button record-chip" aria-label="Мои находки" onClick={() => onFindings()}><Mark name="star" /></button>
  </>;
  const actions = found && <button type="button" className="record-button" data-primary onClick={() => onFindings(route.findingId)}><Mark name="star" />Рассмотреть находку</button>;
  return <RecordPage {...{inventory, landscape, tools, actions}} clearing={false} className="vicinity-page">
    <section className="record-paper record-page exploration-scroll">
      <VicinityMap {...{route, progress, found, headwearId}} />
      <div className="exploration-routes" aria-label="Места рядом с лагерем">
        {EXPLORATION_ROUTES.map(item => {
          const done = state.found.includes(item.findingId);
          const current = item.id === state.selectedRouteId;
          const status = done ? 'Исследовано' : current ? 'Идём сюда' : state.progress[item.id] ? 'Тропинка уже знакома' : 'Пока незнакомое место';
          return <button type="button" className="gear-tile" key={item.id} aria-pressed={current} aria-label={item.name + ' ' + status}
            onClick={() => setError(onSelectRoute(item.id) === false ? 'Не удалось сохранить выбор места. Попробуй ещё раз.' : '')}>
            {done ? <Headwear id={item.findingId} /> : <Mark name={current || state.progress[item.id] ? 'footprints' : 'signpost'} />}
            <strong>{item.name}</strong>
          </button>;
        })}
      </div>
      <div className="exploration-copy" aria-live="polite">
        <h2>{found ? 'Смотри, что нашлось!' : !route ? 'Выберем, куда заглянуть' : progress ? progress >= EXPLORATION_DEMO.progressPerDiscovery / 2 ? 'Уже виднеется за поворотом' : 'Тропинка становится знакомой' : 'Начало маленького приключения'}</h2>
        {found && <p>{route.findingName}. Она уже в рюкзаке — можно примерить.</p>}
      </div>
      {error && <p role="alert">{error}</p>}
    </section>
    {info && <ActivityInfo trigger={info} onClose={() => setInfo(null)}>
      <p>{sourceCopy}</p>
      {oldStop && <p className="exploration-origin">Начали у стоянки «{JOURNEY_STOPS[Math.min(origin, JOURNEY_STOPS.length - 1)]?.name}». Можно закончить эту тропу и после переезда.</p>}
      {route && !found && <p className="exploration-gentle">Спешить некуда. Продолжим, когда захочется.</p>}
    </ActivityInfo>}
  </RecordPage>;
}

export function ExplorationStudy() {
  const [state, setState] = useState(createExplorationStudy);
  const [screen, setScreen] = useState('camp');
  const [initialFindingId, setInitialFindingId] = useState(null);
  const [deviceKey, setDeviceKey] = useState('standard');
  const [source, setSource] = useState('sample');
  const [day, setDay] = useState(0);
  const [revision, setRevision] = useState(0);
  const device = SANDBOX_DEVICES[deviceKey];
  const dayKey = new Date(Date.UTC(2026, 9, 29 + day)).toISOString().slice(0, 10);
  const inventory = { coins: 0, owned: state.found, applied: { headwear: state.placedId } };
  const store = { applyHeadwear: id => { setState(current => placeExplorationFinding(current, id)); return true; } };
  const openFindings = id => { setInitialFindingId(id ?? null); setScreen('findings'); };
  const reset = () => { setInitialFindingId(null); setState(createExplorationStudy()); setDay(0); setSource('sample'); setScreen('camp'); setRevision(value => value + 1); };
  return <StudyContentContext.Provider value><section className="screen-study screen-study-content exploration-study">
    <header className="study-workbench-heading"><h1>Активность и окрестности · проба</h1><p>Место → активность → находка → шляпа на Чуви. Подставные данные, черновые вещи. Основной прототип сохраняет этот цикл; здесь независимая проба до перезагрузки.</p></header>
    <div className="study-workbench-layout"><div className={`study-device-host study-device-${deviceKey}`} style={{ '--study-width': `${device.width}px` }}>
      <div className="study-phone exploration-phone" style={{ aspectRatio: `${device.width}/${device.height}`, '--study-safe-top': `${device.safeTop}px`, '--study-safe-bottom': `${device.safeBottom}px` }}>
        {screen === 'vicinity' ? <ExplorationView state={state} headwearId={state.placedId} source={source} onSelectRoute={id => { setState(current => selectExplorationRoute(current, id)); return true; }} onFindings={openFindings} onBack={() => setScreen('camp')} /> : screen === 'findings' ? <FoundWardrobe initialFindingId={initialFindingId} inventory={inventory} store={store} onCamp={() => setScreen('camp')} onExplore={() => setScreen('vicinity')} /> : <>
          <header className="study-top"><h1>Лесная стоянка</h1></header>
          <div className="exploration-scroll"><div className="study-mini-camp exploration-camp" aria-label="Лагерь Чуви"><StudyMedia kind="tent" label="Палатка" /><HeroAppearance headwearId={state.placedId} /><StudyMedia kind="fire" label="Костёр" /></div><div className="exploration-copy"><h2>{state.placedId ? 'Теперь у Чуви новая шляпа' : 'Что там за деревьями?'}</h2><p>Рядом с лагерем есть тихий берег и тропа среди сосен. Заглянем?</p></div></div>
          <footer className="exploration-actions"><button type="button" className="study-primary" onClick={() => setScreen('vicinity')}>Исследовать окрестности</button><button type="button" onClick={() => openFindings()}>Мои находки</button></footer>
        </>}<div className="study-home-indicator" aria-hidden="true" />
      </div></div>
      <aside className="study-inspector" aria-label="Инструменты пробы активности"><label>Размер телефона<select value={deviceKey} onChange={event => setDeviceKey(event.target.value)}>{Object.entries(SANDBOX_DEVICES).map(([id,data]) => <option value={id} key={id}>{data.label}</option>)}</select></label>
        <ExplorationControls key={revision} state={state} dayKey={dayKey} source={source} onSource={setSource} onActivity={sample => { setState(current => observeExplorationActivity(current, { ...sample, dayKey })); return true; }} />
        <button type="button" onClick={() => setDay(value => value + 1)}>Следующий день</button>
        <h2>Находки · черновик</h2><p>Два головных убора для проверки примерки и сохранения выбора. Названия и рисунки не финальные. Одежду для других частей тела пока не добавляем.</p><button type="button" onClick={reset}>Начать пробу заново</button>
      </aside>
    </div>
  </section></StudyContentContext.Provider>;
}
