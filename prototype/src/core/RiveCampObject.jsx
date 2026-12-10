import { useEffect, useRef, useState } from 'react';
import { createPortal } from 'react-dom';
import artboardCrops from '../../../content-pipeline/rive/camp-svg-idles/artboard-crops.json';
import { loadRiveAsset, loadRiveRuntime } from './rive-runtime';
import './rive-camp-object.css';

const ignoreStatus = () => {};
// These four objects are visible on the first frame after navigating home.
// Bundle their small vector poses so their first paint needs no image decode.
const campPoseFiles = import.meta.glob(
  '../../../content-pipeline/art-review/camp-svg-v1/{tent,campfire,daisies,lantern}/*.svg',
  { eager: true, query: '?raw', import: 'default' },
);
const campPoses = Object.fromEntries(Object.entries(campPoseFiles).map(([path, svg]) => {
  const name = path.split('/').slice(-2).join('/');
  const start = svg.indexOf('>', svg.indexOf('<svg')) + 1;
  // These path drawings use descriptive group IDs, with no internal references.
  const paths = svg.slice(start, svg.lastIndexOf('</svg>')).replace(/\s+id="[^"]*"/g, '');
  return [name, { __html: paths }];
}));

export function RiveCampObject(props) {
  const { board, file = board.toLowerCase() } = props.component;
  return <CampObjectPlayer key={file + '/' + board} {...props}/>;
}

