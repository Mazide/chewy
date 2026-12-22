import assert from 'node:assert/strict';
import { chromium } from 'playwright';
import { DEMO_STORAGE_KEY, ONBOARDING_STORAGE_KEY } from '../src/core/demo-session.js';
import { waitForSession } from './lib/session-ui.mjs';

const origin = process.argv[2] ?? 'http://localhost:6006';
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1150, height: 1100 }, reducedMotion: 'reduce', timezoneId: 'Europe/London' });
page.setDefaultTimeout(10000);
const errors = [];
page.on('pageerror', error => errors.push(error.message));

const open = id => page.goto(origin + '/iframe.html?id=' + id + '&viewMode=story');
const button = name => page.getByRole('button', { name, exact: true });
const tap = name => button(name).click();
const heading = name => page.getByRole('heading', { name, exact: true });
const read = () => page.evaluate(key => JSON.parse(localStorage.getItem(key)), ONBOARDING_STORAGE_KEY);
const readMain = () => page.evaluate(key => localStorage.getItem(key), DEMO_STORAGE_KEY);
const invite = page.getByRole('region', { name: 'Первое фото еды' });
const reminders = page.getByRole('region', { name: 'Напоминания о фото' });
const reminderTap = name => reminders.getByRole('button', { name, exact: true }).click();
const reminderTime = reminders.getByLabel('Когда напомнить о фото?');
const today = () => tap('Открыть дневник еды за сегодня');
const closeToday = () => tap('Свернуть дневник');
// The products are tags under the piece; where each was learned from is written for a screen reader.
const products = metric => page.locator(`[data-meal-contribution="${metric}"] .record-tag`).allTextContents();

async function inspector() {
  if (await button('Инструменты пробы').isVisible()) await tap('Инструменты пробы');
}

async function reset() {
  await inspector();
  await tap('Начать знакомство заново');
  await tap('Сбросить и начать заново');
  await button('Попробовать на примере').waitFor();
}

async function introFits() {
  const phone = page.locator('.study-phone');
  const primary = phone.locator('.intro-story-footer .study-primary');
  assert.ok(await phone.evaluate(el => el.scrollWidth <= el.clientWidth + 1 && el.scrollHeight <= el.clientHeight + 1));
  const frame = await phone.boundingBox();
  const action = await primary.boundingBox();
  assert.ok(action.y >= frame.y && action.y + action.height <= frame.y + frame.height - 5, 'primary action clears the home indicator');
  assert.ok(action.x >= frame.x && action.x + action.width <= frame.x + frame.width, 'primary action fits phone width');
}

async function complete() {
  await inspector();
  await tap('Завершить анализ');
}

async function galleryMeal(label, title) {
  await tap('Добавить еду');
  await tap('Галерея');
  await tap('Выбрать фото: ' + label);
  await tap('Добавить фото · 1');
  await page.getByText('По этим снимкам разберём состав блюда.', { exact: true }).waitFor();
  await tap('Сохранить и разобрать');
  await complete();
  await page.locator('.camp-ready-result button').click();
  await heading(title).waitFor();
}

