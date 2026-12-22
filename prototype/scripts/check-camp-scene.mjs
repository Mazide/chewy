import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { chromium, webkit } from 'playwright';

// The story «B · В стиле Чуви» lays the camp out as chewy/chewyTests/CampSceneCases.json says,
// and «Путешествие · Живой лагерь» as its `stops` say at the first three stops, one of each variant.
// The app and `npm test` read the same file. After moving a piece, copy the measured rooms
// that this script prints into the file and into chewy/chewy/StoryArt/StoryDesign.json.
const origin = process.argv[2] ?? 'http://localhost:6006';
const cases = JSON.parse(readFileSync(new URL('../../chewy/chewyTests/CampSceneCases.json', import.meta.url), 'utf8'));
const browser = await (process.env.CHEWY_BROWSER === 'webkit' ? webkit : chromium).launch();

try {
  const measure = page => page.evaluate(() => Object.fromEntries([...document.querySelectorAll('[data-scene-object]')].map(piece => {
    const box = piece.getBoundingClientRect();
    return [piece.dataset.sceneObject, [box.left, box.top, box.width, box.height].map(value => +value.toFixed(2))];
  })));
  for (const { width, height, rooms, lights, stops, actions } of cases.screens) {
    const context = await browser.newContext({ viewport: { width, height }, isMobile: true, hasTouch: true, locale: 'ru-RU' });
    const page = await context.newPage();
    page.setDefaultTimeout(30000);
    await page.goto(`${origin}/iframe.html?id=${cases.story}&viewMode=story&args=${cases.args}`);
    await page.locator('[data-scene-object="fuel"]').waitFor();
    await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
    const measured = await measure(page);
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
    // A stop moves the fire, the pet and the garden by its variant; Chewy idles, the routine is off.
    for (const [index, expected] of stops.entries()) {
      await page.goto(`${origin}/iframe.html?id=${cases.journey.story}&viewMode=story&args=${cases.args};${cases.journey.args};scene:stop-${index + 1}`);
      await page.locator('[data-scene-object="fuel"]').waitFor();
      await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
      const at = await measure(page);
      const report = `stop ${index + 1} on ${width} × ${height}: ${JSON.stringify(at)}`;
      assert.deepEqual(Object.keys(at).sort(), Object.keys(expected).sort(), report);
      for (const [zone, room] of Object.entries(expected)) {
        room.forEach((value, i) => assert.ok(Math.abs(value - at[zone][i]) < .6, `${zone} moved. ${report}`));
      }
    }
    // While Chewy does something he and the pet stand where the activity puts them.
    for (const [key, expected] of Object.entries(actions)) {
      const [stop, fire, action] = key.split('/');
      const args = `${cases.args};${cases.journey.args.replace('action:idle', 'action:' + action)};scene:${stop};fire:${fire}`;
      await page.goto(`${origin}/iframe.html?id=${cases.journey.story}&viewMode=story&args=${args}`);
      await page.locator('[data-scene-object="fuel"]').waitFor();
      await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
      const at = await measure(page);
      const { inside, ...outside } = expected;
      if (action === 'rest') {
        // A hammock shows him in a window of its own: the box round the turned window.
        outside.inside = inside;
        at.inside = await page.evaluate(() => {
          const box = document.querySelector('.journey-inside').getBoundingClientRect();
          return [box.left, box.top, box.width, box.height].map(value => +value.toFixed(2));
        });
      } else if (inside) {
        // A shelter with a door draws him in its own picture: he looks out of it, or sleeps out of
        // sight. The app still shows both in the window, so the cases keep its box.
        const drawn = zone => page.locator(`[data-scene-object="${zone}"] .custom-chewy`).count();
        assert.deepEqual([await drawn('workshop'), await drawn('hero')], [action === 'sleep' ? 0 : 1, 0], key);
      }
      for (const [zone, room] of Object.entries(outside)) {
        room.forEach((value, i) => assert.ok(Math.abs(value - at[zone][i]) < .6, `${zone} moved in ${key} on ${width} × ${height}: ${at[zone]}`));
      }
    }
    await context.close();
  }
  console.log('camp scene: the story lays the pieces out as the shared cases say');
} finally {
  await browser.close();
}
