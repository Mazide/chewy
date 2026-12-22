import { useLayoutEffect, useRef, useState } from 'react';
import { Mark, BackChip, OpenQuestions, RecordPage } from './RecordPage.jsx';
import { HERO_WORDS } from './hero-words.js';
import { samplePhoto } from './study-content.js';
import { usePhoneDialog } from './usePhoneDialog.js';
import './capture-pages.css';

function PhotoActions({ trigger, galleryOnly, onClose, onEdit, onRemove }) {
  const dialog = usePhoneDialog(trigger);
  return <dialog ref={dialog} className="record-details photo-actions" aria-label="Действия со снимком"
    onClick={event => { if (event.target === event.currentTarget) onClose(); }}
    onCancel={event => { event.preventDefault(); onClose(); }}>
    <section className="record-paper">
      {!galleryOnly && <button type="button" className="record-button" onClick={() => onEdit('camera')}><Mark name="camera" />Переснять</button>}
      <button type="button" className="record-button" onClick={() => onEdit('gallery')}><Mark name="gallery" />
        {galleryOnly ? 'Заменить фото' : 'Заменить из галереи'}</button>
      <button type="button" className="record-button" onClick={onRemove}><Mark name="trash" />Убрать фото</button>
      <button type="button" className="record-button" onClick={onClose}>Отмена</button>
    </section>
  </dialog>;
}

export function PhotoThumbs({ photos, selected, onSelect }) {
  const strip = useRef(null);
  useLayoutEffect(() => {
    const row = strip.current;
    const active = row?.querySelector('[aria-pressed=true]');
    if (!active) return;
    const frame = row.getBoundingClientRect(), item = active.getBoundingClientRect();
    if (item.right > frame.right - 4) row.scrollLeft += item.right - frame.right + 4;
    if (item.left < frame.left + 4) row.scrollLeft += item.left - frame.left - 4;
  }, [selected]);
  return photos.length > 1 && <div ref={strip} className="draft-thumbs" role="group" aria-label="Снимки одного приёма пищи">
      {photos.map((photo, index) => <button type="button" key={photo.id} data-photo-id={photo.id}
        aria-label={`Фото ${index + 1} из ${photos.length}`} aria-pressed={selected === photo.id} onClick={() => onSelect(photo.id)}>
        <img src={samplePhoto(photo.imageKey).src} alt="" /></button>)}
    </div>;
}

function PhotoRow({ photos, selected, onSelect, onCamera, onGallery, galleryOnly, full }) {
  return <div className="draft-photos">
    <PhotoThumbs {...{photos, selected, onSelect}} />
    {!full && <>
      {!galleryOnly && <button type="button" className="draft-add" aria-label={photos.length ? 'Ещё фото этого блюда' : 'Сфотографировать еду'}
        onClick={onCamera}><Mark name="camera" /><Mark name="plus" /></button>}
      <button type="button" className="draft-add draft-gallery" aria-label={photos.length ? 'Ещё из галереи' : 'Галерея'}
        onClick={onGallery}><Mark name="gallery" /><Mark name="plus" /></button>
    </>}
  </div>;
}

