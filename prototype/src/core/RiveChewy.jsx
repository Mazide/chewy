import { useEffect, useRef, useState } from 'react';
import { loadRiveAsset, loadRiveRuntime } from './rive-runtime';
import './rive-chewy.css';

export const CHEWY_SVG = '/camp-svg/chewy/chewy.svg';
export const CHEWY_RIV = '/chewy-camp/chewy.riv';
export const CHEWY_MODES = [
  'Покой', 'В лагере', 'Ест', 'Радуется',
  'Кивает', 'Качает головой', 'Оглядывается', 'Прислушивается', 'Смотрит на небо',
  'Встаёт на цыпочки', 'Подпрыгивает', 'Пританцовывает', 'Кланяется', 'Шагает на месте',
  'Прогулочный шаг', 'Бодрый шаг', 'Крадётся',
];
const board = 'ChewyCamp';

export function RiveChewy({ action = 1, facing = 1, paused = false, replay = 0, onTime, onStatus }) {
  const canvas = useRef(null);
  const playback = useRef(null);
  const latest = useRef(null);
  latest.current = { action, facing, paused, replay, onTime };
  const [status, setStatus] = useState('loading');
  const [reduced, setReduced] = useState(() => matchMedia('(prefers-reduced-motion: reduce)').matches);
  useEffect(() => {
    const media = matchMedia('(prefers-reduced-motion: reduce)');
    const change = () => setReduced(media.matches);
    media.addEventListener('change', change);
    change();
    return () => media.removeEventListener('change', change);
  }, []);
  useEffect(() => { onStatus?.(reduced ? 'reduced' : status); }, [onStatus, reduced, status]);

  useEffect(() => {
    let player, input, facingInput, disposed = false, running = false, previousAction, previousReplay, previousFacing, elapsed = 0;
    setStatus('loading');
    latest.current.onTime?.(0);
    if (reduced) return;
    function sync() {
      if (!input || disposed) return;
      const { action, facing, paused, replay, onTime } = latest.current;
      const restart = action !== previousAction || replay !== previousReplay;
      if (restart || facing !== previousFacing) {
        if (restart) running = false;
        if (!running) player.play(board);
        if (restart && action === previousAction) {
          // Leave the one-shot before re-entering it, even from its held last pose.
          input.value = 0;
          player.advanceAndReportChanges(0);
        }
        if (facingInput) facingInput.value = facing;
        if (restart) input.value = action;
        player.advanceAndReportChanges(0);
        previousFacing = facing;
      }
      if (restart) {
        previousAction = action;
        previousReplay = replay;
        elapsed = 0;
        onTime?.(0);
      }
      running = !paused && !document.hidden && action !== 0;
      if (running) player.play(board);
      else {
        // Flush one paused draw so a later resume starts with a fresh clock.
        player.pause();
        player.stopRendering();
        player.startRendering();
      }
    }
    function fallback() {
      if (disposed) return;
      input = null;
      running = false;
      player?.stopRendering();
      setStatus('error');
      latest.current.onTime?.(0);
    }
    Promise.all([loadRiveRuntime(), loadRiveAsset(CHEWY_RIV)]).then(([rive, buffer]) => {
      if (disposed) return;
      player = new rive.Rive({
        canvas: canvas.current, buffer: buffer.slice(0), artboard: board, stateMachines: board,
        autoBind: true, autoplay: false, useOffscreenRenderer: true, enableRiveAssetCDN: false,
        shouldDisableRiveListeners: true, drawingOptions: rive.DrawOptimizationOptions.AlwaysDraw,
        layout: new rive.Layout({ fit: rive.Fit.Contain, alignment: rive.Alignment.Center }),
        onLoad: () => queueMicrotask(() => {
          if (disposed) return;
          input = player.viewModelInstance?.number('action');
          if (!input) { fallback(); return; }
          facingInput = player.viewModelInstance.number('facing');
          player.resizeDrawingSurfaceToCanvas();
          sync();
          setStatus('ready');
        }),
        onAdvance: event => {
          if (!disposed && running) {
            elapsed += event.data;
            latest.current.onTime?.(elapsed);
          }
        },
        onLoadError: fallback,
      });
    }).catch(fallback);
    playback.current = sync;
    const resize = new ResizeObserver(() => { if (input) player.resizeDrawingSurfaceToCanvas(); });
    resize.observe(canvas.current.parentElement);
    document.addEventListener('visibilitychange', sync);
    return () => {
      disposed = true;
      playback.current = null;
      resize.disconnect();
      document.removeEventListener('visibilitychange', sync);
      player?.cleanup();
    };
  }, [reduced]);

  useEffect(() => { playback.current?.(); }, [action, facing, paused, replay]);
  return <div className="rive-chewy" data-rive-status={reduced ? 'reduced' : status} data-chewy-action={action} data-facing={facing}
    role="img" aria-label={'Чуви · ' + CHEWY_MODES[action]}>
    <img src={CHEWY_SVG} alt="" />
    {!reduced && <canvas ref={canvas} aria-hidden="true" />}
  </div>;
}
