import { useContext, useEffect, useRef, useState } from 'react';
import { backpackItems, inCamp, kinds, ownsItem, trailLook, tryItem } from './backpack-items.js';
import { gardenAppearance } from './demo-inventory.js';
import { GardenPicture } from './CampLook.jsx';
import { RewardWallet } from './RewardWallet.jsx';
import { Headwear, HeroAppearance, HeroAppearanceContext } from './Headwear.jsx';
import { FoundWardrobe } from './FoundWardrobe.jsx';
import { Mark, BackChip, RecordPage } from './RecordPage.jsx';
import { artUrl, stageUrl, stylePlate } from './chewy-style.js';
import { petPath, scenes } from './style-catalog.js';
import { JOURNEY_BIOMES } from './journey-world.js';
import { usePhoneDialog } from './usePhoneDialog.js';
import './backpack.css';

function Artwork({ item, inventory }) {
  const look = useContext(HeroAppearanceContext);
  if (item.art) return <img src={stageUrl(item.art, 2)} alt="" />;
  switch (item.slot) {
    case 'garden': return <GardenPicture id={item.id} />;
    case 'pet': return <img src={artUrl(petPath(item.id))} alt="" />;
    case 'light': return <><img className="backpack-trace" src={artUrl('lantern/01-unlit')} alt="" /><Mark name="close" /></>;
    case 'headwear': return <Headwear id={item.id} />;
    case 'background': {
      const biome = JOURNEY_BIOMES[item.id.slice(6)] ?? JOURNEY_BIOMES.forest;
      return <img className="backpack-scenery" src={scenes[item.id] ? stylePlate(item.id) : biome.background} alt="" />;
    }
    default: return <HeroAppearance appearance={item.slot === 'outfit' ? { ...look, ...trailLook } : look}
      headwearId={inventory.applied.headwear} stick={item.slot === 'prop' || !!inventory.applied.prop} />;
  }
}

function PurchaseDialog({ item, coins, onBuy, onClose, error, trigger }) {
  const dialog = usePhoneDialog(trigger);
  return <dialog ref={dialog} className="record-details" aria-labelledby="backpack-purchase-title" onCancel={event => { event.preventDefault(); onClose(); }}>
    <section className="record-paper">
      <h2 id="backpack-purchase-title">Купить «{item.name}»?</h2>
      <p>Стоимость — {item.cost} монет.<br />После покупки останется {coins - item.cost}.</p>
      <p>Оформление появится в «Моё». Применить его можно отдельно.</p>
      {error && <p role="alert">{error}</p>}
      <button type="button" className="record-button" data-primary disabled={coins < item.cost} onClick={onBuy}>Купить за {item.cost} монет</button>
      <button type="button" className="record-button" onClick={onClose}>Отмена</button>
    </section>
  </dialog>;
}

function StateMark({ item, inventory, summary = false }) {
  if (inCamp(inventory, item)) return <span className="gear-check"><Mark name="check" />{summary && 'В лагере'}</span>;
  if (item.finding && !ownsItem(inventory, item)) return <span className="gear-check"><Mark name="star" /></span>;
  if (!ownsItem(inventory, item)) return <span className="gear-price"><Mark name="coin" />{item.cost}</span>;
}

