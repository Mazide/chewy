// The bag of provisions lives in the layer editor; the camp itself shows the day by its four pieces.
// Fresh context: visual previews must never change the owner's stored session.
import assert from 'node:assert/strict';
import { chromium } from 'playwright';
import { waitForSession } from './lib/session-ui.mjs';

const browser = await chromium.launch({ headless: true });
const context = await browser.newContext({ reducedMotion: 'reduce', timezoneId: 'Europe/London', viewport: { width: 1440, height: 1100 } });
const page = await context.newPage();
const errors = [];
page.on('pageerror', error => errors.push(error.message));
const origin = process.argv[2] ?? 'http://localhost:6006';
const url = `${origin}/iframe.html?id=core-sandbox--all-screens&viewMode=story`;
const editor = `${origin}/iframe.html?id=core-sandbox--camp-collage&viewMode=story`;
const key = 'chewy.demo-session.v1';
const button = name => page.getByRole('button', { name, exact: true });
// Every opened page marks the time it was last seen; the rest of the session is what must stay.
const read = async () => {
  const { lastSeenAt, ...session } = await page.evaluate(key => JSON.parse(localStorage.getItem(key)), key);
  assert.ok(lastSeenAt > 0);
  return session;
};
const bag = () => page.locator('.sandbox-phone [data-scene-object="provisions"]');
const stage = async expected => assert.equal(await bag().locator('[data-provisions-stage]').getAttribute('data-provisions-stage'), expected);
const inspector = async () => { if (await button('Инструменты пробы').isVisible()) await button('Инструменты пробы').click(); };
const contributions = async expected => {
  const actual = await page.locator('.sandbox-phone [data-camp-component]').evaluateAll(els => Object.fromEntries(els.map(el => [el.dataset.campComponent, el.dataset.dailyContribution === 'present'])));
  assert.deepEqual(actual, expected);
};
// A piece without food today stays at its first pose; a piece with food never falls below it.
const pose = metric => page.locator(`.sandbox-phone [data-camp-component="${metric}"]`).getAttribute('data-daily-stage').then(Number);
const empty = { protein: false, carbs: false, fats: false, plants: false };
const chooseFood = async name => {
  await button('Добавить еду').click();
  await button('Галерея').click();
  await button(`Выбрать фото: ${name}`).click();
  await button('Добавить фото · 1').click();
};
const submit = async () => {
  // The sandbox answers with a random plate unless it is told to read this one.
  await inspector();
  await page.getByLabel('Ответ анализа', { exact: true }).selectOption({ label: 'Готовый результат' });
  await button('Сохранить и разобрать').click();
  await button('Добавить еду').waitFor();
  await button('Завершить анализ').click();
};
try {
  await page.clock.install({ time: new Date('2026-11-02T12:00:00Z') });
  await page.goto(url); await waitForSession(page);
  await contributions(empty);
  assert.equal(await page.locator('.sandbox-phone [data-scene-object="log"]').count(), 0);
  assert.equal(await page.locator('.sandbox-phone [data-scene-object="light"]').count(), 0);
  for (const [zone, metric] of Object.entries({ workshop: 'protein', fuel: 'carbs', provisions: 'fats', garden: 'plants' }))
    assert.equal(await page.locator(`.sandbox-phone [data-scene-object="${zone}"]`).getAttribute('data-camp-component'), metric);
  for (const metric of Object.keys(empty)) assert.equal(await pose(metric), 0, `${metric} rests before the first meal`);
  const noFood = await read();

  await page.goto(editor); await bag().waitFor(); await stage('resting');
  const preview = page.getByLabel('Наполнение припасов', { exact: false });
  for (const value of ['resting', 'first', 'stocked', 'full', 'extra']) {
    await preview.selectOption(value); await stage(value);
    assert.deepEqual(await read(), noFood, 'preview never changes the session');
    assert.equal(await bag().locator('.camp-provisions').evaluate(el => getComputedStyle(el).filter), 'none');
  }
  await preview.selectOption('auto'); await stage('resting');
  for (const device of ['compact', 'standard', 'large']) {
    await page.getByLabel('Размер экрана').selectOption(device);
    for (const campStage of ['initial', 'developed']) {
      await page.getByLabel('Стадия лагеря').selectOption(campStage);
      const phone = await page.locator('.sandbox-phone').boundingBox();
      const frame = await bag().boundingBox();
      assert.ok(frame.x >= phone.x && frame.x + frame.width <= phone.x + phone.width);
      assert.ok(frame.y >= phone.y && frame.y + frame.height <= phone.y + phone.height);
      // Scene layers deliberately ignore pointer events; inspect painted overlap
      // in the six screenshots rather than attempting a hit test on the art.
      assert.ok(await bag().isVisible());
      await page.locator('.sandbox-phone').screenshot({ path: `/tmp/chewy-provisions-${device}-${campStage}.png` });
    }
  }

  await page.goto(url); await waitForSession(page);
  assert.deepEqual(await read(), noFood, 'the editor leaves the session as it was');
  await chooseFood('Завтрак'); await submit();
  await contributions({ ...empty, carbs: true, plants: true });
  assert.equal(await pose('fats'), 0, 'breakfast without fats leaves the lamp unlit');
  const breakfast = await read();
  await chooseFood('Обед');
  await button('Детали').click();
  await page.getByLabel('Что осталось за кадром?').fill('С оливковым маслом');
  await button('Закрыть детали').click();
  await submit();
  await contributions({ protein: true, carbs: true, fats: true, plants: true });
  const completed = await read();
  assert.equal(completed.jobs.length, breakfast.jobs.length + 1);
  const fed = {}; for (const metric of Object.keys(empty)) fed[metric] = await pose(metric);
  assert.ok(Object.values(fed).some(value => value > 0), 'two meals move the camp');
  const poses = async expected => { for (const metric of Object.keys(empty)) assert.equal(await pose(metric), expected[metric], metric); };
  await page.locator('.sandbox-phone').screenshot({ path: '/tmp/chewy-provisions-fed.png' });
  await button('Рюкзак').click(); await button('Моё').waitFor();
  await button('В лагерь').click(); await poses(fed);
  assert.deepEqual((await read()).inventory, completed.inventory);
  await page.reload(); await waitForSession(page); await poses(fed);
  assert.deepEqual((await read()).jobs, completed.jobs);
  await inspector(); await button('Следующий день').click();
  await contributions(empty);
  for (const metric of Object.keys(empty)) assert.equal(await pose(metric), 0, `${metric} starts the new day anew`);
  const nextDay = await read();
  assert.deepEqual(nextDay.inventory, completed.inventory);
  assert.deepEqual(nextDay.jobs, completed.jobs);
  assert.deepEqual(nextDay.rewardEvents, completed.rewardEvents);

  await page.goto(editor);
  const movableBag = page.getByRole('button', { name: 'Переместить: Припасы. Можно двигать стрелками.', exact: true });
  await movableBag.waitFor();
  const placementKey = 'chewy.sandbox.placement.v1.growth.v1.separate';
  const placements = () => page.evaluate(key => JSON.parse(localStorage.getItem(key)).devices.standard, placementKey);
  const beforeMove = await placements();
  await movableBag.press('ArrowRight');
  const afterMove = await placements();
  assert.equal(afterMove.provisions[0], beforeMove.provisions[0] + 2);
  assert.deepEqual(afterMove.backpack, beforeMove.backpack);
  assert.equal(await page.locator('[data-scene-object="log"], .camp-log').count(), 0);
  assert.equal(await page.getByRole('button', { name: /Бревно/ }).count(), 0);
  assert.equal(await page.getByRole('checkbox', { name: /Бревно/ }).count(), 0);
  await page.reload(); await movableBag.waitFor();
  assert.deepEqual((await placements()).provisions, afterMove.provisions);
  assert.equal(await page.locator('[data-scene-object="log"]').count(), 0);
  await page.getByLabel('Наполнение припасов', { exact: false }).selectOption('extra');
  await stage('extra');
  await button('Сбросить этот экран').click();
  assert.deepEqual(await placements(), beforeMove, 'reset restores the current camp composition');
  assert.deepEqual((await read()).inventory, completed.inventory);
  assert.deepEqual(errors, []);
  console.log('PASS: four daily zones, five manual previews without session writes, three phones/two camp stages, food/reload/day reset, inventory and rewards preserved, editable placement persists separately from navigation.');
} finally { await browser.close(); }
