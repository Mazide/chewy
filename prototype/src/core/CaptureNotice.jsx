import { Mark } from './RecordPage.jsx';
import { stageUrl } from './chewy-style';
import { recordOutcome } from './meal-record.js';
import { useContext } from 'react';
import { StudyContentContext } from './StudyMedia.jsx';
import { CAPTURE_FAILURE_COPY, capturePhotos, captureReading, formatCaptureTime, localDayKey } from './capture-session.js';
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
  const uncertain = ready && captureReading(job)?.needsCorrection;
  return notFood ? 'Не удалось узнать еду' : uncertain ? 'Есть что уточнить' : failed ? job.result ? 'Уточнение ждёт повтора' : 'Разбор ждёт повтора' : ready ? 'Результат готов' : job.result ? 'Уточняем разбор' : 'Разбираем еду';
}

export function CaptureNotice({ job, onOpen, now = Date.now(), contextDay, campLink = false, journalEntry = false, objects = [] }) {
  const content = useContext(StudyContentContext);
  if (!job) return null;
  const photos = capturePhotos(job, job.status === 'ready');
  const ready = job.status === 'ready';
  const failed = job.status === 'failed';
  const notFood = job.status === 'notFood';
  const viewed = journalEntry && ready && job.seen;
  const reading = ready && captureReading(job);
  const partial = reading?.needsCorrection;
  const hasSources = reading?.headline === 'partial';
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
    moveCapturePhoto(source, () => onOpen(job), () => host?.querySelector('.record-print, .capture-result-photo, .processing-photo-image'));
  };
  const status = failed || notFood ? 'failed' : ready ? 'ready' : 'processing';
  const campTitle = partial ? partialReadyTitle : ready ? 'Разбор готов' : title;
  if (campLink || journalEntry) {
    const pieces = journalEntry && ready
      ? recordOutcome({ ...job.result, imageKey:photos[0].imageKey }, job.campEffect, objects).pieces : [];
    const mark = notFood || reading?.headline === 'needsDetails' ? 'question' : failed ? job.failure === 'offline' ? 'offline' : 'retry'
      : ready ? viewed ? 'check' : 'star' : 'lens';
    // The words the drawings stand for. The arrow is only for an object this meal moved on.
    const changes = pieces.map(({ name, stages, from, to }) => from === to ? name : name + ' → ' + stages[to][1].toLocaleLowerCase('ru'));
    const label = campLink ? [ready ? 'Открыть разбор' : title, dish, stamp, photos.length + ' фото', ready && campTitle]
      : [stamp + ' · ' + photos.length + ' фото', dish, ready && !partial && !viewed ? campTitle : title, ...changes];
    return <button type="button" className="entry-note" data-status={mark} onClick={open}
      data-unseen={ready && !job.seen || undefined} data-viewed={viewed || undefined} aria-label={label.filter(Boolean).join(', ')}>
      <span className="entry-print" data-capture-id={job.id} aria-hidden="true">
        {photos.length > 1 && <img src={samplePhoto(photos[1].imageKey).src} alt="" />}
        <img className="capture-notice-cover" src={samplePhoto(photos[0].imageKey).src} alt="" />
        {photos.length > 1 && <b>{photos.length}</b>}
      </span>
      <span className="entry-copy"><strong>{dish}</strong>
        {campLink ? <small aria-live="polite">{campTitle}</small> : <span className="entry-stamp">
          <time dateTime={date.toISOString()}>{stamp}</time>
          {pieces.map(item => <img key={item.metric} data-piece={item.metric} src={stageUrl(item, item.to)} alt="" />)}
          {hasSources && <Mark name="question" />}
        </span>}
      </span>
      <Mark name={mark} />
    </button>;
  }
  return <button type="button" className={`capture-notice capture-notice-${status}`} onClick={open}
    data-unseen={ready && !job.seen || undefined} aria-label={`${title}, ${dish}, ${stamp}, ${photos.length} фото`}>
    <span className="capture-notice-photo" data-capture-id={job.id} aria-hidden="true">
      {content ? <img src={samplePhoto(photos[0].imageKey).src} alt="" /> : <span>Фото</span>}
    </span>
    <span className="capture-notice-copy">
      <small><time dateTime={date.toISOString()}>{stamp}</time> · {photos.length} фото</small>
      <strong>{dish}</strong>
      <span className="capture-notice-status">{title}</span>
    </span>
    <span className="capture-notice-state" aria-hidden="true">›</span>
  </button>;
}
