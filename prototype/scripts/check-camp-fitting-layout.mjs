import assert from 'node:assert/strict';
import { chromium } from 'playwright';
import { CAMP_ART } from '../src/core/camp-art.js';
import { getOwnerCampPlacements } from '../src/core/camp-owner-layout.js';
import { moveSandboxLayout } from '../src/core/sandbox-placement.js';
import { getSandboxLayout, SANDBOX_DEVICES } from '../src/core/sandbox-scene-layout.js';

const url = new URL('/iframe.html?id=camp-backgrounds--fitting&viewMode=story', process.argv[2] ?? 'http://localhost:6006');
const device = SANDBOX_DEVICES.standard;
const layout = moveSandboxLayout(getSandboxLayout(device, { foodLayout: 'separate', growthStage: 'initial' }), getOwnerCampPlacements().standard);
const defaults = { hero: 'hero', shelter: 'tent', fire: 'kettle-fire', light: 'firefly-jar', garden: 'tomato-bed' };
const zones = { hero: 'hero', shelter: 'workshop', fire: 'fuel', light: 'provisions', garden: 'garden' };
const storage = 'chewy.camp-fitting.placements.v1';

function previousFrame(slot, id, [dx, dy, scale] = [0, 0, 1]) {
  const object = layout.objects.find(o => o.id === zones[slot]);
  const item = CAMP_ART.find(art => art.id === id);
  const width = item?.sceneWidth ?? object.frame[2];
  const height = item ? width / item.ratio : object.frame[3];
  const x = Math.max(width / 2 + 4, Math.min(386 - width / 2, object.foot[0] - (slot === 'fire' ? 28 : 0)));
  const y = object.foot[1] + (slot === 'light' ? 52 : 0);
  return [x + dx - width * scale / 2, y + dy - (item ? .96 : 1) * height * scale, width * scale, height * scale];
}

function close(a, b, reason) {
  assert.ok(a.length === b.length && a.every((v, i) => Math.abs(v - b[i]) < .1), reason + ': ' + a + ' vs ' + b);
}

const browser = await chromium.launch({ args: ['--enable-unsafe-swiftshader'] });
try {
  const page = await browser.newPage({ viewport: { width: 1280, height: 900 }, reducedMotion: 'reduce' });
  const read = () => page.locator('.camp-fitting-inhabitants').evaluate(scene => {
    const stage = scene.getBoundingClientRect();
    return Object.fromEntries([...scene.querySelectorAll('[data-part]')].map(el => {
      const rect = el.getBoundingClientRect(), slot = el.dataset.part;
      const frame = [(rect.x - stage.x) * 390 / stage.width, (rect.y - stage.y) * 844 / stage.height,
        rect.width * 390 / stage.width, rect.height * 844 / stage.height];
      const id = el.querySelector('[data-rive-asset]')?.dataset.riveAsset ?? 'hero';
      const shadow = document.querySelector('[data-shadow-for="' + id + '"] > ellipse');
      const tip = slot === 'hero' ? [.5, 1] : ['cx','cy'].map(key => Number(shadow.getAttribute(key)) / 100);
      return [slot, { id, frame, contact: [frame[0] + frame[2] * tip[0], frame[1] + frame[3] * tip[1]] }];
    }));
  });
  const choose = (label, value) => page.getByLabel(label, { exact: true }).selectOption(value);
  await page.goto(url.href);
  const start = await read();
  for (const [slot, id] of Object.entries(defaults)) close(start[slot].frame, previousFrame(slot, id), 'default ' + slot);

  // Simulate an owner returning with per-variant offsets saved by the previous version.
  const saved = { tent: [11, -25, .78], 'paper-lantern': [14, 43, 1.16], hero: [-22, 19, 1.3] };
  await page.evaluate(([k, v]) => localStorage.setItem(k, JSON.stringify(v)), [storage, saved]);
  await page.reload();
  const all = await read();
  close(all.shelter.frame, previousFrame('shelter', 'tent', saved.tent), 'old tent');
  close(all.hero.frame, previousFrame('hero', 'hero', saved.hero), 'old hero');
  await choose('Свет', 'paper-lantern');
  close((await read()).light.frame, previousFrame('light', 'paper-lantern', saved['paper-lantern']), 'old paper lantern');
  await choose('Укрытие', 'wagon');
  const wagon = (await read()).shelter;
  close(wagon.contact, all.shelter.contact, 'new shelter uses the same visible ground');
  close([wagon.frame[2]], [155 * .78], 'new shelter inherits current scale');
  await page.getByRole('button', { name: 'Переместить · Кибитка', exact: true }).press('Shift+ArrowRight');
  await choose('Стадия · Укрытие', '0');
  const moved = await read();
  close(moved.shelter.contact, [wagon.contact[0] + 10, wagon.contact[1]], 'manually moved shelter');

  const backgrounds = await page.getByLabel('Фон лагеря').locator('option').evaluateAll(options => options.map(o => o.value));
  assert.equal(backgrounds.length, 8);
  for (const id of [...backgrounds, ...backgrounds.toReversed()]) {
    await choose('Фон лагеря', id);
    await page.locator(`.camp-fitting-preview[data-background="${id}"][aria-busy="false"]`).waitFor();
    const current = await read();
    for (const slot of Object.keys(defaults)) close(current[slot].frame, moved[slot].frame, id + '/' + slot);
  }
  await choose('Укрытие', 'tent');
  close((await read()).shelter.frame, all.shelter.frame, 'stored tent takes precedence');
  await choose('Укрытие', 'branch-hut');
  close((await read()).shelter.contact, all.shelter.contact, 'unplaced shelter follows previous variant');
  await page.reload();
  await choose('Укрытие', 'wagon');
  close((await read()).shelter.frame, moved.shelter.frame, 'saved wagon after reload');
  console.log('PASS initial and saved frames, inherited visible contact and scale, stage change and 8 backgrounds in both directions.');
} finally {
  await browser.close();
}
