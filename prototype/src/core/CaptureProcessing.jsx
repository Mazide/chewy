import { useContext, useState } from 'react';
import { StudyContentContext } from './StudyMedia.jsx';
import { CAPTURE_FAILURE_COPY, capturePhotos, formatCaptureTime } from './capture-session.js';
import { captureEntryTitle, samplePhoto } from './study-content.js';
import { CapturePhotoStrip } from './CapturePhotoSet.jsx';
import { CaptureIcon } from './CaptureInstrument.jsx';
import { PreviousAnalysisLink } from './CaptureNotice.jsx';
import './capture-processing.css';

export { CAPTURE_FAILURE_COPY };

function InspectionTool({ theme }) {
  return <svg className={`processing-tool processing-tool-${theme}`} viewBox="0 0 84 84" fill="none" stroke="#665039" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
    {theme === 'computer' ? <>
      <path d="M12 29V13h17m26 0h17v16m0 26v17H55m-26 0H12V55" stroke="#38594b" strokeWidth="4" />
      <path className="processing-scan-line" d="M16 42h52" stroke="#dceebc" strokeWidth="3" />
      <path d="M37 42h10m-5-5v10" stroke="#38594b" />
    </> : theme === 'alchemy' ? <>
      <circle cx="38" cy="36" r="26" fill="#dccbe444" stroke="#84708d" />
      <circle cx="38" cy="36" r="22" stroke="#c0a575" />
      <path d="M24 23q7-6 14-6" stroke="#fff7df" strokeWidth="3" />
      <path d="m58 59 10 13-8 6-10-13Z" fill="#b89e75" />
      <path d="m65 9 3 7 7 3-7 3-3 7-3-7-7-3 7-3Z" fill="#f0d18c" />
    </> : <>
      <path d="m54 55 19 18q4 5-1 8l-5-1-18-19Z" fill="#b58b58" />
      <circle cx="35" cy="34" r="28" fill="#dce6cf44" stroke="#665039" strokeWidth="3" />
      <circle cx="35" cy="34" r="23" stroke="#b49a69" strokeWidth="4" />
      <path d="M20 23q4-6 12-7" stroke="#fff7df" strokeWidth="3" />
    </>}
  </svg>;
}



