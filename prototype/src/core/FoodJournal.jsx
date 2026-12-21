import { TodayDialog } from './DayRecord.jsx';
import { useContext, useEffect, useLayoutEffect, useRef, useState } from 'react';
import { StudyContentContext } from './StudyMedia.jsx';
import { captureEntryTitle, samplePhoto } from './study-content.js';
import { EMPTY_PLATE, MEAL_PRESETS, scoreMeal } from '../data/game.js';
import { DayFoodAssessment, MiniSupplies } from './FoodAssessment.jsx';
import { dayAssessment } from './food-assessment.js';
import { CaptureNotice, PreviousAnalysisLink } from './CaptureNotice.jsx';
import { capturePhotos, localDayKey } from './capture-session.js';
import { formatJourneyDay } from './journey-history.js';
import { CaptureIcon } from './CaptureInstrument.jsx';
import { FirstDayCampGuide, FirstDayReminders } from './FirstDayJournal.jsx';
import { viewportFrame } from './sandbox-scene-layout.js';
import './food-journal.css';

const DEMO_MEALS = [
  { preset: 'oatmeal', name: 'Овсянка с ягодами', time: '08:40' },
  { preset: 'apple', name: 'Яблоко', time: '11:15' },
  { preset: 'chicken', name: 'Курица с гречкой', time: '13:20' },
  { preset: 'salad', name: 'Овощной салат', time: '16:10' },
  { preset: 'pizza', name: 'Пицца', time: '19:30' },
  { preset: 'apple', name: 'Яблоко', time: '21:10' },
];

const recordForms = { one:'запись', few:'записи', many:'записей', other:'записи' };
const recordPlural = new Intl.PluralRules('ru-RU');

function PreviousDayPreview({ date, jobs }) {
  return <><span className="journal-archive-covers" aria-hidden="true">
    {jobs.slice(-3).reverse().map(job => <img key={job.id} src={samplePhoto(capturePhotos(job, job.status === 'ready')[0].imageKey).src} alt="" />)}
  </span>
    <span className="journal-archive-info"><small>История еды</small><strong><time dateTime={date}>{formatJourneyDay(date).replace(/\s+г\.$/, '\u00a0г.')}</time></strong><span>{jobs.length} {recordForms[recordPlural.select(jobs.length)]}</span></span>
  </>;
}

function MealPicture({ meal }) {
  const content = useContext(StudyContentContext);
  return content && meal.imageKey ? <img src={samplePhoto(meal.imageKey).src} alt="" /> : meal.emoji;
}

export function FoodJournalEntries({ meals, onMealSelect, label = 'Еда сегодня' }) {
  return <ol aria-label={label}>{meals.map(meal => {
    const entry = <><span className="food-journal-photo" aria-hidden="true"><MealPicture meal={meal} /></span><time>{meal.time}</time><strong>{meal.name}</strong></>;
    return <li key={meal.id} data-meal-id={meal.id}>{onMealSelect ? <button type="button" className="food-journal-entry" onClick={() => onMealSelect(meal.id)}>{entry}</button> : <div className="food-journal-entry">{entry}</div>}</li>;
  })}</ol>;
}

export const JOURNAL_DAYS = {
  empty: { label: 'Утро · пока пусто', indices: [] },
  first: { label: 'Первая еда', indices: [0] },
  day: { label: 'Несколько приёмов', indices: [0, 2, 4] },
  busy: { label: 'Много записей', indices: [0, 1, 2, 3, 4, 5] },
};

function makeDay(key) {
  let plate = { ...EMPTY_PLATE };
  const meals = JOURNAL_DAYS[key].indices.map((index, position) => {
    const meal = DEMO_MEALS[index];
    const preset = MEAL_PRESETS.find((item) => item.id === meal.preset);
    plate = scoreMeal(plate, preset, 1, position).plateAfter;
    return { ...meal, id: index, emoji: preset.emoji };
  });
  return { plate, meals };
}

export function JournalCaptures({ jobs, day, label, onOpen, onPrevious, appLayout, contextDay }) {
  const [failedRetry, setFailedRetry] = useState(null);
  const repeat = (job, button) => {
    const card = button.closest('li').querySelector('.capture-notice');
    if (day.onRetry(job.id)) {
      setFailedRetry(null);
      card.focus({ preventScroll: true });
    } else setFailedRetry(job.id);
  };
  return <ol className="journal-captures" aria-label={label}>{jobs.map(job =>
    <li key={job.id} data-meal-id={job.id} className="journal-capture">
      <CaptureNotice job={job} now={day.now} contextDay={contextDay} journalEntry={appLayout} onOpen={() => onOpen(job.id)} />
      {onPrevious && job.result && job.status !== 'ready' && <PreviousAnalysisLink job={job} onOpen={onPrevious} />}
      {job.status === 'failed' && day.onRetry && <button type="button" className="journal-retry" onClick={event => repeat(job, event.currentTarget)}>{appLayout && job.result ? 'Повторить уточнение' : 'Повторить разбор'}</button>}
      {failedRetry === job.id && job.status === 'failed' && <p role="alert">Не удалось сохранить повторную попытку. Попробуй ещё раз.</p>}
    </li>
  )}</ol>;
}

