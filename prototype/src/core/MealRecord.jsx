import { useContext, useEffect, useId, useLayoutEffect, useRef, useState } from 'react';
import { ArtPreview } from './ArtPreview';
import { artUrl, stageUrl } from './chewy-style';
import { StyleMotion } from './StyleMotion';
import { camps, JourneyBackdrop } from './JourneyBackdrop';
import { HeroAppearance } from './Headwear';
import { pets, petPath } from './style-catalog';
import { CAPTURE_FAILURE_COPY, capturePhotos, formatCaptureTime } from './capture-session.js';
import { captureEntryTitle, samplePhoto } from './study-content.js';
import { LIST_WORDS } from './meal-words.js';
import { recordObjects, recordOutcome } from './meal-record.js';
import { usePhoneDialog } from './usePhoneDialog.js';
import './meal-record.css';

function Mark({ name }) {
  return <img className="record-mark" src={artUrl('icons/' + name)} alt="" draggable={false} />;
}

function Landscape({ objects, stages, step, phase, preview }) {
  const camp = camps[Math.min(step, camps.length - 1)];
  const looks = Object.fromEntries(objects.map(item => ['data-' + item.slot, item.id]));
  return <div className="record-landscape scene-trial hearth art-v1" {...looks} data-variant={camp.variant} aria-hidden="true" inert="">
    {preview?.background ? preview.background(preview.phase ?? phase) : <JourneyBackdrop camp={camp} phase={phase} motion={false} />}
    <div className={`sandbox-time-${preview?.phase ?? phase}`}>
      {objects.map(item => <div className="sandbox-world-object" key={item.metric} data-scene-object={item.zone} data-daily-stage={stages[item.metric]}>
        <img src={stageUrl(item, stages[item.metric])} alt="" />
      </div>)}
    </div>
  </div>;
}

// Frame the characters in the space left below short entries. A long sheet
// can cover the whole scene without cutting across a face.
function Clearing({ inventory, heroState }) {
  const pet = inventory.applied.pet;
  return <div className="record-clearing" aria-hidden="true">
    <HeroAppearance expression={heroState} headwearId={inventory.applied.headwear} />
    <img src={artUrl(petPath(pets[pet] ? pet : 'pet'))} alt="" />
  </div>;
}

function RecordHeader({ job, photos, selected, waiting, dayLabel, openAlbum }) {
  const index = Math.max(0, photos.findIndex(photo => photo.id === selected));
  const time = formatCaptureTime(job.createdAt);
  const saved = job.result ? 'Правки сохранены' : photos.length > 1 ? 'Снимки сохранены' : 'Фото сохранено';
  return <header className="record-heading">
    <button type="button" className="record-print"
      aria-label={waiting ? `Открыть отправленное фото ${index + 1} из ${photos.length}` : 'Открыть снимок блюда'}
      aria-description={waiting ? saved : undefined} aria-haspopup="dialog" onClick={openAlbum}>
      {photos.length > 1 && <img className="record-back-print" src={samplePhoto(photos[(index + 1) % photos.length].imageKey).src} alt="" />}
      <img className="record-cover" src={samplePhoto(photos[index].imageKey).src} alt="" />
      {waiting && <span className="record-saved"><Mark name="check" /></span>}
    </button>
    <div>
      <h2>{waiting ? captureEntryTitle(job, photos[0].imageKey) : job.result.name}</h2>
      <div className="record-meta">
        <time dateTime={new Date(job.createdAt).toISOString()}>{dayLabel ? dayLabel + ' · ' : <span className="capture-sr-only">Запись в </span>}{time}</time>
        {photos.length > 1 && <button type="button" className="record-count" aria-haspopup="dialog"
          aria-label={`Снимки · ${photos.length}`} onClick={openAlbum}><Mark name="photos" />{photos.length}</button>}
      </div>
    </div>
  </header>;
}

function Tags({ names, reading, unclear = false }) {
  return <span className="record-tags">{names.map(name => {
    const kind = unclear ? 'unclear' : reading.named.includes(name) ? 'named' : 'seen';
    return <span className="record-tag" key={name} data-products={kind}>
      <span className="capture-sr-only">{LIST_WORDS[kind]}: </span>
      {kind === 'named' && <Mark name="pencil" />}{name}
    </span>;
  })}</span>;
}

