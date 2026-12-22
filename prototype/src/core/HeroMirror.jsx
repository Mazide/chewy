import { useEffect, useId, useRef, useState } from 'react';
import { HeroAppearance } from './Headwear.jsx';
import { MirrorItemArt } from './CustomChewy.jsx';
import { DEFAULT_HERO_APPEARANCE, HERO_OPTIONS, heroHeadwearOptions, normalizeHeroAppearance } from './hero-appearance.js';
import { BackChip, Mark, RecordPage } from './RecordPage.jsx';
import { marks } from './style-catalog.js';
import './hero-mirror.css';

const TABS = ['body','face','hair','eyewear','hats','top','bottom','shoes'];
const FACE_DETAILS = [['freckles', 'Веснушки'], ['moustache', 'Усы']];

function Palette({ field, label, value, onChange }) {
  const colors = HERO_OPTIONS[field];
  const selected = colors.find(([id]) => id === value);
  return <fieldset className="hero-mirror-palette">
    <legend className="capture-sr-only"><span>{label}</span><span className="hero-mirror-color-name" aria-live="polite">{selected?.[1]}</span></legend>
    <div className="hero-mirror-swatches">
      {colors.map(([id, name, color]) => <button key={id} type="button" className="hero-mirror-swatch" aria-label={`${label}: ${name}`} aria-pressed={value === id} title={name} onClick={() => onChange(field, id)}>
        <span className="hero-mirror-color" style={{ backgroundColor: color }} aria-hidden="true" />
        {value === id && <span className="hero-mirror-swatch-mark" aria-hidden="true"><Mark name="check" /></span>}
      </button>)}
    </div>
  </fieldset>;
}

function Choices({ field, label, options, appearance, isSelected, onSelect, accessoryControl }) {
  return <fieldset className="hero-mirror-options">
    <legend className="capture-sr-only">{label}</legend>{accessoryControl}
    <div className="hero-mirror-cards gear-grid">
      {options.map(([key, name]) => <button className="gear-tile" key={key ?? 'none'} type="button" aria-pressed={isSelected(key)} onClick={() => onSelect(key)}>
        <span className="hero-mirror-tile-art" aria-hidden="true"><MirrorItemArt field={field} option={key} appearance={appearance} /></span>
        <span className="hero-mirror-tile-label">{name}</span>
        {isSelected(key) && <span className="hero-mirror-choice-mark gear-check" aria-hidden="true"><Mark name="check" /></span>}
      </button>)}
    </div>
  </fieldset>;
}