function JournalPage({ activity, source, device, day, onClose, onMealSelect, onAddFood, binaryContributions, appLayout }) {
  const content = useContext(StudyContentContext);
  const dialog = useRef(null);
  const scrollArea = useRef(null);
  const [restore] = useState(() => day.returnPosition?.current);
  const closeButton = useRef(null);
  const historyLink = useRef(null);
  const [unreadOffscreen, setUnreadOffscreen] = useState(false);
  const animation = useRef(null);
  const closing = useRef(false);
  const originTransform = useRef('none');
  const duration = window.matchMedia('(prefers-reduced-motion: reduce)').matches ? 0 : 420;
  const today = new Date(day.now ?? Date.now());
  const linked = restore?.id && day.findCapture?.(restore.id);
  const earlier = [...(day.earlier ?? [])];
  if (linked && (linked.dayKey ?? localDayKey(linked.createdAt)) !== localDayKey(today.getTime()) && !earlier.some(job => job.id === linked.id)) {
    earlier.push(linked);
    earlier.sort((first, second) => second.createdAt - first.createdAt);
  }
  const emptyToday = appLayout && (earlier.length > 0 || !!day.previousDay);
  const firstEntry = appLayout && onAddFood && !emptyToday && !day.current?.length && !day.meals.length
    && !(day.current === undefined && activity);
  const historyPreview = emptyToday && !day.current?.length && !day.meals.length && !earlier.length && !!day.previousDayJobs?.length;
  const unreadIds = appLayout ? [...(day.current ?? []), ...earlier].filter(job => job.status === 'ready' && !job.seen).map(job => job.id).join(',') : '';
  useEffect(() => {
    if (!unreadIds) { setUnreadOffscreen(false); return; }
    const area = scrollArea.current;
    const visible = new Set();
    const observer = new IntersectionObserver(changes => {
      for (const { target, intersectionRatio } of changes) {
        if (intersectionRatio >= 0.5) visible.add(target);
        else visible.delete(target);
      }
      setUnreadOffscreen(visible.size === 0);
    }, { root:area, threshold:0.5 });
    area.querySelectorAll('.journal-capture [data-unseen="true"]').forEach(card => observer.observe(card));
    return () => observer.disconnect();
  }, [unreadIds]);
  const findUnread = () => {
    const card = scrollArea.current.querySelector('.journal-capture [data-unseen="true"]');
    if (!card) return;
    card.scrollIntoView({ block:'center' });
    card.focus({ preventScroll:true });
  };
  const openSource = (id, metric) => {
    day.returnPosition.current = { id, metric, top: scrollArea.current.scrollTop };
    day.onSource(id);
  };
  const totals = day.meals.length > 0 && <DayFoodAssessment meals={day.meals} binaryContributions={binaryContributions} sourceSummary={appLayout && binaryContributions}
    initialMetric={restore?.metric} onOpenSource={appLayout && day.onSource ? openSource : undefined} />;
  const openMeal = id => {
    if (day.returnPosition) day.returnPosition.current = { id, top: scrollArea.current.scrollTop };
    day.onMealSelect(id);
  };
  const openPrevious = appLayout && day.onSource && (id => {
    day.returnPosition.current = { id, previous: true, top: scrollArea.current.scrollTop };
    day.onSource(id);
  });
  const openHistory = () => {
    day.returnPosition.current = { historyKey: day.previousDay, top: scrollArea.current.scrollTop };
    day.onHistory(day.previousDay);
  };

  useLayoutEffect(() => {
    const element = dialog.current;
    const from = source.current.getBoundingClientRect();
    const phone = source.current.closest('.sandbox-phone').getBoundingClientRect();
    const scale = phone.width / device.width;
    const inset = appLayout ? 8 : 12;
    const width = Math.min(phone.width, window.innerWidth) - 2 * inset;
    const height = Math.min(phone.height - (device.safeTop + device.safeBottom) * scale, window.innerHeight) - 2 * inset;
    const left = Math.max(inset, Math.min(phone.left + inset, window.innerWidth - width - inset));
    const top = Math.max(inset, Math.min(phone.top + device.safeTop * scale + inset, window.innerHeight - height - inset));
    Object.assign(element.style, { left: `${left}px`, top: `${top}px`, width: `${width}px`, height: `${height}px` });
    element.showModal();
    const to = element.getBoundingClientRect();
    originTransform.current = `translate(${from.left - to.left}px, ${from.top - to.top}px) scale(${from.width / to.width}, ${from.height / to.height})`;
    const row = restore?.id && element.querySelector(`[data-meal-id="${CSS.escape(restore.id)}"]`);
    let card = row ? (restore.previous && row.querySelector('.journal-previous-analysis')) || row.querySelector('.capture-notice') : restore?.historyKey ? historyLink.current : null;
    if (restore?.metric) card = element.querySelector(`[data-source-metric="${CSS.escape(restore.metric)}"][data-source-meal="${CSS.escape(restore.id)}"]`)
      ?? element.querySelector(`[data-supply-metric="${CSS.escape(restore.metric)}"]`) ?? card;
    if (card) {
      scrollArea.current.scrollTop = restore.top;
      card.focus({ preventScroll: true });
      card.scrollIntoView({ block: 'nearest' });
    } else {
      animation.current = element.animate([
        { transform: originTransform.current }, { transform: 'none' },
      ], { duration, easing: 'cubic-bezier(.2,.75,.25,1)' });
      closeButton.current.focus({ preventScroll: true });
    }
    if (day.returnPosition) day.returnPosition.current = null;
    const originalOverflow = document.body.style.overflow;
    document.body.style.overflow = 'hidden';
    return () => {
      animation.current?.cancel();
      element.close();
      document.body.style.overflow = originalOverflow;
    };
  }, [appLayout, device, duration, source, restore, day.returnPosition]);

  const close = (afterClose) => {
    if (closing.current) return;
    closing.current = true;
    const currentTransform = getComputedStyle(dialog.current).transform;
    animation.current?.cancel();
    animation.current = dialog.current.animate([
      { transform: currentTransform }, { transform: originTransform.current },
    ], { duration: duration ? 300 : 0, easing: 'cubic-bezier(.4,0,.65,1)', fill: 'forwards' });
    animation.current.finished.then(() => { onClose(); if (typeof afterClose === 'function') afterClose(); }).catch(() => {});
  };
  const addButton = onAddFood && <button type="button" onClick={() => close(onAddFood)}>
    {appLayout && !firstEntry && <CaptureIcon kind="camera" />}Добавить еду
  </button>;

  return <dialog ref={dialog} className={`food-journal-page food-journal-quiet${content ? ' food-journal-paper' : ''}`} aria-labelledby="food-journal-title" onKeyDown={(event) => event.stopPropagation()} onCancel={(event) => { event.preventDefault(); close(); }} onClick={(event) => {
    if (event.target !== event.currentTarget) return;
    const rect = event.currentTarget.getBoundingClientRect();
    if (event.clientX < rect.left || event.clientX > rect.right || event.clientY < rect.top || event.clientY > rect.bottom) close();
  }}>
    <header className="food-journal-page-heading"><div><h2 id="food-journal-title">Сегодня</h2>
      {appLayout && <time dateTime={localDayKey(today.getTime())}>{today.toLocaleDateString('ru-RU', { weekday: 'long', day: 'numeric', month: 'long' })}</time>}
    </div><button ref={closeButton} type="button" onClick={close} aria-label="Свернуть дневник">×</button></header>
    <div ref={scrollArea} className="food-journal-scroll">
      {day.current === undefined && activity && <div className="food-journal-activity sandbox-capture-activity">{activity}</div>}
      {day.current?.length ? <JournalCaptures jobs={day.current} day={day} label="Еда сегодня" onOpen={openMeal} onPrevious={openPrevious} appLayout={appLayout} />
        : day.meals.length ? <div className="food-journal-entries"><FoodJournalEntries meals={day.meals} onMealSelect={onMealSelect ? id => close(() => onMealSelect(id)) : undefined} /></div>
        : <div className={`food-journal-empty${emptyToday ? ' food-journal-empty-with-history' : firstEntry ? ' journal-first-entry' : ''}`}>
          {firstEntry ? <span className="journal-blank-photo" aria-hidden="true"><CaptureIcon kind="camera" /></span> : <CaptureIcon kind="camera" />}
          <h3>{emptyToday ? 'Сегодня пока без записей' : 'Пока нет записей'}</h3>
          {!emptyToday && <p>{firstEntry ? 'Здесь появятся фото и разбор твоего первого блюда.' : 'Добавь фото блюда, и здесь появится его разбор.'}</p>}
          {firstEntry && <div className="food-journal-actions">{addButton}</div>}
        </div>}
      {appLayout && totals}
      {earlier.length > 0 && <section className="journal-earlier"><h3>{appLayout ? 'За прошлые дни' : 'Разборы за другие дни'}</h3><JournalCaptures jobs={earlier} day={day} label="Разборы за другие дни" onOpen={openMeal} onPrevious={openPrevious} appLayout={appLayout} /></section>}
      {!appLayout && totals}
      {day.firstDayGuide && <FirstDayCampGuide />}
      {day.firstDayGuide && day.canOfferReminders && <FirstDayReminders value={day.reminders} onChange={day.onRemindersChange} />}
      {day.previousDay && <button type="button" ref={historyLink} className={`journal-history-link${historyPreview ? ' journal-history-preview' : ''}`} onClick={openHistory}>
        {historyPreview ? <PreviousDayPreview date={day.previousDay} jobs={day.previousDayJobs} /> : <><CaptureIcon kind="notes" /><span><strong>История еды</strong><small>{formatJourneyDay(day.previousDay)}</small></span></>}
        <span aria-hidden="true">›</span>
      </button>}
    </div>
    {onAddFood && !firstEntry && <footer className="food-journal-actions">
      {unreadIds && unreadOffscreen && <button type="button" className="journal-find-unread" onClick={findUnread}>К новому разбору</button>}
      {addButton}
    </footer>}
  </dialog>;
}

