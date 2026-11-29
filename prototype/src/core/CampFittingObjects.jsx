import { useEffect, useId, useRef, useState } from 'react';
import { CampSprite } from './CampLife';
import { CampGroundShadows, shadowShape } from './CampGroundShadows';
import { RiveCampObject } from './RiveCampObject';
import { getOwnerCampPlacements } from './camp-owner-layout';
import { moveSandboxLayout } from './sandbox-placement';
import { SANDBOX_DEVICES, getSandboxLayout, viewportFrame } from './sandbox-scene-layout';

export const FITTING_SLOTS = [
  { key: 'shelter', label: 'Укрытие', zone: 'workshop', initial: 'tent', offset: [0, 0] },
  { key: 'fire', label: 'Очаг', zone: 'fuel', initial: 'kettle-fire', offset: [-28, 0] },
  { key: 'light', label: 'Свет', zone: 'provisions', initial: 'firefly-jar', offset: [0, 52] },
  { key: 'garden', label: 'Зелень', zone: 'garden', initial: 'tomato-bed', offset: [0, 0] },
];

const device = SANDBOX_DEVICES.standard;
const layout = moveSandboxLayout(
  getSandboxLayout(device, { foodLayout: 'separate', growthStage: 'initial' }),
  getOwnerCampPlacements().standard,
);

const STORAGE_KEY = 'chewy.camp-fitting.placements.v1';
const original = [0, 0, 1];
const clamp = (value, min, max) => Math.max(min, Math.min(max, value));

function savedPlacements() {
  try {
    const data = JSON.parse(localStorage.getItem(STORAGE_KEY)) ?? {};
    return Object.fromEntries(Object.entries(data).filter(([, value]) =>
      Array.isArray(value) && value.length === 3 && value.every(Number.isFinite)));
  } catch { return {}; }
}

function place(piece, [dx, dy, requestedScale]) {
  const scale = clamp(requestedScale, .25, 2.5);
  const width = piece.width * scale, height = piece.height * scale;
  // Keep enough artwork on the canvas for a pointer to pick it up again.
  const grip = Math.min(24, width / 2, height / 2);
  const x = clamp(piece.x + dx, grip - width / 2, device.width - grip + width / 2);
  const y = clamp(piece.y + dy, grip - height * (1 - piece.ground), device.height - grip + height * piece.ground);
  return { ...piece, y, placement: [x - piece.x, y - piece.y, scale],
    frame: [x - width / 2, y - height * piece.ground, width, height] };
}

export function useFittingLayout(equipment) {
  const [saved, setSaved] = useState(savedPlacements);
  const [draft, setDraft] = useState(null);
  const [selection, select] = useState('');
  useEffect(() => {
    try { localStorage.setItem(STORAGE_KEY, JSON.stringify(saved)); } catch { /* Editing still works in memory. */ }
  }, [saved]);

  const pieces = layout.objects.flatMap(object => {
    const slot = FITTING_SLOTS.find(entry => entry.zone === object.id);
    if (!slot && object.id !== 'hero') return [];
    const item = equipment[slot?.key];
    const id = item?.id ?? 'hero';
    const width = item?.sceneWidth ?? object.frame[2];
    const base = { id, item, key: slot?.key ?? 'hero', label: item?.name ?? 'Чуви',
      width, height: item ? width / item.ratio : object.frame[3], ground: item ? .96 : 1,
      x: clamp(object.foot[0] + (slot?.offset[0] ?? 0), width / 2 + 4, device.width - width / 2 - 4),
      y: object.foot[1] + (slot?.offset[1] ?? 0) };
    return [{ base, ...place(base, draft?.id === id ? draft.placement : saved[id] ?? original) }];
  });

  function commit(piece, placement) {
    const bounded = place(piece.base, placement).placement;
    setSaved(previous => ({ ...previous, [piece.id]: bounded }));
    setDraft(null);
  }
  return { pieces, selection, select, selected: pieces.find(piece => piece.key === selection),
    setDraft, commit, reset: piece => commit(piece, original) };
}

