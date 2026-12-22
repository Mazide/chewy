import { useRef } from 'react';
import { usePhoneDialog } from './usePhoneDialog.js';
import { Mark } from './RecordPage.jsx';
import { PhotoThumbs } from './CapturePages.jsx';
import { samplePhoto } from './study-content.js';

export function SavedMealAlbum({ dish, photos, selected, onSelect, onClose, returnFocus, contextLabel, closeLabel = 'К разбору' }) {
  const dialog = usePhoneDialog(returnFocus);
  const touch = useRef(null);
  const index = Math.max(0, photos.findIndex(photo => photo.id === selected));
  const step = delta => {
    const next = Math.max(0, Math.min(photos.length - 1, index + delta));
    if (next !== index) onSelect(photos[next].id);
  };
  const onKey = event => {
    if (event.key !== 'ArrowLeft' && event.key !== 'ArrowRight') return;
    event.preventDefault();
    step(event.key === 'ArrowRight' ? 1 : -1);
  };
  const startSwipe = event => {
    touch.current = event.pointerType === 'touch' && event.isPrimary ? { id: event.pointerId, x: event.clientX, y: event.clientY } : null;
  };
  const endSwipe = event => {
    const start = touch.current;
    touch.current = null;
    if (!start || start.id !== event.pointerId) return;
    const dx = event.clientX - start.x, dy = event.clientY - start.y;
    if (Math.abs(dx) >= 42 && Math.abs(dx) > 1.4 * Math.abs(dy)) step(dx < 0 ? 1 : -1);
  };
  return <dialog ref={dialog} className="saved-meal-album" aria-label={`Снимки блюда «${dish}»`} onKeyDown={onKey}
    onCancel={event => { event.preventDefault(); onClose(); }}>
    <div className="meal-record album-page">
      <section className="record-paper">
        <header>
          <h3>{dish}</h3>
          <button type="button" className="record-button record-chip" aria-label={closeLabel} onClick={onClose}><Mark name="close" /></button>
          <span className="capture-sr-only" role="status">Фото {index + 1} из {photos.length}</span>
          {contextLabel && <small className="capture-sr-only">{contextLabel}</small>}
        </header>
        <figure onPointerDown={startSwipe} onPointerUp={endSwipe} onPointerCancel={() => { touch.current = null; }}>
          <span className="record-print draft-print"><img src={samplePhoto(photos[index].imageKey).src} alt={dish + ', снимок ' + (index + 1)} /></span>
          {photos.length > 1 && <>
            <button type="button" aria-label="Предыдущее фото" aria-disabled={index === 0} onClick={() => step(-1)} />
            <button type="button" aria-label="Следующее фото" aria-disabled={index === photos.length - 1} onClick={() => step(1)} />
          </>}
        </figure>
        <PhotoThumbs photos={photos} selected={photos[index].id} onSelect={onSelect} />
      </section>
    </div>
  </dialog>;
}
