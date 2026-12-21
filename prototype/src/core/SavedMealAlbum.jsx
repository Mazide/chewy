import { useRef } from 'react';
import { usePhoneDialog } from './usePhoneDialog.js';
import { CaptureIcon } from './CaptureInstrument.jsx';
import { CapturePhotoStrip } from './CapturePhotoSet.jsx';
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
    <header><button type="button" onClick={onClose}><CaptureIcon kind="back" /><span aria-live="polite">{closeLabel}</span></button><span role="status">Фото {index + 1} из {photos.length}</span></header>
    <figure onPointerDown={startSwipe} onPointerUp={endSwipe} onPointerCancel={() => { touch.current = null; }}><img src={samplePhoto(photos[index].imageKey).src} alt={`${dish}, снимок ${index + 1}`} /></figure>
    <footer><div className="saved-album-caption"><div>{contextLabel && <small>{contextLabel}</small>}<h3>{dish}</h3></div>{photos.length > 1 && <div className="saved-album-pager">
      <button type="button" aria-label="Предыдущее фото" aria-disabled={index === 0} onClick={() => step(-1)}>‹</button>
      <button type="button" aria-label="Следующее фото" aria-disabled={index === photos.length - 1} onClick={() => step(1)}>›</button>
    </div>}</div>{photos.length > 1 && <CapturePhotoStrip photos={photos} selected={photos[index].id} onSelect={onSelect} revealSelected />}</footer>
  </dialog>;
}