function RecordOutcome({ outcome, onLocate, initialMetric, animate, previous }) {
  const { reading, pieces, loose } = outcome;
  const [opened, setOpened] = useState(initialMetric);
  const [arrived, setArrived] = useState(() => !animate || window.matchMedia('(prefers-reduced-motion: reduce)').matches);
  const detail = useRef(null);
  const detailId = useId();
  const selected = pieces.find(item => item.metric === opened);
  useEffect(() => {
    if (arrived) return;
    const timer = window.setTimeout(() => setArrived(true), 460);
    return () => window.clearTimeout(timer);
  }, [arrived]);
  useLayoutEffect(() => {
    if (opened && !detail.current?.hidden) detail.current?.scrollIntoView({ block:'nearest' });
  }, [opened]);
  return <>
    {pieces.length > 0 && <div className="record-pieces" role="group" aria-label={previous ? 'Вклад до уточнения' : 'Вклад этого блюда'}>
      {pieces.map(item => {
        const { metric, name, from, to, sources, mapping, change } = item;
        const spoken = sources.map(source => LIST_WORDS[reading.named.includes(source) ? 'named' : 'seen'] + ': ' + source);
        return <button type="button" key={metric} data-meal-contribution={metric} className="record-piece"
          aria-label={name} aria-description={[mapping, change, ...spoken].join('. ')}
          aria-expanded={metric === opened} aria-controls={detailId} onClick={() => setOpened(metric === opened ? null : metric)}>
          <span className="record-drawings" aria-hidden="true">
            {from !== to && <><img className="record-before" src={stageUrl(item, from)} alt="" /><Mark name="arrow" /></>}
            <StyleMotion path={item.id + '/' + item.poses[arrived ? to : from]} label="" enabled />
          </span>
          <Tags names={sources} reading={reading} />
        </button>;
      })}
    </div>}
    <div className="record-link" ref={detail} id={detailId} hidden={!selected} aria-live="polite">
      {selected && <>
        <div><strong>{selected.name} · {selected.mapping}</strong><span>{selected.change}</span></div>
        {onLocate && <button type="button" className="record-button" data-locate-metric={opened}
          aria-label={`Показать в лагере · ${selected.name}`} onClick={() => onLocate(opened)}>В лагере</button>}
      </>}
    </div>
    {reading.headline === 'noted' && <h3>{reading.title}</h3>}
    {loose.length > 0 && <Tags names={loose} reading={reading} />}
    {(reading.unclear.length > 0 || reading.hint) && <div className="record-question">
      <Mark name="question" />
      <div>
        {reading.unclear.length > 0 && <Tags names={reading.unclear} reading={reading} unclear />}
        {reading.hint && <p><span className="capture-sr-only">{reading.title}. </span>{reading.hint}</p>}
      </div>
    </div>}
  </>;
}

function Pending({ job, onPrevious }) {
  const updating = !!job.result;
  const notFood = job.status === 'notFood';
  const failed = job.status === 'failed';
  const offline = failed && job.failure === 'offline';
  const failure = CAPTURE_FAILURE_COPY[job.failure] ?? CAPTURE_FAILURE_COPY.error;
  let title = updating ? 'Уточняем разбор' : job.attempt > 1 ? 'Снова на разборе' : 'Разбираем еду';
  let message;
  if (notFood) {
    title = 'Не удалось узнать еду';
    message = updating ? 'Можно уточнить описание или снимки.' : 'Можно описать блюдо или показать его с другого ракурса.';
  } else if (failed) {
    title = updating && job.failure === 'error' ? 'Не получилось уточнить' : failure.title;
    message = updating ? offline ? 'Отправь правки, когда появится связь.' : 'Можно отправить те же правки ещё раз.'
      : failure.action ?? failure.text;
  }
  return <>
    <div className="record-status" role="status" data-pending={!notFood && !failed}>
      <Mark name={notFood ? 'question' : offline ? 'offline' : failed ? 'retry' : 'lens'} />
      <div><h3>{title}</h3>{message && <p>{message}</p>}</div>
    </div>
    {updating && <button type="button" className="record-button record-previous" onClick={onPrevious}
      aria-label={`Открыть прежний разбор · ${job.result.name}`}>Открыть прежний разбор</button>}
  </>;
}

function RecordDetails({ job, outcome, title, trigger, onClose, onCancel, onPhotos }) {
  const dialog = usePhoneDialog(trigger);
  const entry = outcome ? job.result : job;
  return <dialog ref={dialog} className="record-details" aria-label={title}
    onClick={event => { if (event.target === event.currentTarget) onClose(); }}
    onCancel={event => { event.preventDefault(); onClose(); }}>
    <section className="record-paper">
      <header><h3>{title}</h3><button type="button" className="record-button record-chip" onClick={onClose}
        aria-label={outcome ? 'Свернуть пояснение' : 'Закрыть детали'}><Mark name="close" /></button></header>
      <p className="record-portion"><Mark name={['bowl-small','bowl-regular','bowl-large'][entry.portion]} />
        Порция: {['небольшая','обычная','большая'][entry.portion]}.</p>
      {entry.notes?.trim() && <p>Твои детали: {entry.notes.trim()}</p>}
      {outcome ? <>
        <p>Количество соли и свободных сахаров по снимку не установлено.</p>
        <p>Вклад складывается из продуктов, которые удалось узнать в этом блюде.</p>
        {outcome.removed.map(item => <p key={item.metric}>{item.name} · Прежний вклад снят</p>)}
      </> : <>
        {job.status === 'processing' && <p>{job.result ? 'Когда разбор будет готов, эта запись обновится.' : 'Готовый разбор появится в лагере и в дневнике «Сегодня».'}</p>}
        {job.result && <p>В дневнике остаётся прежний результат.</p>}
        {job.status === 'notFood' && <button type="button" className="record-button" onClick={onPhotos}><Mark name="gallery" />Изменить фото</button>}
        <button type="button" className="record-button" onClick={onCancel}>{job.result ? 'Отменить уточнение' : 'Отменить разбор'}</button>
      </>}
    </section>
  </dialog>;
}

