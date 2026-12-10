import assert from 'node:assert/strict';
import { chromium } from 'playwright';

const url = new URL('/iframe.html?id=camp-backgrounds--fitting&viewMode=story', process.argv[2] ?? 'http://localhost:6006');
const browser = await chromium.launch({ args: ['--enable-unsafe-swiftshader'] });
try {
  const page = await browser.newPage({ reducedMotion: 'reduce' });
  const pending = new Map();
  const requests = new Map();
  function hold(path) {
    let release;
    pending.set(path, new Promise(resolve => { release = resolve; }));
    return release;
  }
  await page.route('**/camp-svg/backgrounds/**', async route => {
    const path = new URL(route.request().url()).pathname;
    if (pending.has(path)) {
      requests.set(path, (requests.get(path) ?? 0) + 1);
      await pending.get(path);
    }
    await route.continue();
  });
  await page.goto(url.href);
  const picker = page.getByLabel('Фон лагеря', { exact: true });
  const scene = page.locator('.camp-fitting-preview');
  const visible = id => page.locator(`.camp-fitting-preview[data-background="${id}"][aria-busy="false"]`).waitFor();
  await picker.selectOption('02-grove');
  await visible('02-grove');
  const resident = await scene.locator('.camp-fitting-hero').elementHandle();

  const meadow = ['03-meadow.svg', 'details/03-meadow.svg', 'sky-masks/03-meadow.svg', 'ground-masks/03-meadow.svg']
    .map(file => '/camp-svg/backgrounds/' + file);
  const releases = meadow.map(hold);
  const requested = Promise.all(meadow.map(path => page.waitForRequest(r => new URL(r.url()).pathname === path)));
  await picker.selectOption('03-meadow');
  await requested;
  for (const release of releases) {
    assert.equal(await scene.getAttribute('data-background'), '02-grove', 'Keep the previous complete landscape until the last mask is ready');
    release();
  }
  await visible('03-meadow');
  const groundAlpha = await scene.locator('.camp-backdrop-base > .camp-prepared-plate > canvas').evaluate(canvas => {
    const ctx = canvas.getContext('2d');
    return ctx.getImageData(Math.floor(canvas.width / 2), Math.floor(canvas.height * .8), 1, 1).data[3];
  });
  assert.equal(groundAlpha, 255, 'The meadow already has painted ground when it becomes visible');
  for (const path of meadow) assert.equal(requests.get(path), 1, 'Showing the prepared scene must not restart ' + path);

  const lake = '/camp-svg/backgrounds/01-lake.svg';
  const releaseLake = hold(lake);
  const loadingLake = page.waitForRequest(r => new URL(r.url()).pathname === lake);
  await picker.selectOption('01-lake');
  await loadingLake;
  await picker.selectOption('08-conifers');
  await visible('08-conifers');
  releaseLake();
  await page.waitForLoadState('networkidle');
  assert.equal(await scene.getAttribute('data-background'), '08-conifers');
  assert(await resident.evaluate(node => node.isConnected), 'The resident stays mounted through every background change');
  console.log('PASS complete first frame, delayed SVGs and masks, and rapid background changes.');
} finally {
  await browser.close();
}