export function Backpack({ inventory, landscape, store, onCamp, multiplier, initialSection = 'owned', initialFindingId, onExplore, firstDayGuide }) {
  const look = useContext(HeroAppearanceContext);
  const [section, setSection] = useState(initialSection);
  const [shelf, setShelf] = useState('owned');
  const [kind, setKind] = useState('all');
  const [selectedId, setSelectedId] = useState(gardenAppearance(inventory));
  const [preview, setPreview] = useState(false);
  const [confirm, setConfirm] = useState(false);
  const [notice, setNotice] = useState('');
  const [error, setError] = useState('');
  const tryButton = useRef(null);
  const applyButton = useRef(null);
  const selectedButton = useRef(null);
  const findingsButton = useRef(null);
  const restore = useRef(null);
  const catalog = shelf === 'shop' ? backpackItems : backpackItems.filter(item => ownsItem(inventory, item));
  const visible = kind === 'all' ? catalog : catalog.filter(item => item.slot === kind);
  const selected = visible.find(item => item.id === selectedId) ?? visible[0];
  const owned = ownsItem(inventory, selected);
  const equipped = inCamp(inventory, selected);
  const choose = id => { setSelectedId(id); setNotice(''); setError(''); };
  const changeShelf = next => {
    setShelf(next); setKind('all');
    choose(next === 'owned' ? gardenAppearance(inventory) : backpackItems.find(item => !item.finding && !ownsItem(inventory, item))?.id ?? 'flowers');
  };
  const cancelPreview = () => {
    restore.current = tryButton;
    setPreview(false); setError(''); setNotice('Примерка отменена. В лагере всё по-прежнему.');
  };
  const buy = () => {
    if (!store.purchaseAppearance(selected.id)) {
      setError('Покупку не удалось сохранить. Попробуй ещё раз.');
      return;
    }
    restore.current = tryButton;
    setConfirm(false); setError(''); setShelf('owned');
    setNotice(selected.name + ' теперь в «Моё». Можно примерить.');
  };
  const apply = () => {
    if (!store.applyAppearance(selected.id)) {
      setError('Выбор не удалось сохранить. Попробуй ещё раз.');
      return;
    }
    restore.current = selectedButton;
    setPreview(false); setError(''); setNotice('Оформление применено в лагере.');
  };
  useEffect(() => { setSection(initialSection); }, [initialSection]);
  useEffect(() => {
    if (!preview) selectedButton.current?.scrollIntoView({ block:'nearest', inline:'nearest' });
  }, [preview, shelf, section]);
  useEffect(() => {
    if (restore.current) { restore.current.current?.focus(); restore.current = null; }
    if (!preview || confirm) return;
    if (!applyButton.current?.disabled) applyButton.current?.focus();
    else tryButton.current?.focus();
    const escape = event => {
      if (event.key === 'Escape' && !document.querySelector('dialog[open]')) cancelPreview();
    };
    document.addEventListener('keydown', escape);
    return () => document.removeEventListener('keydown', escape);
  }, [preview, confirm, section, notice]);
  if (section === 'findings') return <FoundWardrobe {...{inventory, landscape, store, onExplore, initialFindingId}} backLabel="В рюкзак"
    onCamp={() => { restore.current = findingsButton; setSection('owned'); }} />;

  const tools = <>
    <BackChip label={preview ? 'Отменить примерку' : 'В лагерь'} onBack={preview ? cancelPreview : onCamp} />
    <h1 className={preview ? 'record-title' : 'capture-sr-only'}>{preview ? selected.name : 'Рюкзак'}</h1>
    <RewardWallet coins={inventory.coins} multiplier={multiplier} />
  </>;
  const actions = !equipped && <>
    <button ref={tryButton} type="button" className="record-button" onClick={preview ? cancelPreview : () => setPreview(true)}>
      {preview ? <><Mark name="backpack" />К рюкзаку</> : 'Посмотреть в лагере'}
    </button>
    {owned ? <button ref={applyButton} type="button" className="record-button" data-primary onClick={apply}>Применить</button>
      : selected.finding ? <button ref={applyButton} type="button" className="record-button" data-primary onClick={onExplore}><Mark name="map" />К окрестностям</button>
      : <button ref={applyButton} type="button" className="record-button" data-primary disabled={inventory.coins < selected.cost} onClick={() => { setError(''); setConfirm(true); }}>
        <Mark name="coin" />Купить · {selected.cost} монет
      </button>}
  </>;
  const hint = equipped ? 'Сейчас в твоём лагере.' : owned ? 'Можно примерить перед применением.' : selected.finding ? selected.description
    : inventory.coins < selected.cost ? 'Пока не хватает монет. Можно вернуться позже.' : 'Покупка добавит оформление в «Моё».';
  return <HeroAppearanceContext.Provider value={selected.slot === 'outfit' ? { ...look, ...trailLook } : look}>
    <RecordPage inventory={tryItem(inventory, selected)} landscape={landscape} looks={{}} tools={tools} actions={actions} cast={preview}
      className={'backpack-page' + (preview ? ' backpack-camp-preview' : '')}>
      {!preview && <div className="record-paper backpack-scroll">
        <nav className="backpack-shelves gear-tabs" aria-label="Разделы рюкзака">
          <button type="button" aria-pressed={shelf === 'owned'} onClick={() => changeShelf('owned')}><Mark name="backpack" />Моё</button>
          <button type="button" aria-pressed={shelf === 'shop'} onClick={() => changeShelf('shop')}><Mark name="coin" />Магазин</button>
          <button ref={findingsButton} type="button" aria-pressed={false} onClick={() => { store.markExplorationSeen?.(); setSection('findings'); }}><Mark name="star" />Находки</button>
        </nav>
        <div className="backpack-kinds" role="group" aria-label="Виды вещей" key={shelf}>
          {Object.entries(kinds).map(([id, label]) => {
            const items = id === 'all' ? catalog : catalog.filter(item => item.slot === id);
            if (!items.length) return null;
            return <button key={id} type="button" className="gear-tile" aria-pressed={kind === id} onClick={event => {
              setKind(id);
              choose((items.find(item => shelf === 'shop' ? !ownsItem(inventory, item) : inCamp(inventory, item)) ?? items[0]).id);
              event.currentTarget.scrollIntoView({ block:'nearest', inline:'nearest' });
            }}>
              <span className="gear-art" aria-hidden="true">{id === 'all' ? <Mark name="backpack" /> : <Artwork item={backpackItems.find(item => item.slot === id && item.id !== 'light-none')} inventory={inventory} />}</span>{label}
            </button>;
          })}
        </div>
        <div key={shelf + kind} className="backpack-catalog gear-grid" aria-label={shelf === 'owned' ? 'Мои оформления' : 'Оформления в магазине'}>
          {visible.map(item => <button ref={selected.id === item.id ? selectedButton : undefined} type="button" className="gear-tile" key={item.id}
            aria-pressed={selected.id === item.id} onClick={() => choose(item.id)} aria-label={'Выбрать: ' + item.name}>
            <span className="gear-art" aria-hidden="true"><Artwork item={item} inventory={inventory} /></span>
            <strong>{item.name}</strong><StateMark {...{item, inventory}} />
          </button>)}
        </div>
        <section className="backpack-item-card" aria-label={'Карточка: ' + selected.name}>
          <div><h2>{selected.name}</h2><p>{selected.description}</p></div>
          <StateMark item={selected} inventory={inventory} summary />
        </section>
        {firstDayGuide && shelf === 'owned' && <small>В магазине можно выбрать оформление сада за монеты. Оно останется с тобой и завтра.</small>}
      </div>}
      <span className="capture-sr-only" role="status">{notice || hint}</span>
      {error && !confirm && <p className="record-tag" role="alert">{error}</p>}
      {confirm && <PurchaseDialog item={selected} coins={inventory.coins} trigger={applyButton.current} error={error} onBuy={buy} onClose={() => { setConfirm(false); setError(''); }} />}
    </RecordPage>
  </HeroAppearanceContext.Provider>;
}
