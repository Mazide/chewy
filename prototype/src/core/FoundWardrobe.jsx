import { useEffect, useRef, useState } from 'react';
import { EXPLORATION_ROUTES } from './exploration-study.js';
import { Headwear, HeroAppearance } from './Headwear.jsx';
import { BackChip, Mark, RecordPage } from './RecordPage.jsx';
import './found-wardrobe.css';

export function FoundWardrobe({ inventory, landscape, store, onCamp, onExplore, backLabel = 'В лагерь', initialFindingId }) {
  const items = EXPLORATION_ROUTES.filter(route => inventory.owned.includes(route.findingId));
  const applied = inventory.applied.headwear ?? null;
  const initialFindingOwned = items.some(item => item.findingId === initialFindingId);
  const [selectedId, setSelectedId] = useState(initialFindingOwned ? initialFindingId : applied ?? items[0]?.findingId ?? null);
  const [previewId, setPreviewId] = useState(null);
  const [notice, setNotice] = useState('');
  const [error, setError] = useState('');
  const heading = useRef(null);
  const tryButton = useRef(null);
  const applyButton = useRef(null);
  const selectedButton = useRef(null);
  const restoreFocus = useRef(null);
  const selected = items.find(item => item.findingId === selectedId) ?? items[0];
  const equipped = selected && selected.findingId === applied;
  const cancelPreview = () => {
    restoreFocus.current = 'try'; setPreviewId(null); setError('');
    setNotice('Примерка отменена. Чуви выглядит по-прежнему.');
  };
  const apply = id => {
    let saved = false;
    try { saved = store.applyHeadwear(id); } catch { /* Keep the preview open so the choice can be retried. */ }
    if (!saved) { setError('Выбор не удалось сохранить. Попробуй ещё раз.'); return; }
    restoreFocus.current = 'item'; setPreviewId(null); setError('');
    setNotice(id ? 'Новый головной убор уже на Чуви.' : 'Головной убор снят и остаётся в находках.');
  };
  useEffect(() => { heading.current?.focus(); }, []);
  useEffect(() => { if (initialFindingOwned) setSelectedId(initialFindingId); }, [initialFindingId, initialFindingOwned]);
  useEffect(() => {
    if (!previewId) {
      if (restoreFocus.current === 'try') tryButton.current?.focus();
      if (restoreFocus.current === 'item') (selectedButton.current ?? heading.current)?.focus();
      restoreFocus.current = null;
      return;
    }
    applyButton.current?.focus();
    const escape = event => { if (event.key === 'Escape') { event.preventDefault(); cancelPreview(); } };
    document.addEventListener('keydown', escape);
    return () => document.removeEventListener('keydown', escape);
  }, [previewId, notice]);

  const tools = <>
    <BackChip label={previewId ? 'Отменить примерку' : backLabel} onBack={previewId ? cancelPreview : onCamp} />
    <h1 className="capture-sr-only" ref={heading} tabIndex={-1}>{previewId ? 'Примерка' : 'Находки'}</h1>
  </>;
  const actions = <div className="found-wardrobe-actions" data-preview={!!previewId}>
    {previewId ? <>
      <button type="button" className="record-button" onClick={cancelPreview}>Отменить примерку</button>
      <button ref={applyButton} type="button" className="record-button" data-primary onClick={() => apply(previewId)}>Надеть</button>
    </> : <>
      {selected && (equipped
        ? <button type="button" className="record-button" onClick={() => apply(null)}>Снять головной убор</button>
        : <button ref={tryButton} type="button" className="record-button" data-primary onClick={() => { setPreviewId(selected.findingId); setNotice(''); setError(''); }}>Примерить</button>)}
      {onExplore && <button type="button" className="record-button" data-primary={!selected} onClick={onExplore}>
        <Mark name="map" />{selected ? 'К окрестностям' : 'Исследовать окрестности'}
      </button>}
    </>}
  </div>;
  return <RecordPage {...{inventory, landscape, tools, actions}} clearing={!previewId} className="found-page">
    <section className="record-paper record-page found-wardrobe-scroll">
      {!selected ? <>
        <span className="record-print"><Mark name="backpack" /></span>
        <h2>Здесь будут находки</h2>
        <p>В окрестностях встречаются вещи, которые можно взять с собой. Посмотрим, что найдётся?</p>
      </> : <>
        {previewId ? <div className="found-wardrobe-portrait"><HeroAppearance headwearId={previewId} stick={!!inventory.applied.prop} /></div>
          : <Headwear id={selected.findingId} />}
        <h2>{selected.findingName}</h2>
        {!previewId && <p>{selected.findingId === 'hat-bucket' ? 'Панама с тихого берега. Маленькое напоминание о воде и приключении.' : 'Шляпа с тропы среди сосен. В ней можно отправляться к новым местам.'}</p>}
        {!previewId && items.length > 1 && <div className="found-wardrobe-collection gear-grid" aria-label="Найденные головные уборы">
          {items.map(item => <button ref={selected.findingId === item.findingId ? selectedButton : undefined}
            className="gear-tile" type="button" key={item.findingId}
            aria-pressed={selected.findingId === item.findingId} aria-label={'Выбрать: ' + item.findingName}
            onClick={() => { setSelectedId(item.findingId); setNotice(''); setError(''); }}>
            <Headwear id={item.findingId} /><strong>{item.findingName}</strong>
            {applied === item.findingId && <span className="gear-check"><Mark name="check" /></span>}
          </button>)}
        </div>}
      </>}
      {error && <p role="alert">{error}</p>}
      <span className="capture-sr-only" role="status">{notice || (previewId ? 'Выбор применится, когда нажмёшь «Надеть».' : equipped ? 'Сейчас на Чуви.' : '')}</span>
    </section>
  </RecordPage>;
}
