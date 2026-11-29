const specs = [
  ['vegetable-spit', 'Овощи на вертеле', ['Пустой вертел', 'Овощи нанизаны', 'Овощи жарятся']],
  ['flatbread-hearth', 'Лепёшка на камне', ['Камень прогревается', 'Тесто на камне', 'Лепёшка готова']],
  ['kettle-fire', 'Чайник на крюке', ['Угли', 'Чайник нагревается', 'Вода закипела']],
  ['tripod-pot', 'Тренога с котелком', ['Угли', 'Похлёбка нагревается', 'Похлёбка кипит']],
  ['tomato-bed', 'Помидорная грядка', ['Рассада', 'Цветение', 'Спелые помидоры']],
  ['paper-lantern', 'Бумажный фонарик', ['Погашен', 'Слабый свет', 'Яркий свет']],
  ['branch-hut', 'Шалаш из веток', ['Каркас', 'Половина крыши', 'Крыша готова']],
  ['firefly-jar', 'Банка со светлячками', ['Пустая банка', 'Один светлячок', 'Четыре светлячка']],
  ['lettuce-bed', 'Листовой салат', ['Всходы', 'Молодые розетки', 'Зрелая грядка']],
  ['wagon', 'Кибитка', ['Открытые дуги', 'Тент наполовину', 'Тент натянут']],
  ['tent', 'Палатка', ['Разложена', 'Поднят вход', 'Собрана']],
  ['campfire', 'Костёр', ['Угли', 'Первое пламя', 'Разгорелся']],
  ['lantern', 'Фонарь', ['Погашен', 'Малый огонь', 'Яркий огонь']],
  ['daisies', 'Ромашки', ['Листья', 'Бутоны', 'Цветы']],
];
rive.RuntimeLoader.setWasmUrl('/hero-actions/vendor/rive.wasm');
rive.RuntimeLoader.setWasmFallbackUrl('/hero-actions/vendor/rive_fallback.wasm');
const entries = [];
const play = document.querySelector('#play');
let paused = matchMedia('(prefers-reduced-motion: reduce)').matches;
function playback() {
  play.textContent = paused ? 'Воспроизвести' : 'Пауза';
  for (const { player, ready } of entries) {
    if (!ready) continue;
    if (paused || document.hidden) player.pause();
    else player.play();
  }
}
play.onclick = () => { paused = !paused; playback(); };
document.addEventListener('visibilitychange', playback);
const params = new URLSearchParams(location.search);
const focus = params.get('asset');
const showFires = params.get('collection') === 'fires';
const focused = specs.find(([id]) => id === focus);
const fireIds = ['campfire', 'tripod-pot', 'kettle-fire', 'vegetable-spit', 'flatbread-hearth'];
const collection = showFires ? fireIds.map(id => specs.find(spec => spec[0] === id)) : specs;
const cards = focused ? focused[2].map((label, stage) => [...focused, stage]) : collection;
if (showFires) document.querySelector('h1').textContent = 'Походные костры';
if (focused) {
  document.body.classList.add('stage-row');
  document.querySelector('h1').textContent = focused[1];
}
for (const [id, name, labels, fixedStage] of cards) {
  const section = document.createElement('section');
  section.dataset.asset = id;
  section.innerHTML = '<h2></h2><canvas></canvas><nav></nav><p role="alert" hidden></p>';
  section.querySelector('h2').textContent = fixedStage === undefined ? name : labels[fixedStage];
  const canvas = section.querySelector('canvas');
  canvas.setAttribute('aria-label', name);
  document.querySelector('#cards').append(section);
  const board = id.split('-').map(word => word[0].toUpperCase() + word.slice(1)).join('');
  const entry = { ready: false, stage: fixedStage ?? (showFires || ['campfire', 'lantern'].includes(id) ? 2 : 0) };
  entries.push(entry);
  const buttons = (fixedStage === undefined ? labels : []).map((label, index) => {
    const button = document.createElement('button');
    button.textContent = label;
    button.disabled = true;
    button.setAttribute('aria-pressed', String(index === entry.stage));
    button.onclick = () => {
      entry.stage = index;
      player.viewModelInstance.number('stage').value = index;
      player.play(board);
      player.advanceAndReportChanges(1 / 60);
      player.advanceAndReportChanges(1 / 60);
      buttons.forEach((item, j) => item.setAttribute('aria-pressed', String(index === j)));
      if (paused) requestAnimationFrame(() => { if (paused) player.pause(); });
    };
    section.querySelector('nav').append(button);
    return button;
  });
  const player = new rive.Rive({
    src: id + '.riv', canvas, artboard: board, stateMachines: board, autoBind: true,
    autoplay: true, enableRiveAssetCDN: false,
    onLoad: () => queueMicrotask(() => {
      player.resizeDrawingSurfaceToCanvas();
      player.viewModelInstance.number('stage').value = entry.stage;
      player.advanceAndReportChanges(1 / 60);
      player.advanceAndReportChanges(1 / 60);
      entry.ready = true;
      buttons.forEach(b => { b.disabled = false; });
      playback();
    }),
    onLoadError: () => {
      const error = section.querySelector('[role=alert]');
      error.hidden = false;
      error.textContent = 'Не удалось загрузить ' + name.toLowerCase() + '.';
    },
  });
  entry.player = player;
  entry.resize = new ResizeObserver(() => { if (entry.ready) player.resizeDrawingSurfaceToCanvas(); });
  entry.resize.observe(canvas);
}
playback();
window.addEventListener('pagehide', () => entries.forEach(e => {
  e.resize.disconnect();
  e.player.cleanup();
}), { once: true });
