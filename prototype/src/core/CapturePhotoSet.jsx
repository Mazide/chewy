import { useContext, useEffect, useId, useLayoutEffect, useRef, useState } from 'react';
import { StudyContentContext } from './StudyMedia.jsx';
import { PHOTO_SAMPLES, samplePhoto } from './study-content.js';
import { BackChip, RecordPage } from './RecordPage.jsx';
import { CaptureIcon } from './CaptureInstrument.jsx';

export function CaptureGallery({ appLayout, page, photos, retakeId, onBack, onAdd, room = Infinity, addFailed = false, backLabel = 'Назад к камере' }) {
  const content = useContext(StudyContentContext);
  const [selection, setSelection] = useState([]);
  const back = useRef(null);
  const errorId = useId();
  const currentIndex = retakeId ? photos.findIndex(photo => photo.id === retakeId) : 0;
  const currentPhoto = photos[currentIndex];
  useEffect(() => { if (appLayout) back.current?.focus({ preventScroll: true }); }, [appLayout]);
  const toggle = index => setSelection(selected => {
    if (retakeId) return [index];
    if (selected.includes(index)) return selected.filter(item => item !== index);
    // The entry takes only as many photos as it has room for.
    return selected.length < room ? [...selected, index] : selected;
  });
  const commit = () => onAdd(selection.map(index => ({ ...PHOTO_SAMPLES[index], source: 'gallery' })));
  const title = retakeId ? 'Замена снимка' : appLayout ? 'Галерея' : 'Фото этой еды';
  const hint = retakeId ? 'Выбери один кадр' : !appLayout ? 'Можно выбрать несколько' : photos.length ? 'Ещё фото этого блюда' : 'Выбери фото одного блюда';
  if (appLayout) return <RecordPage {...page} className="gallery-page"
    tools={<BackChip buttonRef={back} label={backLabel} onBack={onBack} />}
    actions={<button type="button" className="record-button" data-primary="true" disabled={!selection.length}
      aria-describedby={addFailed ? errorId : undefined} onClick={commit}>
      {addFailed && selection.length ? `Добавить снова · ${selection.length} фото` : retakeId ? 'Заменить снимок' : `Добавить фото${selection.length ? ' · ' + selection.length : ''}`}
    </button>}>
    <section className="record-page record-paper">
      <h2>{hint}</h2>
      <div className="gallery-prints" role="group" aria-label="Снимки в галерее">
        {PHOTO_SAMPLES.map(({label, src}, index) => {
          const position = selection.indexOf(index);
          const slot = retakeId ? currentIndex + 1 : photos.length + position + 1;
          return <button type="button" key={label} aria-label={'Выбрать фото: ' + label} aria-pressed={position !== -1}
            disabled={!retakeId && position === -1 && selection.length >= room}
            aria-description={position === -1 ? undefined : `Фото ${slot} в записи${slot === 1 ? ' · обложка' : ''}`}
            onClick={() => toggle(index)}>
            <img src={src} alt="" />{label}{position !== -1 && <b aria-hidden="true">{slot}</b>}
          </button>;
        })}
      </div>
      {addFailed && <div id={errorId} className="capture-draft-save-error" role="alert"><strong>Не удалось добавить фото</strong>
        <span>{selection.length ? 'Выбор можно изменить.' : 'Выбери фото для записи.'}</span></div>}
    </section>
  </RecordPage>;
  return <div className="capture-gallery-screen">
    <header className="capture-top"><button ref={back} type="button" aria-label={backLabel} onClick={onBack}>{appLayout ? <CaptureIcon kind="back" /> : '←'}</button><div><h2>{title}</h2><small>{hint}</small></div></header>
    <div className="capture-gallery-grid" role="group" aria-label="Снимки в галерее">{PHOTO_SAMPLES.map(({ label, src }, index) => {
      const position = selection.indexOf(index);
      const slot = retakeId ? currentIndex + 1 : photos.length + position + 1;
      const cover = position !== -1 && slot === 1 && (retakeId ? photos.length > 1 : selection.length > 1);
      return <button type="button" key={label} aria-label={`Выбрать фото: ${label}`} aria-pressed={position !== -1} disabled={!retakeId && position === -1 && selection.length >= room}
        aria-description={appLayout && position !== -1 ? `Фото ${slot} в записи${cover ? ' · обложка' : ''}` : undefined} onClick={() => toggle(index)}>
        <span className={`capture-gallery-photo capture-gallery-photo-${index}`}>{content && <img src={src} alt="" />}</span>
        <span className="capture-gallery-caption">{label}</span>
        {appLayout && cover && <span className="gallery-cover-mark" aria-hidden="true">Обложка</span>}
        {(appLayout || position !== -1) && <strong aria-hidden="true">{position !== -1 ? appLayout && !retakeId ? slot : '✓' : ''}</strong>}
      </button>;
    })}</div>
    <footer className="capture-gallery-actions">
      {appLayout && currentPhoto && <div className="gallery-current-meal"><img src={samplePhoto(currentPhoto.imageKey).src} alt="" /><span>{retakeId ? `Заменяем фото ${currentIndex + 1} из ${photos.length}` : `В этой записи · ${photos.length} фото`}</span></div>}
      {addFailed && <div id={errorId} className="capture-draft-save-error" role="alert"><strong>Не удалось добавить фото</strong><span>{selection.length ? 'Выбор можно изменить.' : 'Выбери фото для записи.'}</span></div>}
      <button type="button" className="capture-primary" disabled={!selection.length} aria-describedby={addFailed ? errorId : undefined} onClick={commit}>{addFailed && selection.length ? `Добавить снова · ${selection.length} фото` : appLayout && retakeId ? 'Заменить снимок' : `Добавить фото${selection.length ? ' · ' + selection.length : ''}`}</button>
      {!appLayout && <p>Фото добавятся в ленту камеры.</p>}
    </footer>
  </div>;
}

