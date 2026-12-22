import { useEffect, useId, useRef, useState } from 'react';
import { dailyCampStages } from './camp-daily-states.js';
import { stageUrl } from './chewy-style';
import { dayAssessment, nutritionSupplies } from './food-assessment.js';
import { capturePhotos, localDayKey } from './capture-session.js';
import { CaptureNotice, PreviousAnalysisLink } from './CaptureNotice.jsx';
import { FirstDayCampGuide, FirstDayReminders } from './FirstDayJournal.jsx';
import { formatJourneyDay } from './journey-history.js';
import { Mark, RecordPage, useRecordObjects } from './RecordPage.jsx';
import { usePhoneDialog } from './usePhoneDialog.js';
import './day-record.css';

const dateOf = key => new Date(key + 'T00:00:00Z');
const shortDate = key => dateOf(key).toLocaleDateString('ru-RU', { day:'numeric', month:'short', timeZone:'UTC' });
const emptyPiece = 'Пока без подтверждённого вклада.';

function DayPieces({ meals, objects, metric, onSelect }) {
  const [expanded, setExpanded] = useState(false);
  const detail = useId();
  const stages = dailyCampStages(meals);
  const { values } = nutritionSupplies(meals);
  const verdict = dayAssessment(meals);
  const selected = objects.find(item => item.metric === metric);
  const vegetables = objects.find(item => item.metric === 'plants');
  return <>
    <div className="day-grass" role="group" aria-label="Запасы за день">
      {objects.map(item => {
        const { metric:key, name, mapping } = item;
        const { sources, fill } = values[key];
        const summary = sources.slice(0, 2).join(', ') + (sources.length > 2 ? ' и ещё ' + (sources.length - 2) : '');
        return <button type="button" key={key} aria-label={mapping[0].toLocaleUpperCase('ru') + mapping.slice(1)}
          aria-description={name + ' · ' + item.stages[stages[key]][1] + '. ' + (summary || emptyPiece)}
          data-supply-metric={key} data-confirmed={fill > 0} aria-expanded={key === metric} aria-controls={detail}
          onClick={() => onSelect(key === metric ? null : key)}>
          <img src={stageUrl(item, stages[key])} alt="" />
        </button>;
      })}
    </div>
    <div id={detail} className="day-detail" hidden={!selected} aria-live="polite">
      {selected && <>
        <strong>{selected.name} · {selected.mapping}</strong>
        <span>{selected.stages[stages[metric]][1]}</span>
        {values[metric].sources.length ? <div className="record-tags">{values[metric].sources.map(source =>
          <span className="record-tag" key={source}>{source}</span>)}</div> : <p>{emptyPiece}</p>}
      </>}
    </div>
    <div>
      <button type="button" className="day-verdict" aria-expanded={expanded} onClick={() => setExpanded(!expanded)}>
        {verdict.key === 'vegetables' ? <img src={stageUrl(vegetables, 2)} alt="" /> :
          <Mark name={{ varied:'star', unclear:'question', building:'notes' }[verdict.key]} />}
        {verdict.short}
      </button>
      {expanded && <p className="day-reason">{verdict.reason}</p>}
    </div>
  </>;
}

function DayEntries({ jobs, label, day, dayKey, open, metric, objects }) {
  const [failedRetry, setFailedRetry] = useState(null);
  const repeat = (job, button) => {
    const row = button.closest('li').querySelector('.entry-note');
    if (day.onRetry(job.id)) {
      setFailedRetry(null);
      row.focus({ preventScroll:true });
    } else setFailedRetry(job.id);
  };
  return <ol className="day-entries" aria-label={label}>{jobs.map(job => {
    const meal = job.result && { ...job.result, imageKey:capturePhotos(job, true)[0].imageKey };
    const faded = metric && !(meal && nutritionSupplies([meal]).values[metric].fill);
    return <li key={job.id} data-meal-id={job.id} data-muted={faded || undefined}>
      <CaptureNotice job={job} contextDay={dayKey} journalEntry objects={objects} onOpen={() => open(job.id)} />
      {job.result && job.status !== 'ready' && <PreviousAnalysisLink job={job} onOpen={id => open(id, true)} />}
      {job.status === 'failed' && <button type="button" className="record-button" onClick={event => repeat(job, event.currentTarget)}>
        <Mark name="retry" />{job.result ? 'Повторить уточнение' : 'Повторить разбор'}</button>}
      {failedRetry === job.id && job.status === 'failed' && <p role="alert">Не удалось сохранить повторную попытку. Попробуй ещё раз.</p>}
    </li>;
  })}</ol>;
}