export function HeroMirror({ inventory, landscape, value = DEFAULT_HERO_APPEARANCE, name, onApply, onCancel, headwearId = null, owned = [] }) {
  const [draft, setDraft] = useState(() => normalizeHeroAppearance(value));
  const [stick, setStick] = useState(!!inventory.applied.prop);
  const [draftHat, setDraftHat] = useState(headwearId);
  const [draftName, setDraftName] = useState(name ?? '');
  const [tab, setTab] = useState('body');
  const [showHatWithHair, setShowHatWithHair] = useState(true);
  const [saveFailed, setSaveFailed] = useState(false);
  const portrait = ['face', 'hair', 'eyewear', 'hats'].includes(tab);
  const heading = useRef(null);
  const panel = useRef(null);
  const id = useId();
  useEffect(() => { heading.current?.focus({ preventScroll: true }); }, []);

  const choose = (field, next) => setDraft(current => ({ ...current, [field]: next }));
  const selectTab = next => {
    setTab(next);
    setShowHatWithHair(true);
    panel.current?.scrollTo({ top: 0 });
  };
  const options = (field, label, accessoryControl) => <Choices field={field} label={label} appearance={draft} accessoryControl={accessoryControl} options={HERO_OPTIONS[field]}
    isSelected={key => draft[field] === key} onSelect={key => choose(field, key)} />;

  const tools = <>
    <BackChip label="В лагерь" onBack={onCancel} />
    <h1 className="record-title" id={id + '-heading'} ref={heading} tabIndex={-1}>Зеркало</h1>
  </>;
  const actions = <>
    <button type="button" className="record-button" onClick={onCancel}>Отмена</button>
    <button type="submit" className="record-button" data-primary>Готово</button>
  </>;
  return <form className="hero-mirror" aria-labelledby={id + '-heading'} onSubmit={event => {
    event.preventDefault();
    setSaveFailed(onApply(draft, name === undefined ? undefined : draftName.trim(), draftHat, stick) === false);
  }}>
    <RecordPage {...{inventory, landscape, tools, actions}} clearing={false} className="mirror-page">
      <div className="hero-mirror-room" data-framing={portrait ? 'head' : 'full'}>
        <div className="hero-mirror-standing-glass">
          <div className="hero-mirror-frame">
            <HeroAppearance stick={stick} appearance={draft} headwearId={tab === 'hair' && !showHatWithHair ? null : draftHat}
              className={portrait ? 'hero-mirror-portrait' : ''} viewBox={portrait ? '-12 -29 528 398' : undefined} />
          </div>
          <span className="hero-mirror-stand" aria-hidden="true" />
        </div>
      </div>

      <section className="record-paper mirror-sheet">
        <div className="hero-mirror-tabs gear-tabs" role="group" aria-label="Что изменить">
          {TABS.map(key => <button key={key} id={`${id}-${key}`} type="button" aria-pressed={tab === key} aria-controls={`${id}-choices`} onClick={event => {
            selectTab(key);
            event.currentTarget.scrollIntoView({ block:'nearest', inline:'nearest' });
          }}>
            <Mark name={'look-' + key} /><span>{marks['look-' + key]}</span>
          </button>)}
        </div>

        <div id={`${id}-choices`} className="hero-mirror-choices" ref={panel} role="region" aria-labelledby={`${id}-${tab}`}>
          {tab === 'body' && <>
            {options('base', 'Туловище')}
            <Palette field="skin" label="Оттенок кожи" value={draft.skin} onChange={choose} />
            {name !== undefined && <label className="hero-mirror-name">
              Имя друга
              <input type="text" value={draftName} placeholder="Чуви" maxLength={24}
                autoComplete="off" enterKeyHint="done" onChange={event => setDraftName(event.target.value)} />
            </label>}
            {owned.includes('prop-stick') && <label className="hero-mirror-hat-toggle">
              <input type="checkbox" checked={stick} onChange={event => setStick(event.target.checked)} />Палочка с зефиром
            </label>}
          </>}
          {tab === 'face' && <Choices field="face" appearance={draft} label="Детали лица" options={FACE_DETAILS}
            isSelected={field => draft[field]} onSelect={field => setDraft(current => ({ ...current, [field]: !current[field] }))} />}
          {tab === 'hair' && options('hair', 'Причёска', draftHat && <label className="hero-mirror-hat-toggle">
            <input type="checkbox" checked={showHatWithHair} onChange={event => setShowHatWithHair(event.target.checked)} />Показать шляпу
          </label>)}
          {tab === 'eyewear' && options('eyewear', 'Очки и монокли')}
          {tab === 'hats' && <Choices field="headwear" appearance={draft} label="Головной убор" options={heroHeadwearOptions(owned)}
            isSelected={key => key === draftHat} onSelect={setDraftHat} />}
          {tab === 'top' && <>
            {options('topStyle', 'Верхняя одежда')}
            <Palette field="shirt" label="Цвет верха" value={draft.shirt} onChange={choose} />
          </>}
          {tab === 'bottom' && <>
            {options('bottomStyle', 'Фасон')}
            <Palette field="trousers" label="Цвет низа" value={draft.trousers} onChange={choose} />
          </>}
          {tab === 'shoes' && options('shoes', 'Пара обуви')}
        </div>

        {saveFailed && <p role="alert">Не удалось сохранить образ. Попробуй ещё раз.</p>}
      </section>
    </RecordPage>
  </form>;
}

export { DEFAULT_HERO_APPEARANCE };
