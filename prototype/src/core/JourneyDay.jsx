import { useEffect, useLayoutEffect, useRef } from 'react';
import { DayFoodAssessment } from './FoodAssessment.jsx';
import { FoodJournalEntries, JournalCaptures } from './FoodJournal.jsx';
import { capturePhotos, formatCaptureTime } from './capture-session.js';
import { formatJourneyDay } from './journey-history.js';
import './journey-day.css';

export function JourneyDay({ day, days, todayKey, onSelectDay, onMealSelect, onRetry, onBack, backLabel = 'К пути', appLayout = false, returnPosition }) {
  const backButton = useRef(null);
  const scroll = useRef(null);
  const lastDay = useRef(day.dayKey);
  const position = returnPosition?.current;
  const saved = position?.dayKey === day.dayKey ? position : null;
  useLayoutEffect(() => {
    const area = scroll.current;
    const row = saved && area.querySelector(`[data-meal-id="${CSS.escape(saved.id)}"]`);
    const card = row && ((saved.previous && row.querySelector('.journal-previous-analysis')) || row.querySelector('.capture-notice'));
    const target = saved?.metric
      ? area.querySelector(`[data-source-metric="${CSS.escape(saved.metric)}"][data-source-meal="${CSS.escape(saved.id)}"]`)
        ?? area.querySelector(`[data-supply-metric="${CSS.escape(saved.metric)}"]`) ?? card
      : card;
    if (target) {
      area.scrollTop = saved.top;
      target.focus({ preventScroll: true });
      target.scrollIntoView({ block: 'nearest' });
    } else backButton.current?.focus({ preventScroll: true });
    if (returnPosition) returnPosition.current = null;
  }, []);
  useEffect(() => {
    if (lastDay.current !== day.dayKey) scroll.current.scrollTop = 0;
    lastDay.current = day.dayKey;
  }, [day.dayKey]);
  const openMeal = (id, {metric, previous} = {}) => {
    if (returnPosition) returnPosition.current = { dayKey: day.dayKey, id, metric, previous, top: scroll.current.scrollTop };
    onMealSelect(id, Boolean(metric || previous));
  };
  const orderedDays = [...days].sort((left, right) => right.dayKey.localeCompare(left.dayKey));
  const hasFailure = day.jobs.some(job => ['failed','notFood'].includes(job.status) && !job.result);
  // A revision keeps its existing meal visible. Only first analyses need an extra row.
  const pendingMeals = day.jobs.filter(job => ['processing', 'failed', 'notFood'].includes(job.status) && !job.result).map(job => ({
    id: job.id, imageKey: capturePhotos(job)[0]?.imageKey, emoji: '◌',
    name: job.status === 'notFood' ? 'Снимки · еду не удалось узнать' : `${job.dishName.trim() || 'Снимки еды'}${job.status === 'failed' ? ' · нужен повтор' : ''}`,
    time: formatCaptureTime(job.createdAt),
  }));
  return <section className={`journey-day food-journal-quiet${appLayout ? ' journey-day-journal' : ''}`} aria-label="История дня" data-history-day={day.dayKey}>
    <header className="journey-day-header">
      <button ref={backButton} type="button" className="journey-day-back" onClick={onBack}><span aria-hidden="true">←</span> {backLabel}</button>
      {appLayout ? <h1>История еды</h1> : <div><p>Записи по дороге</p><h1>{formatJourneyDay(day.dayKey)}</h1></div>}
    </header>
    {appLayout && orderedDays.length === 1 ? <time className="journey-single-date" dateTime={day.dayKey}>{formatJourneyDay(day.dayKey)}</time> : <label className="journey-day-picker">День истории
      <select value={day.dayKey} onChange={event => onSelectDay(event.target.value)}>{orderedDays.map(row => <option key={row.dayKey} value={row.dayKey}>{formatJourneyDay(row.dayKey)}{row.dayKey === todayKey ? ' · текущий день' : ''}</option>)}</select>
    </label>}
    <div ref={scroll} className="journey-day-scroll">
      {appLayout ? <>
        {day.jobs.length > 0
          ? <JournalCaptures day={{...day, onRetry}} jobs={[...day.jobs].reverse().sort((a, b) => b.createdAt - a.createdAt)}
              appLayout contextDay={day.dayKey} label="Еда за выбранный день" onOpen={openMeal}
              onPrevious={onMealSelect ? id => openMeal(id, {previous:true}) : undefined} />
          : <p className="journey-day-empty">За этот день пока нет записей еды.</p>}
        {day.meals.length > 0 && <DayFoodAssessment key={day.dayKey} meals={day.meals} binaryContributions historical sourceSummary
          initialMetric={saved?.metric} onOpenSource={onMealSelect ? (id, metric) => openMeal(id, {metric}) : undefined} />}
      </> : <>
      <DayFoodAssessment key={day.dayKey} meals={day.meals} binaryContributions historical />
      <section className="food-journal-entries journey-day-entries" aria-labelledby="journey-day-meals-title">
        <h2 id="journey-day-meals-title">Еда за этот день</h2>
        {day.meals.length ? <FoodJournalEntries meals={day.meals} onMealSelect={onMealSelect} label="Еда за выбранный день" /> : <p className="journey-day-empty">Готовых записей еды за этот день пока нет.</p>}
      </section>
      {!!pendingMeals.length && <section className="food-journal-entries journey-day-entries journey-day-pending" aria-labelledby="journey-day-pending-title">
        <h2 id="journey-day-pending-title">Без готового разбора</h2>
        <p>Снимки сохранены. Можно открыть запись и продолжить разбор.</p>
        <FoodJournalEntries meals={pendingMeals} onMealSelect={onMealSelect} label={hasFailure ? 'Записи без готового разбора за выбранный день' : 'Записи в обработке за выбранный день'} />
      </section>}
      </>}
    </div>
  </section>;
}