export function FoodJournal({ activity, activityLabel, appLayout = false, frame, device, dayKey, dayData, binaryContributions = false, editing, selected, movableProps, onSelect, open, onOpen, onClose, onAddFood }) {
  const source = useRef(null);
  const wasOpen = useRef(open);
  useEffect(() => {
    if (wasOpen.current && !open) source.current?.focus({ preventScroll:true });
    wasOpen.current = open;
  }, [open]);
  const day = dayData ?? makeDay(dayKey);
  const assessment = dayAssessment(day.meals);
  const waiting = appLayout && day.unreadCount > 0 ? day.current?.filter(job => job.status === 'processing') ?? [] : [];
  const pending = waiting[0];
  const photos = pending && capturePhotos(pending);
  const unreadBadge = day.unreadCount > 1 && <b>{day.unreadCount > 99 ? '99+' : day.unreadCount}</b>;
  let label = activityLabel || (appLayout ? 'Дневник еды' : assessment.short);
  let description = appLayout && activityLabel ? `${activityLabel} · ${day.unreadCount}` : undefined;
  if (pending) {
    label = waiting.length > 1 ? `На разборе · ${waiting.length}` : pending.result ? 'На уточнении' : `${photos.length} фото на разборе`;
    description = `${captureEntryTitle(pending, photos[0].imageKey)}, ${label}. Готовых разборов · ${day.unreadCount}`;
  }
  const book = pending || unreadBadge ? <span className={`food-journal-book${photos?.length > 1 ? ' food-journal-photo-pair' : ''}`} aria-hidden="true">
    {pending ? photos.slice(0,2).map((photo, index) => <img key={photo.id} className="food-journal-waiting-photo"
      data-capture-id={index === 0 ? pending.id : undefined} src={samplePhoto(photo.imageKey).src} alt="" />) : <CaptureIcon kind="notes" />}{unreadBadge}
  </span> : <CaptureIcon kind="notes" />;
  const openBook = () => {
    if (editing) { onSelect(); return; }
    if (pending && day.returnPosition) day.returnPosition.current = { id:pending.id, top:0 };
    onOpen();
  };
  return <>
    <button ref={source} type="button" className={`food-journal-summary${selected ? ' sandbox-layer-selected' : ''}`} style={{ ...viewportFrame(frame, device), visibility: open ? 'hidden' : undefined }} {...movableProps} onClick={openBook} data-has-activity={activityLabel || pending || (appLayout && activity) ? 'true' : undefined} aria-label={editing ? 'Переместить дневник еды' : 'Открыть дневник еды за сегодня'} aria-description={description} aria-haspopup={editing ? undefined : 'dialog'}>
      {appLayout ? book : <MiniSupplies meals={day.meals} binaryContributions={binaryContributions} />}
      <span className="food-journal-summary-copy"><strong>Сегодня</strong><small className="food-journal-summary-verdict">{label}</small></span>
      <span className="food-journal-fold" aria-hidden="true" />
    </button>
    {open && (appLayout ? <TodayDialog {...{day, device, onClose, onAddFood}} /> : <><div className="food-journal-shade" aria-hidden="true" /><JournalPage activity={activity} source={source} device={device} day={day} binaryContributions={binaryContributions} appLayout={appLayout} onClose={onClose} onMealSelect={dayData?.onMealSelect} onAddFood={onAddFood} /></>)}
  </>;
}