export function Portions({ value, onChange }) {
  return <fieldset className="capture-portions"><legend>Порция</legend><div>{['Небольшая', 'Обычная', 'Большая'].map((label, index) => <button type="button" key={label} aria-pressed={value === index} onClick={() => onChange(index)}>{label}</button>)}</div></fieldset>;
}

export function CapturePhotoStrip({ photos, selected, onSelect, onAdd, revealSelected = false, pinnedAdd = false }) {
  const content = useContext(StudyContentContext);
  const strip = useRef(null);
  useLayoutEffect(() => {
    if (!revealSelected) return;
    const row = strip.current;
    const photo = row.querySelector('[aria-pressed="true"]');
    if (!photo) return;
    const frame = row.getBoundingClientRect(), item = photo.getBoundingClientRect();
    if (item.right > frame.right - 4) row.scrollLeft += item.right - frame.right + 4;
    else if (item.left < frame.left + 4) row.scrollLeft -= frame.left - item.left + 4;
  }, [selected, revealSelected]);
  const addButton = onAdd && <button type="button" className="capture-photo-add" onClick={onAdd}><span aria-hidden="true">+</span>Ещё фото</button>;
  const thumbnails = <div ref={strip} className="capture-photo-strip" role="group" aria-label="Снимки одного приёма пищи">
    {photos.map((photo, index) => <button type="button" key={photo.id} className="capture-photo-thumb" data-photo-id={photo.id} aria-label={`Фото ${index + 1}`} aria-pressed={selected === photo.id} onClick={() => onSelect(photo.id)}>
      {content ? <img src={samplePhoto(photo.imageKey).src} alt="" /> : <span>Фото</span>}<small>{index + 1}</small>
    </button>)}
    {!pinnedAdd && addButton}
  </div>;
  return pinnedAdd ? <div className="capture-review-album">{thumbnails}{addButton}</div> : thumbnails;
}

export function CaptureDetails({ notes, portion, onNotes, onPortion, onClose, appLayout = false, photos = [], returnLabel = 'Готово', opener }) {
  const sheet = useRef(null);
  const noteLabel = useId();
  useEffect(() => {
    const trigger = opener?.current ?? document.activeElement;
    sheet.current.querySelector('button').focus();
    return () => trigger?.focus?.({ preventScroll:true });
  }, []);
  const fields = <><label><span id={noteLabel}>Что осталось за кадром?</span><textarea aria-labelledby={noteLabel} maxLength={500} value={notes} onChange={event => onNotes(event.target.value)} placeholder={appLayout ? 'Например, соус отдельно' : 'Например: соус с йогуртом, внутри сыр'} /></label>
    <Portions value={portion} onChange={onPortion} /></>;
  return <div className="capture-sheet-overlay" onClick={event => { if (event.target === event.currentTarget) onClose(); }}>
    <section ref={sheet} className="capture-details-sheet" role="dialog" aria-modal="true" aria-labelledby="capture-details-title" onKeyDown={event => {
      if (event.key === 'Escape') { event.preventDefault(); onClose(); }
      if (event.key === 'Tab') {
        const items = [...sheet.current.querySelectorAll('button,textarea')];
        const first = items[0], last = items.at(-1);
        if (event.shiftKey && document.activeElement === first) { event.preventDefault(); last.focus(); }
        else if (!event.shiftKey && document.activeElement === last) { event.preventDefault(); first.focus(); }
      }
    }}>
      <header>
        {appLayout && photos.length > 0 && <img className="capture-details-meal-photo" src={samplePhoto(photos[0].imageKey).src} alt="" />}
        <div><h3 id="capture-details-title">{appLayout ? 'Детали блюда' : 'Детали еды'}</h3>
          {appLayout ? photos.length > 0 && <p>Для всей записи · {photos.length} фото</p> : <p>Можно добавить сейчас или позже.</p>}
        </div>
        <button type="button" aria-label="Закрыть детали" onClick={onClose}>×</button>
      </header>
      {appLayout ? <div className="capture-details-fields">{fields}</div> : fields}
      <button type="button" className="capture-primary" onClick={onClose}>{returnLabel}</button>
    </section>
  </div>;
}
