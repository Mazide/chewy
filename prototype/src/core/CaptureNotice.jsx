import { useContext } from 'react';
import { StudyContentContext } from './StudyMedia.jsx';
import { CAPTURE_FAILURE_COPY, capturePhotos, formatCaptureTime, localDayKey } from './capture-session.js';
import { confirmedFoodSources } from './food-assessment.js';
import { CAMP_DAILY_OBJECTS } from './camp-daily-states.js';
import { CampStageDrawing } from './CampStageDrawing.jsx';
import { captureEntryTitle, samplePhoto } from './study-content.js';
import { moveCapturePhoto } from './capture-motion.js';
import './capture-notice.css';

export function PreviousAnalysisLink({ job, onOpen, showDish = false }) {
  const saved = capturePhotos(job, true)[0];
  const proposed = capturePhotos(job)[0];
  const sameDish = saved.imageKey === proposed.imageKey && job.result.name === captureEntryTitle(job, proposed.imageKey);
  return <button type="button" className="journal-previous-analysis" aria-label={`Открыть прежний разбор · ${job.result.name}`} onClick={() => onOpen(job.id)}>
    {sameDish && !showDish ? <span>Открыть прежний разбор</span> : <>
      <img src={samplePhoto(saved.imageKey).src} alt="" />
      <span><small>Прежний разбор</small><strong>{job.result.name}</strong></span>
    </>}
    <span aria-hidden="true">›</span>
  </button>;
}

export function captureNoticeTitle(job) {
  if (!job) return '';
  const ready = job.status === 'ready';
  const failed = job.status === 'failed';
  const notFood = job.status === 'notFood';
  const uncertain = ready && job.result?.assessment?.tone === 'unknown';
  return notFood ? 'Не удалось узнать еду' : uncertain ? 'Есть что уточнить' : failed ? job.result ? 'Уточнение ждёт повтора' : 'Разбор ждёт повтора' : ready ? 'Результат готов' : job.result ? 'Уточняем разбор' : 'Разбираем еду';
}

export function CaptureNotice({ job, onOpen, now = Date.now(), contextDay, campLink = false, journalEntry = false, separateAction = false }) {
  const content = useContext(StudyContentContext);
  if (!job) return null;
  const photos = capturePhotos(job, job.status === 'ready');
  const ready = job.status === 'ready';
  const failed = job.status === 'failed';
  const notFood = job.status === 'notFood';
  const viewed = journalEntry && ready && job.seen;
  const photoSet = content && (journalEntry || campLink) && photos.length > 1;
  const partial = ready && job.result?.assessment?.tone === 'unknown';
  const hasSources = partial && confirmedFoodSources(job.result.assessment).length > 0;
  const effect = job.campEffect;
  const changes = journalEntry && ready && effect ? CAMP_DAILY_OBJECTS.filter(({metric}) =>
    job.result?.assessment?.supplies?.[metric]?.[0] > 0 && effect.after[metric] > effect.before[metric]
  ) : [];
  const firstChange = changes[0];
  const changedStage = item => item.states[effect.after[item.metric]].toLocaleLowerCase('ru');
  const partialReadyTitle = hasSources ? 'Готов частичный разбор' : 'Готово · нужны детали';
  let title = viewed ? 'Разбор просмотрен' : captureNoticeTitle(job);
  if (journalEntry && partial) {
    const readTitle = hasSources ? 'Частичный разбор просмотрен' : 'Просмотрен · нужны детали';
    title = viewed ? readTitle : partialReadyTitle;
  }
  if (campLink || journalEntry) {
    if (failed) {
      const issue = CAPTURE_FAILURE_COPY[job.failure] ?? CAPTURE_FAILURE_COPY.error;
      const reason = issue.short ?? issue.title;
      title = campLink ? reason : `${reason} · ${job.result ? 'правки сохранены' : 'запись сохранена'}`;
    } else if (job.status === 'processing' && job.attempt > 1 && !job.result) title = 'Снова на разборе';
  }
  const dish = captureEntryTitle(job, photos[0].imageKey);
  const date = new Date(job.createdAt);
  const dayKey = job.dayKey ?? localDayKey(job.createdAt);
  const time = formatCaptureTime(job.createdAt);
  const dayLabel = new Date(`${dayKey}T00:00:00Z`).toLocaleDateString('ru-RU', { day:'numeric', month:'short', timeZone:'UTC' });
  const earlier = dayKey !== (contextDay ?? localDayKey(now));
  const stamp = earlier ? `${dayLabel} · ${time}` : time;
  const open = event => {
    const source = event.currentTarget.querySelector('.capture-notice-cover') ?? event.currentTarget.querySelector('.capture-notice-photo');
    const host = event.currentTarget.closest('.screen-study') ?? event.currentTarget.closest('.capture-workbench');
    moveCapturePhoto(source, () => onOpen(job), () => host?.querySelector('.capture-result-photo, .processing-photo-image'));
  };
  const status = failed || notFood ? 'failed' : ready ? 'ready' : 'processing';
  const campAction = ready ? 'Открыть' : failed ? 'К повтору ›' : notFood ? 'Уточнить ›' : 'Статус ›';
  const campTitle = partial ? partialReadyTitle : ready ? 'Разбор готов' : title;
  const accessibleTitle = campLink && ready ? partial ? `Открыть разбор, ${campTitle}` : 'Открыть разбор' : title;
  return <button type="button" className={`capture-notice capture-notice-${status}`} onClick={open}
    data-unseen={ready && !job.seen || undefined}
    data-viewed={viewed || undefined}
    aria-description={firstChange ? `Изменения в лагере. ${changes.map(item => item.name + ' — ' + changedStage(item)).join('. ')}.` : undefined}
    aria-label={`${accessibleTitle}, ${dish}, ${stamp}, ${photos.length} фото`}>
    <span className={`capture-notice-photo${photoSet ? ' capture-notice-set' : ''}`} data-capture-id={job.id} aria-hidden="true">
      {content ? <img className={photoSet ? 'capture-notice-cover' : undefined} src={samplePhoto(photos[0].imageKey).src} alt="" /> : <span>Фото</span>}
      {photoSet && <img className="capture-notice-second" src={samplePhoto(photos[1].imageKey).src} alt="" />}
    </span>
    <span className="capture-notice-copy">
      {campLink ? <small className="capture-notice-status" aria-live="polite">{campTitle}</small> : <small><time dateTime={date.toISOString()}>{stamp}</time> · {photos.length} фото</small>}
      <strong>{dish}</strong>
      {campLink && <span className="camp-record-meta"><time className="camp-recorded-time" dateTime={date.toISOString()}>{stamp}</time> · {photos.length} фото</span>}
      {!campLink && <span className="capture-notice-status">{title}</span>}
      {firstChange && <span className="journal-meal-change" data-changed-metric={firstChange.metric}>
        <CampStageDrawing board={firstChange.board} pose={firstChange.poses[effect.after[firstChange.metric]]} />
        <span>{firstChange.name} → {changedStage(firstChange)}</span>{changes.length > 1 && <small>ещё {changes.length - 1}</small>}
      </span>}
    </span>
    {!separateAction && <span className="capture-notice-state" aria-hidden="true">{campLink ? campAction : '›'}</span>}
  </button>;
}