try {
  await page.clock.setFixedTime(new Date('2026-11-30T12:00:00Z'));
  await open('core-sandbox--all-screens');
  await waitForSession(page);
  await open('core-sandbox--welcome');
  await button('Попробовать на примере').waitFor();
  const baseline = await readMain();
  for (const size of ['compact', 'standard', 'large']) {
    await reset();
    await page.getByLabel('Размер телефона').selectOption(size);
    await introFits();
    await tap('Попробовать на примере');
    await heading('Коснись нута').waitFor();
    await introFits();
    for (const [food, ingredient] of [['Гарнир', 'carbs'], ['Овощи', 'plants'], ['Нут', 'protein']]) {
      await tap(food);
      assert.equal(await button(food).getAttribute('aria-pressed'), 'true');
      assert.equal((await read()).onboarding.ingredient, ingredient);
      const drawings = page.locator('.intro-comparison-stage img');
      assert.equal(await drawings.count(), 2);
      await drawings.evaluateAll(images => Promise.all(images.map(image => image.decode())));
      assert.ok(await drawings.evaluateAll(images => images.every(image => image.naturalWidth > 0)));
      await introFits();
    }
    assert.ok(await page.getByRole('status').getByText('В нуте есть белок.', { exact: false }).isVisible());
    if (size === 'compact') {
      await page.reload();
      await heading('Нут и палатка').waitFor();
      assert.equal(await button('Нут').getAttribute('aria-pressed'), 'true');
      await tap('Назад');
      await tap('Попробовать на примере');
      await heading('Нут и палатка').waitFor();
    }
    await tap('В свой лагерь');
    await invite.waitFor();
    const sample = await read();
    assert.deepEqual(sample.jobs, []);
    assert.deepEqual(sample.rewardEvents, []);
    assert.deepEqual(sample.creditedDays, []);
    assert.equal(sample.inventory.coins, 0);
    assert.equal(sample.onboarding.cameraPermission, 'ask');
    assert.equal(await readMain(), baseline);
  }

  await reset();
  await tap('Сразу в лагерь');
  await invite.getByRole('button', { name: 'Позже' }).click();
  await page.reload();
  await button('Зеркало').waitFor();
  assert.equal(await invite.count(), 0);
  await tap('Зеркало');
  const name = page.getByLabel('Имя друга', { exact: true });
  assert.equal(await name.inputValue(), '');
  await name.fill('Отменить');
  await tap('Отмена');
  await tap('Зеркало');
  assert.equal(await name.inputValue(), '');
  await name.fill('  Листик  ');
  await name.press('Enter');
  await page.reload();
  await tap('Зеркало');
  assert.equal(await name.inputValue(), 'Листик');
  await tap('Отмена');

  await today();
  const guide = page.locator('.journal-first-day-guide');
  await guide.locator('summary').click();
  for (const object of ['Палатка', 'Костёр', 'Корзинка', 'Ромашки']) {
    assert.ok(await guide.getByText(object, { exact: true }).isVisible(), object);
  }
  assert.equal(await reminders.count(), 0, 'sample never unlocks reminders');
  await closeToday();

  await galleryMeal('Завтрак', 'Овсянка с ягодами');
  assert.deepEqual(await products('carbs'), ['На фото: овсянка']);
  assert.deepEqual(await products('plants'), ['На фото: клубника', 'На фото: голубика']);
  assert.equal(await page.locator('[data-meal-contribution="fats"]').count(), 0);
  await tap('В лагерь');
  await today();
  await reminderTap('Позже');
  await reminderTap('Настроить напоминание о фото');
  await reminderTime.fill('09:30');
  await reminderTap('Отмена');
  assert.deepEqual((await read()).onboarding.reminders, { status: 'later', time: '18:00' });
  await reminderTap('Настроить напоминание о фото');
  await reminderTime.fill('12:15');
  await reminderTap('Дальше');
  await reminderTap('Не разрешать');
  assert.equal((await read()).onboarding.reminders.status, 'denied');
  await reminderTap('Настроить');
  await reminderTime.fill('19:45');
  await reminderTap('Дальше');
  await reminderTap('Разрешить');
  await page.reload();
  await today();
  assert.match(await reminders.innerText(), /19:45/);
  await reminderTap('Изменить время');
  await reminderTime.fill('20:10');
  await reminderTap('Сохранить');
  assert.deepEqual((await read()).onboarding.reminders, { status: 'on', time: '20:10' });
  await reminderTap('Выключить');
  assert.equal((await read()).onboarding.reminders.status, 'off');
  await closeToday();

  await galleryMeal('Обед', 'Овощи с гарниром');
  assert.equal(await page.locator('[data-meal-contribution="fats"]').count(), 0);
  const beforeEdit = await read();
  await tap('Уточнить результат');
  await tap('С оливковым маслом');
  await tap('Отправить уточнение');
  await complete();
  await page.locator('[data-meal-contribution="fats"]').waitFor();
  assert.deepEqual(await products('fats'), ['С твоих слов: оливковое масло']);
  const afterEdit = await read();
  assert.deepEqual(afterEdit.rewardEvents, beforeEdit.rewardEvents);
  assert.deepEqual(afterEdit.jobs.map(job => job.id), beforeEdit.jobs.map(job => job.id));
  await tap('В лагерь');
  await inspector();
  await tap('Следующий день');
  const morning = page.getByRole('region', { name: 'Новый день в лагере' });
  await morning.getByRole('button', { name: 'Понятно' }).click();
  await page.reload();
  await button('Зеркало').waitFor();
  assert.equal(await morning.count(), 0);
  assert.deepEqual((await read()).inventory, afterEdit.inventory);
  assert.deepEqual((await read()).creditedDays, afterEdit.creditedDays);
  await today();
  await tap('История еды · 30 ноября 2026 г.');
  await page.getByRole('button', { name: /Овсянка с ягодами/ }).click();
  await heading('Овсянка с ягодами').waitFor();
  assert.equal(await readMain(), baseline);

  await reset();
  await tap('Сразу в лагерь');
  await invite.getByRole('button', { name: 'Добавить еду' }).click();
  await tap('Открыть камеру');
  const permission = page.getByRole('dialog', { name: 'Разрешить доступ к камере?' });
  await permission.getByRole('button', { name: 'Не разрешать' }).click();
  assert.equal((await read()).onboarding.cameraPermission, 'denied');
  await tap('Выбрать из галереи');
  await tap('Выбрать фото: Завтрак');
  await tap('Добавить фото · 1');
  await tap('Сохранить и разобрать');
  assert.equal((await read()).rewardEvents.length, 1);
  await reset();
  assert.equal((await read()).onboarding.name, '');
  assert.deepEqual((await read()).entries, []);
  assert.equal(await readMain(), baseline);
  await open('deferred-intro--original-welcome');
  await button('Покажи, как это работает').waitFor();
  assert.deepEqual(errors, []);
  console.log('PASS first-day onboarding: three sizes, resume, sample isolation, mirror, meal and oil correction, reminders, camera refusal, new-day history, reset and legacy story');
} catch (error) {
  await page.screenshot({ path: '/tmp/chewy-first-day-failure.png' });
  console.error((await page.locator('body').innerText()).slice(0, 2600));
  throw error;
} finally {
  await browser.close();
}