export function CaptureProcessing({ job, theme, onCamp, onRetry, onEdit, onPrevious, onCancel, onOpenPhotos, selectedPhoto, onSelectPhoto, appLayout = false, dayLabel, exitLabel = 'В лагерь' }) {
  const content = useContext(StudyContentContext);
  const photos = capturePhotos(job);
  const [localPhoto, setLocalPhoto] = useState(null);
  const selected = onSelectPhoto ? selectedPhoto : localPhoto;
  const photo = photos.find(item => item.id === selected) ?? photos[0];
  const index = photos.indexOf(photo);
  const updating = Boolean(job.result);
  const failure = job.status === 'failed' ? CAPTURE_FAILURE_COPY[job.failure] ?? CAPTURE_FAILURE_COPY.error : null;
  const notFood = job.status === 'notFood';
  const issue = notFood ? { title:'Не удалось узнать еду', text:'На этих снимках пока не получилось распознать еду. Добавь детали или замени фото.' } : failure;
  const timestamp = new Date(job.createdAt);
  const receipt = <p className="processing-receipt"><span aria-hidden="true">✓</span>{updating ? 'Правки сохранены' : photos.length > 1 ? 'Снимки сохранены' : 'Фото сохранено'}</p>;
  const preview = <>{content ? <img src={samplePhoto(photo.imageKey).src} alt="" /> : <span>Снимок</span>}{!issue && <InspectionTool theme={theme} />}</>;
  const photoLabel = `Отправленное фото ${index + 1} из ${photos.length}`;
  const picture = <figure className="processing-photo" aria-label={photoLabel}>
    {onOpenPhotos ? <button type="button" className="processing-photo-image processing-open-photo" aria-label={`Открыть отправленное фото ${index + 1} из ${photos.length}`} aria-haspopup="dialog" onClick={event => onOpenPhotos(event.currentTarget, photo.id)}>{preview}</button>
      : <div className="processing-photo-image">{preview}</div>}
  </figure>;
  const strip = photos.length > 1 && <CapturePhotoStrip photos={photos} selected={photo.id} onSelect={onSelectPhoto ?? setLocalPhoto} revealSelected />;
  const revisionFailure = appLayout && updating && !!failure;
  const issueTitle = revisionFailure && job.failure === 'error' ? 'Не получилось уточнить' : issue?.title;
  const status = <h3 className="processing-status" role={appLayout || issue ? undefined : 'status'} aria-live="polite">{!issue && <span className="processing-pulse" aria-hidden="true" />}{issueTitle ?? (updating ? 'Уточняем разбор' : appLayout && job.attempt > 1 ? 'Снова на разборе' : 'Разбираем еду')}</h3>;
  const clarification = appLayout && notFood;
  const explanation = clarification
    ? <p>{updating ? 'Прежний разбор и его вклад сохранены. Можно уточнить описание или снимки.' : 'Эта запись пока не дала запасов лагерю. Можно описать блюдо или показать его с другого ракурса.'}</p>
    : revisionFailure ? <p>{job.failure === 'offline' ? 'Отправь правки, когда появится связь.' : 'Можно отправить те же правки ещё раз.'}</p>
    : issue
    ? <><p className="processing-failure-copy">{issue.text}</p>{updating && <p className="processing-failure-copy">Прежний результат и его вклад остаются. Правки и новые снимки сохранены для {notFood ? 'уточнения' : 'повтора'}.</p>}</>
    : appLayout && <p>{updating ? 'Когда разбор будет готов, эта запись обновится.' : 'Готовый разбор появится в лагере и в дневнике «Сегодня».'}</p>;
  const cancel = onCancel && <button type="button" className="capture-record-action" onClick={onCancel}>{updating ? 'Отменить уточнение' : 'Отменить разбор'}</button>;
  return <>
    <section className={`capture-processing${issue ? ' capture-failed' : ''}`} aria-label={notFood ? 'Еда не распознана' : failure ? 'Ошибка разбора еды' : updating ? 'Повторный анализ еды' : 'Анализ отправленной еды'}>
      {appLayout ? <>
        <header className="processing-entry">{picture}<div>
          <small><time dateTime={timestamp.toISOString()}>{dayLabel && `${dayLabel} · `}{formatCaptureTime(job.createdAt)}</time> · {photos.length} фото</small>
          <strong>{captureEntryTitle(job, photos[0].imageKey)}</strong>{receipt}
        </div></header>
        {strip}
        <section className="processing-message">{status}{explanation}{clarification &&
          <div className="processing-clarify-actions">
            <button type="button" onClick={() => onEdit('description')}><CaptureIcon kind="notes" />Описать блюдо</button>
            <button type="button" onClick={() => onEdit('photos')}><CaptureIcon kind="gallery" />Изменить фото</button>
          </div>}</section>
        {updating && <PreviousAnalysisLink job={job} onOpen={onPrevious} showDish />}
      </> : <>
        {receipt}{issue && <>{status}{explanation}</>}{picture}{strip}{!issue && status}
      </>}
      <details className="processing-details"><summary>{appLayout ? 'Детали записи' : issue ? 'Сохранённые детали' : 'Что разбираем'}</summary>
        {appLayout ? <p>Порция · {['небольшая','обычная','большая'][job.portion] ?? 'обычная'}</p> : <><p>{photos.length === 1 ? 'Отправленный снимок' : `Отправленные снимки · ${photos.length}`}{job.notes?.trim() ? ' и твои уточнения.' : '.'}</p>{job.dishName?.trim() && <p>{job.dishName.trim()}</p>}</>}
        {job.notes?.trim() && <p className="processing-user-note">{job.notes.trim()}</p>}{updating && <p>В дневнике остаётся прежний результат.</p>}{!appLayout && !issue && <p>Готовый разбор появится здесь и в лагере.</p>}{appLayout && cancel}
      </details>
      {!appLayout && cancel}
    </section>
    <footer className={`processing-exit${issue && !clarification ? ' processing-failed-actions' : ''}`}>
      {!issue && !appLayout && <p>Можно закрыть приложение.<br />Результат будет в лагере.</p>}
      {notFood && !clarification && <button type="button" className="capture-primary" onClick={() => onEdit()}>Уточнить запись</button>}
      {failure && <button type="button" className="capture-primary" onClick={onRetry}>{appLayout ? updating ? 'Повторить уточнение' : 'Повторить разбор' : 'Повторить'}</button>}
      <div className="processing-exit-links">{updating && !appLayout && <button type="button" onClick={onPrevious}>Прежний результат</button>}<button type="button" className={issue || (updating && !appLayout) ? undefined : 'capture-primary'} onClick={onCamp}>{exitLabel}</button></div>
    </footer>
  </>;
}