export function MealRecord({ job, inventory, landscape, previous, updated, initialMetric, animate, dayLabel, selectedPhoto,
  onOpen, backLabel, onBack, onLocate, onEdit, onConfirm, onRetry, onPrevious, onResume, exitLabel, onExit }) {
  const [trigger, setTrigger] = useState(null);
  const art = useContext(ArtPreview);
  const objects = recordObjects(inventory, art?.looks);
  const ready = job.status === 'ready';
  const waiting = !ready && !previous;
  const photos = capturePhotos(job, !waiting);
  const outcome = waiting ? null : recordOutcome({ ...job.result, imageKey:photos[0].imageKey }, job.campEffect, objects);
  const details = waiting ? 'Детали записи' : 'Подробнее о разборе';
  const failed = waiting && job.status === 'failed';
  const notFood = waiting && job.status === 'notFood';
  const clarify = outcome?.reading.needsCorrection;
  const exit = <button type="button" className="record-button" data-primary={!failed && !notFood} onClick={onExit}>
    {exitLabel === 'В лагерь' && <img src={stageUrl(objects[0], 2)} alt="" />}{exitLabel}
  </button>;
  return <div className="capture-analysis meal-record">
    <Landscape {...landscape} objects={objects} />
    <header className="record-tools">
      <button type="button" className="record-button record-chip" aria-label={backLabel} onClick={onBack}><Mark name="back" /></button>
      <button type="button" className="record-button record-chip" aria-haspopup="dialog" aria-label={details}
        onClick={event => setTrigger(event.currentTarget)}><Mark name="info" /></button>
      {ready && <button type="button" className="record-button record-chip" aria-label="Удалить запись" aria-haspopup="dialog"
        onClick={() => onConfirm('delete')}><Mark name="trash" /></button>}
    </header>
    <section className="record-paper record-page" aria-label={previous ? 'Прежний разбор' : 'Разбор еды'}>
      <RecordHeader {...{job, photos, waiting, dayLabel}} selected={selectedPhoto} openAlbum={onOpen} />
      {previous && <p role="status">{job.status === 'failed' ? 'Правки сохранены и ждут повтора.' : job.status === 'notFood' ? 'Еду по новым снимкам пока не удалось узнать.' : 'Правки ещё на разборе.'} {dayLabel ? 'В дневнике за этот день сохранён прежний вклад.' : 'Вклад этого блюда в лагерь пока прежний.'}</p>}
      {updated && <p role="status">Уточнение готово. Здесь обновлённый разбор.</p>}
      {waiting ? <Pending job={job} onPrevious={onPrevious} /> :
        <RecordOutcome {...{outcome, initialMetric, onLocate, animate, previous}} />}
    </section>
    <Clearing inventory={inventory} heroState={landscape.heroState} />
    <footer className="record-actions">
      {ready && <button type="button" className="record-button" aria-label={clarify ? 'Уточнить состав' : 'Уточнить результат'}
        onClick={() => onEdit(clarify ? 'ingredients' : undefined)}><Mark name="pencil" />{clarify ? 'Уточнить состав' : 'Уточнить'}</button>}
      {previous && <button type="button" className="record-button" onClick={onResume}>К уточнению</button>}
      {exit}
      {failed && <button type="button" className="record-button" data-primary="true" onClick={onRetry}>
        <Mark name="retry" />{job.result ? 'Повторить уточнение' : 'Повторить разбор'}</button>}
      {notFood && <button type="button" className="record-button" data-primary="true" onClick={() => onEdit('description')}>
        <Mark name="pencil" />Описать блюдо</button>}
    </footer>
    {trigger && <RecordDetails {...{job, outcome, trigger}} title={details} onClose={() => setTrigger(null)}
      onCancel={() => { setTrigger(null); onConfirm('cancel'); }} onPhotos={() => onEdit('photos')} />}
  </div>;
}