function CampObjectPlayer({ component, label, stage, paused = false, retry = 0, onStatus = ignoreStatus, placeholder, errorLayer }) {
  const { id, board, poses, file = board.toLowerCase() } = component;
  const canvas = useRef(null);
  const controller = useRef(null);
  const [reduced, setReduced] = useState(() => matchMedia('(prefers-reduced-motion: reduce)').matches);
  const [localRetry, setLocalRetry] = useState(0);
  const latest = useRef({ stage, paused, onStatus });
  latest.current = { stage, paused: paused || reduced, onStatus };
  const [error, setError] = useState('');
  const [painted, setPainted] = useState(false);
  useEffect(() => {
    const media = matchMedia('(prefers-reduced-motion: reduce)');
    const update = event => setReduced(event.matches);
    media.addEventListener('change', update);
    return () => media.removeEventListener('change', update);
  }, []);

  useEffect(() => {
    let disposed = false, player, loaded = false, staticPose = false, freezeNext = false;
    let previousStage = null, firstPaintFrame = null;
    setPainted(false); setError(''); latest.current.onStatus(id, 'loading');
    function apply(force = false) {
      if (!loaded || disposed) return;
      const { stage: next, paused: stopped } = latest.current;
      const still = stopped || document.hidden;
      if (still) {
        if (force || next !== previousStage || !staticPose) {
          freezeNext = false;
          player.pause(); player.stopRendering();
          // A standalone named pose flushes geometry while the state machine
          // is paused; this matches the verified three-state workshop.
          player.reset({ artboard: board, animations: poses[next], autoBind: true, autoplay: false });
          player.viewModelInstance.number('stage').value = next;
          staticPose = true; freezeNext = true;
          player.scrub(poses[next], 0); player.startRendering();
        }
      } else {
        freezeNext = false;
        if (staticPose) {
          player.reset({ artboard: board, stateMachines: board, autoBind: true, autoplay: false });
          player.viewModelInstance.number('stage').value = next;
          staticPose = false; player.play(board);
          player.advanceAndReportChanges(0); player.advanceAndReportChanges(1 / 60);
        } else {
          player.viewModelInstance.number('stage').value = next;
          player.play(board);
        }
        player.startRendering();
      }
      previousStage = next;
    }
    function fail(message) {
      if (disposed) return;
      loaded = false; setPainted(false); setError(message); latest.current.onStatus(id, 'error');
    }
    Promise.all([loadRiveRuntime(), loadRiveAsset(`/camp-idles/${file}.riv`)]).then(([rive, buffer]) => {
      if (disposed) return;
      player = new rive.Rive({ buffer: buffer.slice(0), canvas: canvas.current, artboard: board,
        stateMachines: board, autoBind: true, autoplay: false,
        // Reuse one WebGL context across the camp objects and screen changes.
        useOffscreenRenderer: true,
        enableRiveAssetCDN: false, shouldDisableRiveListeners: true,
        drawingOptions: rive.DrawOptimizationOptions.AlwaysDraw,
        layout: new rive.Layout({ fit: rive.Fit.Contain, alignment: rive.Alignment.Center }),
        onLoad: () => queueMicrotask(() => {
          if (disposed) return;
          if (!player.viewModelInstance?.number('stage')) { fail('Нет управления состоянием.'); return; }
          loaded = true; player.resizeDrawingSurfaceToCanvas(); apply(true);
          latest.current.onStatus(id, 'ready');
        }),
        onAdvance: () => {
          if (loaded && !disposed && firstPaintFrame === null) {
            // Rive draws after advancing. Keep the SVG visible through that first draw.
            firstPaintFrame = requestAnimationFrame(() => { if (loaded && !disposed) setPainted(true); });
          }
          if (freezeNext && player) { freezeNext = false; player.pause(); player.stopRendering(); }
        },
        onLoadError: () => fail('Не удалось открыть предмет.'),
      });
    }).catch(error => fail(error.message));
    controller.current = { apply };
    let resizeFrame = null;
    const resize = new ResizeObserver(() => {
      if (!loaded || disposed || resizeFrame !== null) return;
      resizeFrame = requestAnimationFrame(() => {
        resizeFrame = null;
        if (disposed || !loaded) return;
        // ResizeObserver also reports the initial size after Rive has painted.
        // Reassigning even the same canvas dimensions clears its pixels.
        const surface = canvas.current, bounds = surface.getBoundingClientRect();
        const dpr = window.devicePixelRatio || 1;
        if (surface.width === Math.floor(bounds.width * dpr) &&
            surface.height === Math.floor(bounds.height * dpr)) return;
        if (firstPaintFrame !== null) cancelAnimationFrame(firstPaintFrame);
        firstPaintFrame = null;
        setPainted(false);
        player.resizeDrawingSurfaceToCanvas();
        apply(true);
      });
    });
    // Rive writes the canvas's intrinsic size. Measure its independently sized
    // wrapper so that write cannot trigger another delivery for the same canvas.
    resize.observe(canvas.current.parentElement);
    const visibility = () => apply(true);
    document.addEventListener('visibilitychange', visibility);
    return () => {
      disposed = true; loaded = false; controller.current = null;
      if (firstPaintFrame !== null) cancelAnimationFrame(firstPaintFrame);
      if (resizeFrame !== null) cancelAnimationFrame(resizeFrame);
      resize.disconnect(); document.removeEventListener('visibilitychange', visibility); player?.cleanup();
    };
  }, [id, board, poses, file, retry, localRetry]);

  useEffect(() => { controller.current?.apply(); }, [stage, paused, reduced]);
  const crop = artboardCrops[file];
  const paths = campPoses[file + '/' + poses[stage] + '.svg'];
  const still = placeholder ?? (paths
    ? <svg className="meal-camp-still" aria-hidden="true" viewBox={crop.join(' ')} dangerouslySetInnerHTML={paths}/>
    : crop && <img className="meal-camp-still" alt=""
        src={`/camp-svg/${file}/${poses[stage]}.svg#svgView(viewBox(${crop.join(',')}))`}/>);
  const retryButton = error && <button className="meal-camp-object-error" aria-label={`${label}: загрузить снова`}
    title={error} onClick={() => setLocalRetry(value => value + 1)}>↻</button>;
  return <div className="meal-camp-rive" data-rive-asset={id} data-rive-stage={stage} data-rive-ready={painted}>
    {!painted && still}
    <canvas ref={canvas} aria-label={label} style={!painted && still ? { opacity: 0 } : undefined}/>
    {retryButton && errorLayer?.current ? createPortal(retryButton, errorLayer.current) : retryButton}
  </div>;
}