export function CampFittingObjects({ editing, stages, paused, background, phase, weather }) {
  const shadowId = useId();
  const scene = useRef(null);
  const gesture = useRef(null);
  function start(event, piece, resize) {
    if (!event.isPrimary || event.button !== 0 || gesture.current) return;
    event.preventDefault();
    editing.select(piece.key);
    event.currentTarget.focus({preventScroll: true});
    gesture.current = { piece, resize, pointer: event.pointerId, x: event.clientX, y: event.clientY,
      rect: scene.current.getBoundingClientRect() };
    scene.current.setPointerCapture(event.pointerId);
  }
  function position(event, drag) {
    const dx = (event.clientX - drag.x) / drag.rect.width * device.width;
    const dy = (event.clientY - drag.y) / drag.rect.height * device.height;
    const [x, y, scale] = drag.piece.placement;
    if (!drag.resize) return [x + dx, y + dy, scale];
    // Project the gesture onto the diagonal from the feet to the top right.
    const vx = drag.piece.base.width / 2, vy = -drag.piece.base.height * drag.piece.ground;
    return [x, y, scale + (dx * vx + dy * vy) / (vx * vx + vy * vy)];
  }
  function move(event) {
    const drag = gesture.current;
    if (drag?.pointer === event.pointerId)
      editing.setDraft({id: drag.piece.id, placement: position(event, drag)});
  }
  function finish(event, cancelled) {
    const drag = gesture.current;
    if (drag?.pointer !== event.pointerId) return;
    gesture.current = null;
    if (cancelled) editing.setDraft(null);
    else editing.commit(drag.piece, position(event, drag));
    if (scene.current.hasPointerCapture(event.pointerId)) scene.current.releasePointerCapture(event.pointerId);
  }
  function keyMove(event, piece, resize = false) {
    const direction = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] }[event.key];
    if (!direction) return;
    event.preventDefault();
    const [x, y, scale] = piece.placement;
    const [dx, dy] = direction;
    const step = event.shiftKey ? 10 : 2;
    editing.commit(piece, resize ? [x, y, scale + (dx - dy) * .05] : [x + dx * step, y + dy * step, scale]);
  }
  const selected = editing.selected;
  return <>
    <CampGroundShadows pieces={editing.pieces} stages={stages} prefix={shadowId}
      background={background} phase={phase} weather={weather}/>
    <div ref={scene} className="camp-fitting-inhabitants" onPointerMove={move}
    onPointerUp={e => finish(e, false)} onPointerCancel={e => finish(e, true)}
    onLostPointerCapture={e => { if (e.target === e.currentTarget) finish(e, true); }} onPointerDown={e => {
      if (e.target === e.currentTarget) editing.select('');
    }}>
    {editing.pieces.map(piece => <div key={piece.key} className="camp-fitting-object" data-part={piece.key}
      data-lit={['fire', 'light'].includes(piece.key) && stages[piece.key] > 0 || undefined}
      style={{...viewportFrame(piece.frame, device), zIndex: Math.round(piece.y * 10),
        '--camp-floor-cutout': shadowShape(piece, stages).floor ? `url(#${shadowId}-floor-${piece.id})` : undefined}}>
      {piece.item ? <RiveCampObject component={piece.item} stage={stages[piece.key]} paused={paused}
        label={piece.label + ' · ' + piece.item.stages[stages[piece.key]][1]}/> : <CampSprite kind="hero" paused={paused}/>}
      <button type="button" className="camp-fitting-grab" aria-label={'Переместить · ' + piece.label}
        aria-pressed={editing.selection === piece.key} onFocus={() => editing.select(piece.key)}
        onClick={() => editing.select(piece.key)} onPointerDown={e => start(e, piece, false)}
        onKeyDown={e => keyMove(e, piece)}/>
    </div>)}
    {selected && <div className="camp-fitting-selection" style={viewportFrame(selected.frame, device)}>
      <button type="button" className="camp-fitting-resize" aria-label={'Изменить размер · ' + selected.label}
        onPointerDown={e => start(e, selected, true)} onKeyDown={e => keyMove(e, selected, true)}>
        <span aria-hidden="true">↗</span>
      </button>
    </div>}
  </div>
  </>;
}

export function FittingPlacementControls({ editing }) {
  const piece = editing.selected;
  return <section className="camp-fitting-placement">
    <label>Расстановка
      <select value={editing.selection} onChange={e => editing.select(e.target.value)}>
        <option value="">Выбрать в сцене…</option>
        {editing.pieces.map(p => <option key={p.key} value={p.key}>{p.label}</option>)}
      </select>
    </label>
    {piece ? <>
      <label className="camp-fitting-scale">Размер <output>{Math.round(piece.placement[2] * 100)}%</output>
        <input type="range" min="25" max="250" step="1" aria-label="Размер выбранного предмета"
          value={Math.round(piece.placement[2] * 100)} onChange={e =>
            editing.commit(piece, [piece.placement[0], piece.placement[1], Number(e.target.value) / 100])}/>
      </label>
      <button type="button" onClick={() => editing.reset(piece)}>Вернуть на место</button>
    </> : <p>Перетащи предмет или Чуви. Потяни за угол рамки, чтобы изменить размер.</p>}
  </section>;
}
