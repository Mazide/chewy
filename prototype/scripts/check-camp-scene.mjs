import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { chromium, webkit } from 'playwright';

// The story «B · В стиле Чуви» lays the camp out as chewy/chewyTests/CampSceneCases.json says.
// The app and `npm test` read the same file. After moving a piece, copy the measured rooms
// that this script prints into the file and into chewy/chewy/StoryArt/StoryDesign.json.
const origin = process.argv[2] ?? 'http://localhost:6006';
const cases = JSON.parse(readFileSync(new URL('../../chewy/chewyTests/CampSceneCases.json', import.meta.url), 'utf8'));
const browser = await (process.env.CHEWY_BROWSER === 'webkit' ? webkit : chromium).launch();

try {
  for (const { width, height, rooms, lights } of cases.screens) {
    const context = await browser.newContext({ viewport: { width, height }, isMobile: true, hasTouch: true, locale: 'ru-RU' });
    const page = await context.newPage();
    page.setDefaultTimeout(30000);
    await page.goto(`${origin}/iframe.html?id=${cases.story}&viewMode=story&args=${cases.args}`);
    await page.locator('[data-scene-object="fuel"]').waitFor();
    await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
    const measured = await page.evaluate(() => Object.fromEntries([...document.querySelectorAll('[data-scene-object]')].map(piece => {
      const box = piece.getBoundingClientRect();
      return [piece.dataset.sceneObject, [box.left, box.top, box.width, box.height].map(value => +value.toFixed(2))];
    })));
    const report = `${width} × ${height}: ${JSON.stringify(measured)}`;
    assert.deepEqual(Object.keys(measured).sort(), Object.keys(rooms).sort(), report);
    for (const [zone, room] of Object.entries(rooms)) {
      room.forEach((value, i) => assert.ok(Math.abs(value - measured[zone][i]) < .6, `${zone} moved. ${report}`));
    }
    // A light only decorates: Controls put it up in the middle of the clearing, behind the pieces.
    for (const [id, room] of Object.entries(lights)) {
      await page.goto(`${origin}/iframe.html?id=${cases.story}&viewMode=story&args=${cases.args};light:${id}`);
      await page.locator('[data-scene-object="fuel"]').waitFor();
      await page.waitForFunction(() => document.querySelector('.camp-decor img')?.complete);
      await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
      const box = await page.evaluate(() => document.querySelector('.camp-decor').getBoundingClientRect().toJSON());
      const light = [box.left, box.top, box.width, box.height].map(value => +value.toFixed(2));
      room.forEach((value, i) => assert.ok(Math.abs(value - light[i]) < .6, `${id} moved on ${width} × ${height}: ${light}`));
    }
    await context.close();
  }
  console.log('camp scene: the story lays the pieces out as the shared cases say');
} finally {
  await browser.close();
}