export function EntryPage({ page, backLabel, onBack, photos, photo, onSelect, onEdit, onRemove, onCamera, onGallery,
  galleryOnly, limit, reward, portion, onPortion, unclear, notes, onNotes, editing, nameField, children, submit }) {
  const [trigger, setTrigger] = useState(null);
  const hero = page.landscape.heroState;
  const tools = <>
    <BackChip label={backLabel} onBack={onBack} />
    {!editing && <span className="draft-mood" role="status" data-hero-state={hero}>
      <span aria-hidden="true">{hero === 'sleeping' ? '☾' : '♥'}</span>{HERO_WORDS[hero].text}
    </span>}
    {reward && <span className="draft-award" role="status"><Mark name="coin" />+{reward.coins}
      <span className="capture-sr-only"> монет за запись</span></span>}
  </>;
  return <RecordPage {...page} className="draft-page" tools={tools} actions={submit}>
    <section className="record-paper record-page" aria-label={editing ? 'Уточнить блюдо' : 'Перед отправкой'}>
      {photo && <div className="draft-print record-print">
        <img src={samplePhoto(photo.imageKey).src} alt={`Фото ${photos.indexOf(photo) + 1} из ${photos.length}`}
          data-photo-id={photos.length === 1 ? photo.id : undefined} />
        <button type="button" className="record-button record-chip" aria-label="Действия со снимком" aria-haspopup="dialog"
          onClick={event => setTrigger(event.currentTarget)}><Mark name="pencil" /></button>
      </div>}
      <PhotoRow {...{photos, onSelect, onCamera, onGallery, galleryOnly}} selected={photo?.id} full={!!limit} />
      {limit}
      {nameField}
      <div className="draft-bowls" role="group" aria-label="Порция">
        {['Небольшая', 'Обычная', 'Большая'].map((name, index) =>
          <button type="button" key={name} aria-label={'Порция: ' + name.toLocaleLowerCase('ru')}
            aria-pressed={portion === index} onClick={() => onPortion(index)}>
            <Mark name={['bowl-small','bowl-regular','bowl-large'][index]} />
            {portion === index && <span>{name}</span>}
          </button>)}
      </div>
      {unclear?.length > 0 && <OpenQuestions names={unclear} />}
      <label className="draft-note"><Mark name="pencil" />
        <textarea rows={1} maxLength={500} aria-label={editing ? 'Что уточнить?' : 'Что осталось за кадром?'}
          placeholder={editing ? 'Например, соус с йогуртом' : 'Состав, соус или размер порции'}
          value={notes} onChange={event => onNotes(event.target.value)} />
      </label>
      {children}
    </section>
    {trigger && <PhotoActions {...{trigger, galleryOnly}} onClose={() => setTrigger(null)}
      onEdit={source => { setTrigger(null); onEdit(source); }} onRemove={() => { setTrigger(null); onRemove(); }} />}
  </RecordPage>;
}

export function Lens({ page, backLabel, onBack, denied, ask, photos, photo, sample, onGallery, onShutter, shutterLabel, undo, held }) {
  const back = <BackChip label={backLabel} onBack={onBack} />;
  if (denied || ask) return <RecordPage {...page} tools={back} actions={<>
    {ask && <button type="button" className="record-button" aria-label="Галерея" onClick={onGallery}><Mark name="gallery" />Галерея</button>}
    <button type="button" className="record-button" data-primary="true" onClick={denied ? onGallery : onShutter}>
      <Mark name={denied ? 'gallery' : 'camera'} />{denied ? 'Выбрать из галереи' : shutterLabel}
    </button></>}>
    <section className="record-paper record-page lens-access">
      <Mark name={denied ? 'gallery' : 'camera'} />
      <h2>{denied ? 'Камера недоступна' : 'Фото твоего блюда'}</h2>
      <p>{denied ? 'Выбери один или несколько снимков этого блюда.' : 'Можно снять блюдо или взять готовый снимок из галереи.'}</p>
      {undo}
    </section>
  </RecordPage>;
  return <div className="meal-record lens-page">
    <img className="lens-live" src={sample.src} alt="" />
    {back}
    {!held && <div className="lens-guides" aria-hidden="true"><i /><i /><i /><i /></div>}
    {undo}
    {held || <footer>
      <button type="button" className="record-button record-chip" aria-label="Галерея" onClick={onGallery}><Mark name="gallery" /></button>
      <button type="button" className="record-button record-chip lens-shutter" data-primary="true" aria-label={shutterLabel} onClick={onShutter}>
        <Mark name="camera" /></button>
      {photo && <button type="button" className="entry-print" aria-label="К снимкам блюда" aria-description={photos.length + ' фото'} onClick={onBack}>
        {photos.length > 1 && <img src={samplePhoto(photos.find(item => item !== photo).imageKey).src} alt="" />}
        <img className="capture-notice-cover" src={samplePhoto(photo.imageKey).src} alt="" /><b>{photos.length}</b>
      </button>}
    </footer>}
  </div>;
}