export function DayRecord({ day, inventory, landscape, onBack, backLabel, onAddFood, days, onSelectDay, todayKey }) {
  const history = !!days;
  const dayKey = history ? day.dayKey : localDayKey(day.now);
  const objects = useRecordObjects(inventory);
  const scroll = useRef(null);
  const back = useRef(null);
  const [restore] = useState(() => day.returnPosition.current);
  const [metric, setMetric] = useState(restore?.metric);
  const [unreadOffscreen, setUnreadOffscreen] = useState(false);
  const jobs = history ? [...day.jobs].reverse().sort((a, b) => b.createdAt - a.createdAt) : day.current;
  const earlier = [...(day.earlier ?? [])];
  const linked = restore?.id && day.findCapture?.(restore.id);
  if (linked && (linked.dayKey ?? localDayKey(linked.createdAt)) !== dayKey && !earlier.some(job => job.id === linked.id)) {
    earlier.push(linked);
    earlier.sort((a, b) => b.createdAt - a.createdAt);
  }
  const past = day.history ?? [];
  const unread = !history && [...jobs, ...earlier].filter(job => job.status === 'ready' && !job.seen).map(job => job.id).join(',');
  useEffect(() => {
    if (!unread) return;
    const area = scroll.current;
    const visible = new Set();
    const observer = new IntersectionObserver(changes => {
      for (const { target, intersectionRatio } of changes) {
        if (intersectionRatio >= .5) visible.add(target);
        else visible.delete(target);
      }
      setUnreadOffscreen(!visible.size);
    }, { root:area, threshold:.5 });
    area.querySelectorAll('[data-unseen]').forEach(card => observer.observe(card));
    return () => observer.disconnect();
  }, [unread]);
  useEffect(() => {
    const area = scroll.current;
    const row = restore?.id && area.querySelector(`[data-meal-id="${CSS.escape(restore.id)}"]`);
    const chip = restore?.historyKey && area.querySelector(`[data-date="${restore.historyKey}"]`);
    const target = (restore?.previous && row?.querySelector('.journal-previous-analysis')) || row?.querySelector('.entry-note') || chip;
    area.scrollTop = restore?.top ?? 0;
    (target || back.current).focus({ preventScroll:true });
    target?.scrollIntoView({ block:'nearest' });
    day.returnPosition.current = null;
  }, []);
  const open = (id, previous = false) => {
    day.returnPosition.current = { id, previous, metric, top:scroll.current.scrollTop };
    if (history) day.onMealSelect(id, previous);
    else if (previous) day.onSource(id);
    else day.onMealSelect(id);
  };
  const actions = onAddFood && <>
    {unread && unreadOffscreen && <button type="button" className="record-button" onClick={() => {
      const target = scroll.current.querySelector('[data-unseen]');
      target?.scrollIntoView({ block:'center' });
      target?.focus({ preventScroll:true });
    }}>К новому разбору</button>}
    <button type="button" className="record-button" data-primary="true" onClick={onAddFood}><Mark name="camera" />Добавить еду</button>
  </>;
  return <RecordPage {...{inventory, landscape, actions}} className="day-record">
    <section ref={scroll} className="record-page record-paper" aria-label={history ? 'История дня' : 'Дневник еды'} data-history-day={history ? dayKey : undefined}>
      <header className="day-title">
        <div><h2>{history ? 'История еды' : 'Сегодня'}</h2>
          {history && days.length > 1 ? <select aria-label="День истории" value={dayKey} onChange={event => onSelectDay(event.target.value)}>
            {days.map(row => <option key={row.dayKey} value={row.dayKey}>{formatJourneyDay(row.dayKey)}{row.dayKey === todayKey ? ' · текущий день' : ''}</option>)}
          </select> : <time dateTime={dayKey}>{history ? formatJourneyDay(dayKey) :
            dateOf(dayKey).toLocaleDateString('ru-RU', { weekday:'long', day:'numeric', month:'long', timeZone:'UTC' })}</time>}
        </div>
        <button ref={back} type="button" className="record-button record-chip" aria-label={backLabel} onClick={onBack}>
          <Mark name={history ? 'back' : 'close'} />
        </button>
      </header>
      {!!day.meals.length && <DayPieces meals={day.meals} {...{objects, metric}} onSelect={setMetric} />}
      {jobs.length ? <DayEntries {...{jobs, day, dayKey, open, objects, metric}} label={history ? 'Еда за выбранный день' : 'Еда сегодня'} /> :
        <div className="day-empty">
          <span className="record-print"><Mark name="camera" /></span>
          <h3>{history ? 'За этот день пока нет записей еды.' : past.length || earlier.length ? 'Сегодня пока без записей' : 'Пока нет записей'}</h3>
          {!history && <p>{past.length || earlier.length ? 'Добавь фото блюда, и здесь появится его разбор.' : 'Здесь появятся фото и разбор твоего первого блюда.'}</p>}
        </div>}
      {!!earlier.length && <><h3>За прошлые дни</h3><DayEntries {...{day, dayKey, open, objects}} jobs={earlier} label="Разборы за другие дни" /></>}
      {day.firstDayGuide && <FirstDayCampGuide pieces={objects} />}
      {day.firstDayGuide && day.canOfferReminders && <FirstDayReminders value={day.reminders} onChange={day.onRemindersChange} />}
      {!!past.length && <><h3>История еды</h3><div className="day-history">
        {past.map(({dayKey:key}) => <button key={key} type="button" className="record-button" data-date={key}
          aria-label={'История еды · ' + formatJourneyDay(key)} onClick={() => {
            day.returnPosition.current = { historyKey:key, metric, top:scroll.current.scrollTop };
            day.onHistory(key);
          }}><time dateTime={key}>{shortDate(key)}</time></button>)}
      </div></>}
    </section>
  </RecordPage>;
}

export function TodayDialog({ day, onClose, onAddFood, device }) {
  const dialog = usePhoneDialog();
  return <dialog ref={dialog} className="today-dialog" aria-label="Сегодня"
    style={{ '--study-safe-top':device.safeTop + 'px', '--study-safe-bottom':device.safeBottom + 'px' }}
    onCancel={event => { event.preventDefault(); onClose(); }} onKeyDown={event => event.stopPropagation()}>
    <DayRecord day={day} {...day.page} onBack={onClose} backLabel="Свернуть дневник" onAddFood={onAddFood} />
  </dialog>;
}
