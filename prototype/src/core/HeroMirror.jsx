import { useEffect, useId, useRef, useState } from 'react';
import { HeroAppearance } from './Headwear.jsx';
import { MirrorItemArt } from './CustomChewy.jsx';
import { DEFAULT_HERO_APPEARANCE, HERO_OPTIONS, heroHeadwearOptions, normalizeHeroAppearance } from './hero-appearance.js';
import './hero-mirror.css';

// The category symbols stay legible at navigation size. The larger option
// tiles below use the same artwork as the dressed character.
const TABS = [
  ['body', 'Тело', 'M15 6a3 3 0 1 1-6 0 3 3 0 0 1 6 0ZM4 21v-2a8 8 0 0 1 16 0v2Z'],
  ['face', 'Лицо', 'M20.5 12a8.5 8.5 0 1 1-17 0 8.5 8.5 0 1 1 17 0ZM8.5 10v1m7-1v1m-7 3.3q3.5 4 7 0'],
  ['hair', 'Волосы', 'M3.5 14C1 5 8 2 12 3c7-1 11 5 9 12l-2-2-1 6q-4-2-4-8-3 3-6 2l1-3-3 3-1 6Z'],
  ['eyewear', 'Очки', 'M2 10.5h2m16 0h2M4 9.5q3-1 6 0l-.4 3q-.4 2.5-2.8 2.5T4 12.5Zm10 0q3-1 6 0l-.4 3q-.4 2.5-2.8 2.5T14 12.5Zm-4 1.4q2-1.7 4 0'],
  ['hats', 'Шляпы', 'M5.3 14 7.4 6q.6-2 3.2-.8 1.4.7 2.8 0 2.6-1.3 3.2.8l2.1 8M5.9 11.5q6.1 2.1 12.2 0M2 15q10-3 20 0 .2 3.3-10 4-10.2-.7-10-4Z'],
  ['top', 'Верх', 'M8 4q4 3 8 0l6 4-3 5-2-1v8H7v-8l-2 1-3-5ZM9 5q3 5 6 0'],
  ['bottom', 'Штаны', 'M6 3.5h12l1.5 17H14l-2-9-2 9H4.5Zm0 3h12M12 7v2'],
  ['shoes', 'Обувь', 'M3 16.5q0-2.2 2.2-2.8l4.4-1.4 2.6-5.2L16 9.5l3-.7 1.4 6.9q.3 2-2 2H5q-2 0-2-1.2Zm.6-1.5q8 1.8 16.5-.4m-9.8-3.5 2.5 1.3m-1.2-3.2 2.4 1.3'],
];
const FACE_DETAILS = [['freckles', 'Веснушки'], ['moustache', 'Усы']];

function Palette({ field, label, value, onChange }) {
  const colors = HERO_OPTIONS[field];
  const selected = colors.find(([id]) => id === value);
  return <fieldset className="hero-mirror-palette">
    <legend><span>{label}</span><span className="hero-mirror-color-name" aria-live="polite">{selected?.[1]}</span></legend>
    <div className="hero-mirror-swatches">
      {colors.map(([id, name, color]) => <button key={id} type="button" className="hero-mirror-swatch" aria-label={`${label}: ${name}`} aria-pressed={value === id} title={name} onClick={() => onChange(field, id)}>
        <span className="hero-mirror-color" style={{ backgroundColor: color }} aria-hidden="true" />
        {value === id && <span className="hero-mirror-swatch-mark" aria-hidden="true">✓</span>}
      </button>)}
    </div>
  </fieldset>;
}

function Choices({ field, label, options, appearance, isSelected, onSelect, accessoryControl }) {
  return <fieldset className="hero-mirror-options">
    <legend>{label}{accessoryControl}</legend>
    <div className="hero-mirror-cards">
      {options.map(([key, name]) => <button key={key ?? 'none'} type="button" aria-pressed={isSelected(key)} onClick={() => onSelect(key)}>
        <span className="hero-mirror-tile-art" aria-hidden="true"><MirrorItemArt field={field} option={key} appearance={appearance} /></span>
        <span className="hero-mirror-tile-label">{name}</span>
        {isSelected(key) && <span className="hero-mirror-choice-mark" aria-hidden="true">✓</span>}
      </button>)}
    </div>
  </fieldset>;
}

export function HeroMirror({ value = DEFAULT_HERO_APPEARANCE, name, onApply, onCancel, headwearId = null, owned = [] }) {
  const [draft, setDraft] = useState(() => normalizeHeroAppearance(value));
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

  return <form className="hero-mirror" aria-labelledby={`${id}-heading`} onSubmit={event => {
    event.preventDefault();
    setSaveFailed(onApply(draft, name === undefined ? undefined : draftName.trim(), draftHat) === false);
  }}>
    <header className="study-top hero-mirror-heading">
      <button type="button" aria-label="В лагерь" onClick={onCancel}>←</button>
      <h1 id={`${id}-heading`} ref={heading} tabIndex={-1}>Зеркало</h1>
    </header>

    <div className="hero-mirror-room" data-framing={portrait ? 'head' : 'full'}>
      <div className="hero-mirror-standing-glass">
        <div className="hero-mirror-frame">
          <HeroAppearance appearance={draft} headwearId={tab === 'hair' && !showHatWithHair ? null : draftHat}
            className={portrait ? 'hero-mirror-portrait' : ''} viewBox={portrait ? '-12 -29 528 398' : undefined} />
        </div>
        <span className="hero-mirror-stand" aria-hidden="true" />
      </div>
    </div>

    <div className="hero-mirror-tabs" role="group" aria-label="Что изменить">
      {TABS.map(([key, label, icon]) => <button key={key} id={`${id}-${key}`} type="button" aria-pressed={tab === key} aria-controls={`${id}-choices`} onClick={() => selectTab(key)}>
        <svg viewBox="0 0 24 24" aria-hidden="true"><path d={icon} /></svg><span>{label}</span>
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

    <footer className="hero-mirror-actions">
      {saveFailed && <p role="alert">Не удалось сохранить образ. Попробуй ещё раз.</p>}
      <button type="button" onClick={onCancel}>Отмена</button>
      <button type="submit" className="study-primary">Готово</button>
    </footer>
  </form>;
}

export { DEFAULT_HERO_APPEARANCE };
