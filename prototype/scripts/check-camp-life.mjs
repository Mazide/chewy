// The drawn sprites of the camp: the tent and the fire of the layer editor, the cloud over the camp.
import assert from 'node:assert/strict';
import { chromium } from 'playwright';

const origin = process.argv[2] ?? 'http://localhost:6006';
const browser = await chromium.launch({ headless: true });
const errors = [];
try {
  const context = await browser.newContext({ viewport: { width: 1440, height: 1100 } });
  const page = await context.newPage();
  page.on('pageerror', error => errors.push(error.message));
  page.on('response', response => { if (response.status() >= 400) errors.push(`${response.status()} ${response.url()}`); });
  const button = name => page.getByRole('button', { name, exact: true });
  const sprite = kind => page.locator(`.sandbox-phone [data-camp-sprite=${kind}]`);

  await page.goto(`${origin}/iframe.html?id=core-sandbox--camp-collage&viewMode=story`);
  // The editor holds every sprite still while its pieces can be dragged.
  await sprite('tent').waitFor();
  const frames = () => page.locator('.sandbox-phone [data-camp-sprite]').evaluateAll(all => all.map(el => el.dataset.frame));
  const held = await frames(); await page.waitForTimeout(600);
  assert.deepEqual(await frames(), held, 'Dragging holds the sprites still');
  await page.getByLabel('Перетаскивать предметы и кнопки').uncheck();
  for (const kind of ['tent', 'fire']) {
    await sprite(kind).scrollIntoViewIfNeeded();
    const initial = await sprite(kind).getAttribute('data-frame');
    await page.waitForFunction(({ kind, initial }) => document.querySelector(`.sandbox-phone [data-camp-sprite=${kind}]`).dataset.frame !== initial, { kind, initial });
    const painted = await sprite(kind).evaluate(canvas => {
      const { data } = canvas.getContext('2d').getImageData(0, 0, canvas.width, canvas.height);
      let solid = 0, clear = 0;
      for (let index = 3; index < data.length; index += 4) if (data[index] > 200) solid++; else if (data[index] === 0) clear++;
      return { solid, clear };
    });
    assert.ok(painted.solid > 0 && painted.clear > 0, `${kind} is painted on a transparent canvas`);
  }
  for (const size of ['compact', 'standard', 'large']) {
    await page.getByLabel('Размер экрана').selectOption(size);
    const phone = await page.locator('.sandbox-phone').boundingBox();
    const fire = await page.locator('.sandbox-phone [data-growth-motion=fuel]').boundingBox();
    assert.ok(fire.x >= phone.x && fire.x + fire.width <= phone.x + phone.width, `The fire fits the ${size} phone`);
    assert.ok(fire.y >= phone.y && fire.y + fire.height <= phone.y + phone.height);
    // The tent of the owner's layout leans over the left edge.
    const tent = await page.locator('.sandbox-phone [data-growth-motion=workshop]').boundingBox();
    assert.ok(tent.x + tent.width - phone.x > tent.width / 2, `Most of the tent is on the ${size} phone`);
  }
  await page.emulateMedia({ reducedMotion: 'reduce' });
  await page.waitForFunction(() => [...document.querySelectorAll('[data-growth-motion] canvas')].every(el => el.dataset.frame === '0'));
  await page.screenshot({ path: '/tmp/chewy-camp-life-gallery.png', fullPage: true });

  await page.goto(`${origin}/iframe.html?id=core-sandbox--all-screens&viewMode=story`);
  const cloud = page.locator('.camp-life-cloud');
  await cloud.waitFor();
  const drift = () => cloud.evaluate(el => getComputedStyle(el).animationName);
  assert.equal(await drift(), 'none', 'Reduced motion stops the cloud');
  await page.emulateMedia({ reducedMotion: 'no-preference' });
  const at = () => cloud.evaluate(el => el.getBoundingClientRect().x);
  const before = await at(); await page.waitForTimeout(500);
  assert.notEqual(await at(), before, 'The cloud drifts');
  await page.emulateMedia({ reducedMotion: 'reduce' });
  await page.screenshot({ path: '/tmp/chewy-camp-life-main.png', fullPage: true });
  assert.equal(await page.locator('.camp-life').evaluate(el => getComputedStyle(el).pointerEvents), 'none');
  await button('Добавить еду').click();
  await button('Сфотографировать еду').waitFor();
  assert.deepEqual(errors, []);
  console.log('PASS: tent and fire sprites, alpha rendering, hold while editing, three phones, drifting cloud, reduced motion, taps through the overlay, no browser errors');
  await context.close();
} finally { await browser.close(); }
