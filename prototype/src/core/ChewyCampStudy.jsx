import { useRef, useState } from 'react';
import { CHEWY_MODES, CHEWY_RIV, CHEWY_SVG, RiveChewy } from './RiveChewy';
import { ChewyWalkTrail, TRAIL_REPEAT } from './ChewyWalkTrail';
import walkCycles from '../../../content-pipeline/rive/chewy-camp/walk_cycles.json';
import clips from './camp-life.json';
import './chewy-camp-study.css';

const clip = clips.hero;
const referenceSpeeds = [0, 1, .6, 1.5];
const walks = Object.values(walkCycles.cycles);
const firstWalk = Math.min(...walks.map(cycle => cycle.action));
const statusLabels = {
  ready: 'Rive', loading: 'SVG · загрузка Rive', error: 'SVG · Rive недоступен',
  reduced: 'SVG · движение отключено',
};

export function ChewyCampStudy({ initialAction = 1 }) {
  const [action, setAction] = useState(() => Number.isInteger(initialAction) && CHEWY_MODES[initialAction] ? initialAction : 1);
  const [paused, setPaused] = useState(false);
  const [replay, setReplay] = useState(0);
  const [framing, setFraming] = useState('full');
  const [direction, setDirection] = useState(1);
  const [status, setStatus] = useState('loading');
  const reference = useRef(null);
  const lastFrame = useRef(0);
  const trail = useRef(null);
  const walk = walks.find(cycle => cycle.action === action);
  function moveTrail(seconds) {
    const distance = seconds * walkCycles.fps * walk.stride / walk.durationFrames;
    trail.current?.setAttribute('x', String(-(distance % TRAIL_REPEAT)));
  }
  function drawReference(seconds) {
    if (!reference.current) return;
    const speed = referenceSpeeds[action];
    const step = Math.floor(seconds * clip.fps * speed);
    const frame = action === 3 ? Math.min(step, clip.count - 1) : step % clip.count;
    lastFrame.current = frame;
    const col = frame % clip.columns, row = Math.floor(frame / clip.columns);
    reference.current.style.backgroundPosition = `${col * 100 / (clip.columns - 1)}% ${row * 100 / (Math.ceil(clip.count / clip.columns) - 1)}%`;
    const pulse = action === 2 ? .06 * (1 - Math.abs(2 * (seconds % 1) - 1)) : 0;
    reference.current.style.transform = `scale(${1 + pulse})`;
    reference.current.dataset.frame = frame;
  }
  const canPlay = status === 'ready' && action !== 0;
  const hasReference = action < referenceSpeeds.length;
  const detailFrame = canPlay ? lastFrame.current : 0;
  const showStill = framing === 'hands' && (paused || !canPlay);
  return <main className="chewy-camp-study" data-framing={walk ? 'full' : framing} data-walking={walk ? true : undefined}>
    <header>
      <h1>Движения Чуви</h1>
      <nav aria-label="Файлы Чуви"><a href={CHEWY_SVG}>Открыть SVG</a><a href={CHEWY_RIV} download>Скачать Rive</a></nav>
    </header>
    <div className="chewy-camp-study-controls">
      <label>Движение <select aria-label="Движение" value={action} onChange={event => {
        setAction(Number(event.target.value)); setPaused(false);
      }}>
        <optgroup label="Движения лагеря">{CHEWY_MODES.slice(0, referenceSpeeds.length).map((name, i) =>
          <option key={name} value={i}>{name}</option>)}</optgroup>
        <optgroup label="Новые жесты">{CHEWY_MODES.slice(referenceSpeeds.length, firstWalk).map((name, i) =>
          <option key={name} value={referenceSpeeds.length + i}>{name}</option>)}</optgroup>
        <optgroup label="Походки">{walks.map(cycle =>
          <option key={cycle.action} value={cycle.action}>{CHEWY_MODES[cycle.action]}</option>)}</optgroup>
      </select></label>
      {walk ? <div className="chewy-walk-direction" role="group" aria-label="Направление">
        <button type="button" aria-pressed={direction === -1} onClick={() => setDirection(-1)}>← Влево</button>
        <button type="button" aria-pressed={direction === 1} onClick={() => setDirection(1)}>Вправо →</button>
      </div> : <label>Масштаб <select aria-label="Масштаб" value={framing} onChange={event => setFraming(event.target.value)}>
        <option value="full">Весь Чуви</option><option value="hands">Руки крупно</option>
      </select></label>}
      <button type="button" disabled={!canPlay} onClick={() => setPaused(value => !value)}>
        {paused ? 'Продолжить' : 'Пауза'}
      </button>
      <button type="button" disabled={!canPlay} onClick={() => { setReplay(n => n + 1); setPaused(false); }}>Повторить</button>
    </div>
    <div className="chewy-camp-study-poses" data-solo={!hasReference || undefined}>
      {hasReference && <figure><figcaption>Исходные кадры</figcaption>
        <div className="chewy-camp-study-board"><div className="chewy-camp-study-artboard">
          <div ref={reference} className="chewy-camp-study-reference"
          role="img" aria-label="Чуви из исходного атласа" style={{ backgroundImage: `url(${clip.sheet})`,
            backgroundSize: `${clip.columns * 100}% ${Math.ceil(clip.count / clip.columns) * 100}%` }}>
            {showStill && <img key={detailFrame} alt="" className="chewy-camp-study-still"
              src={`/hero-vector-reference/reference/frame-${String(detailFrame).padStart(3, '0')}.png`}
              onLoad={event => { event.currentTarget.style.opacity = '1'; }} />}
          </div>
        </div></div>
      </figure>}
      <figure><figcaption aria-live="polite">{statusLabels[status]}</figcaption>
        <div className={walk ? 'chewy-walk-stage' : 'chewy-camp-study-board'} data-direction={walk ? direction : undefined}>
          {walk && <ChewyWalkTrail patternRef={trail}/>}
          <div className={walk ? 'chewy-walk-hero' : 'chewy-camp-study-artboard'}>
          <RiveChewy action={action} facing={walk ? direction : 1} paused={paused} replay={replay}
            onTime={walk ? moveTrail : hasReference ? drawReference : undefined} onStatus={setStatus}/>
        </div></div>
      </figure>
    </div>
  </main>;
}
