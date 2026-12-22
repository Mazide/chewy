// Exercise the photo picker, replacement, the note and the portion in the finished UI.
import assert from 'node:assert/strict';
import { mkdir } from 'node:fs/promises';
import { join } from 'node:path';
import { chromium, webkit } from 'playwright';

const origin = process.argv[2] ?? 'http://localhost:6006';
const engine = process.env.CHEWY_BROWSER === 'webkit' ? webkit : chromium;
const browser = await engine.launch();
const output = process.env.CHEWY_FLOW_ARTIFACTS;

async function run(viewport) {
  const context = await browser.newContext({ viewport, locale: 'ru-RU', timezoneId: 'Europe/London', reducedMotion: 'reduce', isMobile: true, hasTouch: true });
  const page = await context.newPage();
  page.setDefaultTimeout(9000);
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  const app = page.frameLocator('#mobile-app');
  const button = name => app.getByRole('button', { name, exact: true });
  const tap = name => button(name).click();
  const choose = label => tap('Выбрать фото: ' + label);
  // The tools of a photo open in a sheet over the entry.
  const photoAction = async name => { await tap('Действия со снимком'); await tap(name); };
  const picture = name => app.getByRole('img', { name, exact: true });
  const onPhoto = async name => {
    await picture(name).waitFor();
    assert.equal(await button(name).getAttribute('aria-pressed'), 'true');
    assert.equal(await button('Действия со снимком').evaluate(el => el === document.activeElement), true);
  };
  // A failure is told on a sheet that scrolls, so its words must not stay behind the lower edge.
  const told = async alert => {
    await alert.waitFor();
    const words = await alert.boundingBox(), sheet = await app.locator('.record-page').boundingBox();
    assert.ok(words.y >= sheet.y - 1 && words.y + words.height <= sheet.y + sheet.height + 1, 'the whole failure is in sight');
  };
  // The keyboard takes the lower part of the screen. The app hears about that later than the shell around it, so wait for the app.
  const showKeyboard = async height => {
    await page.evaluate(() => {
      const inner = document.querySelector('#mobile-app').contentWindow;
      inner.shownHeight = 0;
      inner.addEventListener('resize', () => { inner.shownHeight = inner.innerHeight; });
    });
    await page.setViewportSize({ width: viewport.width, height });
    await page.waitForFunction(height => Math.abs(document.querySelector('#mobile-app').contentWindow.shownHeight - height) <= 1, height);
  };
  const snap = async name => {
    if (!output) return;
    const frame = page.frames().find(item => item.url().includes('/iframe.html'));
    await frame.evaluate(async () => {
      await document.fonts.ready;
      await Promise.all([...document.images].filter(img => img.getBoundingClientRect().width).map(img => img.decode()));
      await new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)));
    });
    const folder = join(output, String(viewport.width));
    await mkdir(folder, { recursive: true });
    await page.screenshot({ path: join(folder, name + '.png') });
  };
  try {
    await page.clock.install({ time: new Date('2026-11-30T12:00:00Z') });
    await page.goto(origin + '/mobile.html');
    await tap('Добавить еду'); await snap('camera-first');
    const sessionValue = () => app.locator('body').evaluate(() => JSON.parse(localStorage.getItem('chewy.demo-session.v1')));
    const untouched = await sessionValue();
    // Leaving the camera without a photo asks nothing and saves nothing, from the camp and from the diary.
    await tap('Вернуться в лагерь'); await button('Добавить еду').waitFor();
    await tap('Открыть дневник еды за сегодня');
    const diary = app.getByRole('dialog', {name:'Сегодня'});
    await diary.getByRole('button', {name:'Добавить еду'}).click(); await tap('Вернуться в дневник');
    await diary.waitFor(); await tap('Свернуть дневник');
    assert.deepEqual(await sessionValue(), untouched);
    await tap('Добавить еду');
    await tap('Галерея'); await button('Добавить фото').waitFor();
    assert.equal(await button('Добавить фото').isDisabled(), true);
    await snap('gallery');
    await choose('Завтрак'); await choose('Ужин');
    assert.equal(await button('Выбрать фото: Ужин').getAttribute('aria-pressed'), 'true');
    assert.equal(await button('Выбрать фото: Завтрак').locator('b').innerText(), '1');
    assert.equal(await button('Выбрать фото: Ужин').locator('b').innerText(), '2');
    await button('Добавить фото · 2').waitFor(); await snap('gallery-selected');
    const firstChoice = button('Выбрать фото: Завтрак'), secondChoice = button('Выбрать фото: Ужин');
    assert.equal(await firstChoice.getAttribute('aria-description'), 'Фото 1 в записи · обложка');
    assert.equal(await secondChoice.getAttribute('aria-description'), 'Фото 2 в записи');
    await choose('Завтрак'); assert.equal(await firstChoice.getAttribute('aria-description'), null);
    await choose('Завтрак'); assert.equal(await secondChoice.getAttribute('aria-description'), 'Фото 1 в записи · обложка');
    assert.equal(await firstChoice.locator('b').innerText(), '2');
    await choose('Ужин'); await tap('Добавить фото · 1');
    await tap('Ещё из галереи'); await app.getByRole('heading', { name: 'Ещё фото этого блюда' }).waitFor(); await choose('Завтрак'); await snap('gallery-more');
    assert.equal(await firstChoice.locator('b').innerText(), '2');
    assert.equal(await firstChoice.getAttribute('aria-description'), 'Фото 2 в записи');
    await tap('Добавить фото · 1');
    await tap('Выйти из добавления');
    const draftExit = app.getByRole('dialog', { name: 'Сохранить блюдо?' });
    await draftExit.getByText('2 фото одного блюда').waitFor(); await snap('draft-exit');
    assert.equal(await draftExit.getByRole('button', { name: 'Продолжить съёмку' }).evaluate(el => el === document.activeElement), true);
    await tap('Продолжить съёмку');
    const thumbs = app.locator('.draft-thumbs button');
    assert.equal(await thumbs.count(), 2);
    await tap('Фото 1 из 2'); await picture('Фото 1 из 2').waitFor();
    await tap('Фото 2 из 2'); await picture('Фото 2 из 2').waitFor();
    await tap('Действия со снимком');
    const preview = await app.locator('.draft-print').boundingBox();
    const tools = await app.getByRole('dialog', { name: 'Действия со снимком' }).locator('.record-paper').boundingBox();
    assert.ok(preview.y + preview.height <= tools.y + 1, 'photo tools clear the picture');
    for (const action of ['Переснять', 'Заменить из галереи', 'Убрать фото']) {
      const box = await button(action).boundingBox();
      assert.ok(box.width >= 44 && box.height >= 44 && box.x >= 0 && box.x + box.width <= viewport.width && box.y + box.height <= viewport.height);
    }
    await snap('review-photo'); await page.keyboard.press('Escape'); await onPhoto('Фото 2 из 2');
    const firstId = await button('Фото 1 из 2').getAttribute('data-photo-id');
    const secondId = await button('Фото 2 из 2').getAttribute('data-photo-id');
    await photoAction('Заменить из галереи'); await choose('Ужин'); await tap('Вернуться к снимку');
    assert.equal(await button('Фото 2 из 2').getAttribute('data-photo-id'), secondId, 'cancel preserves original');
    await photoAction('Переснять'); await tap('Отменить пересъёмку');
    await onPhoto('Фото 2 из 2');
    await photoAction('Переснять'); await tap('Снять новый кадр');
    assert.notEqual(await button('Фото 2 из 2').getAttribute('data-photo-id'), secondId);
    await onPhoto('Фото 2 из 2');
    await photoAction('Заменить из галереи'); await choose('Завтрак'); await snap('gallery-replace');
    assert.equal(await firstChoice.locator('b').innerText(), '2');
    assert.equal(await firstChoice.getAttribute('aria-description'), 'Фото 2 в записи');
    await tap('Заменить снимок'); await onPhoto('Фото 2 из 2');
    assert.equal(await button('Фото 1 из 2').getAttribute('data-photo-id'), firstId);
    assert.equal(await thumbs.count(), 2);
    const draft = app.getByRole('region', { name: 'Перед отправкой' }), save = button('Сохранить и разобрать');
    const draftNote = app.getByLabel('Что осталось за кадром?', { exact: true });
    await draftNote.focus();
    const shortHeight = viewport.width === 320 ? 322 : 408;
    await showKeyboard(shortHeight);
    const doneBox = await save.boundingBox(), inputBox = await draftNote.boundingBox(), paper = await draft.boundingBox();
    assert.ok(doneBox.y >= 0 && doneBox.y + doneBox.height <= shortHeight + 1, 'saving remains above reduced viewport bottom');
    assert.ok(inputBox.y >= paper.y && inputBox.y + inputBox.height <= Math.min(paper.y + paper.height, doneBox.y), 'active note is visible above saving');
    await draftNote.fill('Ягоды сверху'); await tap('Порция: небольшая');
    await page.setViewportSize(viewport);
    // The note and the portion belong to the whole entry, whichever photo is on top.
    await tap('Фото 1 из 2'); await picture('Фото 1 из 2').waitFor();
    assert.equal(await draftNote.inputValue(), 'Ягоды сверху');
    assert.equal(await button('Порция: небольшая').getAttribute('aria-pressed'), 'true');
    await snap('details-filled');

    // The strip scrolls independently while the add actions remain in view.
    for (let i = 0; i < 3; i++) { await tap('Ещё фото этого блюда'); await tap('Снять ещё кадр'); }
    // Five photos leave room for one more: the gallery lets one be chosen, not two.
    await tap('Ещё из галереи');
    await choose('Ужин');
    assert.equal(await button('Выбрать фото: Обед').isDisabled(), true);
    assert.equal(await button('Выбрать фото: Завтрак').isDisabled(), true);
    await snap('gallery-last-place');
    await choose('Ужин'); assert.equal(await button('Выбрать фото: Обед').isDisabled(), false);
    await choose('Обед'); await tap('Добавить фото · 1');
    // Six photos fill the entry: there is nothing to add, the rule is said once and saving takes the row.
    const limit = app.getByText('В одной записи до 6 снимков.', { exact: true });
    await limit.waitFor(); await snap('photo-limit');
    assert.equal(await thumbs.count(), 6);
    assert.equal(await button('Ещё фото этого блюда').count(), 0);
    assert.equal(await button('Ещё из галереи').count(), 0);
    const saveBox = await save.boundingBox();
    assert.ok(saveBox.width > viewport.width * .8, 'saving takes the whole row of a full entry');
    // The strip lies on a sheet that scrolls by itself, so the sheet has to stay in place as well as the phone.
    const sideways = () => app.locator('.capture-phone, .draft-page .record-page').evaluateAll(items => items.map(el => [el.scrollWidth - el.clientWidth, el.scrollLeft]));
    assert.deepEqual(await sideways(), [[0, 0], [0, 0]], 'a long camera strip leaves the phone in place');
    await tap('Фото 5 из 6');
    const order = () => app.locator('.draft-page [data-photo-id]').evaluateAll(items => items.map(item => item.dataset.photoId));
    // A full entry still takes another photo in place of one it has.
    await limit.waitFor(); await snap('photo-limit-review');
    const beforeReplacement = await order();
    await photoAction('Заменить из галереи'); await choose('Завтрак'); await choose('Ужин');
    assert.equal(await button('Выбрать фото: Завтрак').getAttribute('aria-pressed'), 'false', 'a replacement is one photo');
    await tap('Заменить снимок'); await onPhoto('Фото 5 из 6');
    const afterReplacement = await order();
    assert.equal(afterReplacement.length, 6);
    assert.deepEqual(afterReplacement.filter((_, index) => index !== 4), beforeReplacement.filter((_, index) => index !== 4));
    assert.notEqual(afterReplacement[4], beforeReplacement[4]);
    const previous = await button('Фото 6 из 6').getAttribute('data-photo-id');
    const albumBeforeRemoval = await order();
    await photoAction('Убрать фото');
    await picture('Фото 5 из 5').waitFor();
    assert.equal(await app.locator('.draft-thumbs [aria-pressed="true"]').getAttribute('data-photo-id'), previous);
    const undo = button('Вернуть фото'); await undo.waitFor(); await snap('removed-photo');
    assert.deepEqual(await sideways(), [[0, 0], [0, 0]], 'only the album scrolls horizontally');
    assert.ok((await button('Выйти из добавления').boundingBox()).x >= 0);
    assert.equal(await undo.evaluate(el => document.activeElement === el), true);
    await undo.click(); assert.deepEqual(await order(), albumBeforeRemoval);
    await onPhoto('Фото 5 из 6');
    await photoAction('Убрать фото');
    for (const action of ['Ещё фото этого блюда', 'Ещё из галереи']) {
      const add = await button(action).boundingBox();
      assert.ok(add.x >= 0 && add.x + add.width <= viewport.width && add.y + add.height <= viewport.height);
    }
    for (let i = 0; i < 3; i++) await photoAction('Убрать фото');
    await picture('Фото 2 из 2').waitFor();
    await tap('Сохранить и разобрать');
    await button('Добавить еду').waitFor();
    const frame = page.frames().find(item => item.url().includes('/iframe.html'));
    const saved = await frame.evaluate(() => JSON.parse(localStorage.getItem('chewy.demo-session.v1')));
    assert.equal(saved.jobs.length, 1); assert.equal(saved.entries.length, 1); assert.equal(saved.rewardEvents.length, 1);
    assert.deepEqual(saved.jobs[0].photos.map(photo => photo.imageKey), ['breakfast', 'breakfast']);
    assert.equal(saved.jobs[0].notes, 'Ягоды сверху');
    assert.equal(saved.jobs[0].portion, 0);
    await page.clock.fastForward(21000);
    await app.locator('.camp-ready-result button').click(); await tap('Уточнить состав');
    const name = app.getByLabel('Название блюда', { exact: true }), note = app.getByLabel('Что уточнить?', { exact: true });
    await snap('correction'); await name.fill('');
    assert.equal(await button('Отправить уточнение').isDisabled(), true);
    await app.getByText('Введи название блюда', { exact: true }).waitFor();
    await name.fill('Овсянка с ягодами'); await note.focus();
    await showKeyboard(shortHeight);
    await note.fill('Соус отдельно');
    const send = button('Отправить уточнение'), sendBox = await send.boundingBox();
    assert.ok(sendBox.y >= 0 && sendBox.y + sendBox.height <= shortHeight + 1, 'correction can be sent with a short viewport');
    await send.click(); await page.setViewportSize(viewport);
    await app.getByText('Уточняем разбор', { exact: true }).waitFor();
    // Both pages name the dish, so the previous and the new result are told apart by what only they show.
    const previousRecord = app.getByRole('region', { name: 'Прежний разбор' }), contribution = app.getByRole('group', { name: 'Вклад этого блюда' });
    await tap('Открыть прежний разбор · Овсянка с ягодами'); await previousRecord.getByRole('heading', { name: 'Овсянка с ягодами' }).waitFor();
    await previousRecord.getByText('Правки ещё на разборе. Вклад этого блюда в лагерь пока прежний.', { exact: true }).waitFor(); await snap('previous-result');
    await tap('К уточнению'); await app.getByText('Уточняем разбор', { exact: true }).waitFor();
    await tap('Открыть прежний разбор · Овсянка с ягодами'); await page.clock.fastForward(21000);
    await contribution.waitFor();
    await app.getByText('Уточнение готово. Здесь обновлённый разбор.', { exact: true }).waitFor(); await snap('revision-ready');
    const pieces = () => app.locator('[data-meal-contribution]').evaluateAll(items => items.map(item => item.dataset.mealContribution));
    const confirmed = await pieces();
    await tap('В лагерь');
    const revised = await frame.evaluate(() => JSON.parse(localStorage.getItem('chewy.demo-session.v1')));
    assert.equal(revised.jobs.length, 1); assert.equal(revised.jobs[0].id, saved.jobs[0].id);
    assert.equal(revised.jobs[0].status, 'ready'); assert.equal(revised.jobs[0].result.notes, 'Соус отдельно');
    assert.deepEqual(revised.jobs[0].result.photos, saved.jobs[0].photos);
    assert.deepEqual(revised.rewardEvents, saved.rewardEvents);
    await tap('Открыть дневник еды за сегодня'); await diary.locator('.entry-note').click();
    await tap('Уточнить результат'); await tap('Фото 2 из 2'); await photoAction('Убрать фото');
    await tap('Отправить уточнение'); await tap('Открыть прежний разбор · Овсянка с ягодами');
    await app.getByRole('group', { name: 'Вклад до уточнения' }).waitFor(); assert.deepEqual(await pieces(), confirmed);
    await tap('Снимки · 2'); const previousAlbum = app.getByRole('dialog', { name: 'Снимки блюда «Овсянка с ягодами»' });
    await previousAlbum.getByRole('button', { name: 'Фото 2 из 2' }).click(); await page.clock.fastForward(21000);
    await previousAlbum.getByText('Фото 2 из 2', { exact: true }).waitFor();
    await tap('К разбору'); await app.getByText('Уточнение готово. Здесь обновлённый разбор.', { exact: true }).waitFor();
    assert.equal(await button('Снимки · 2').count(), 0);
    assert.equal(await button('Открыть снимок блюда').evaluate(el => el === document.activeElement), true);
    await tap('Открыть снимок блюда'); await previousAlbum.getByText('Фото 1 из 1', { exact: true }).waitFor();
    await tap('К разбору');
    await tap('В лагерь'); await tap('Добавить еду'); await tap('Галерея'); await choose('Завтрак'); await tap('Добавить фото · 1');
    await tap('Ещё фото этого блюда'); await tap('Снять ещё кадр'); await tap('Выйти из добавления');
    await draftExit.getByRole('button', { name: 'Сохранить и разобрать' }).click();
    await button('Добавить еду').waitFor();
    const readSession = () => frame.evaluate(() => JSON.parse(localStorage.getItem('chewy.demo-session.v1')));
    const twoMeals = await readSession();
    assert.equal(twoMeals.jobs.length, 2); assert.equal(twoMeals.entries.length, 2); assert.equal(twoMeals.rewardEvents.length, 2);
    assert.deepEqual(twoMeals.jobs.at(-1).photos.map(photo => photo.imageKey), ['breakfast', 'breakfast']);
    await tap('Добавить еду'); await tap('Галерея'); await choose('Завтрак'); await choose('Ужин'); await tap('Добавить фото · 2');
    assert.equal(await app.locator('.draft-award').count(), 1, 'initial gallery batch gets one receipt');
    assert.equal(await app.getByRole('group', { name: 'Снимки одного приёма пищи' }).getByRole('button').count(), 2);
    assert.match(await picture('Фото 2 из 2').getAttribute('src'), /chicken[.]jpg$/);
    assert.equal(await button('Сохранить и разобрать').evaluate(el => document.activeElement === el), true);
    await tap('Выйти из добавления'); await draftExit.getByRole('button', { name: 'Выйти без записи' }).click();
    await button('Добавить еду').waitFor();
    const afterExit = await readSession();
    assert.deepEqual(afterExit.jobs, twoMeals.jobs); assert.equal(afterExit.rewardEvents.length, 3);
    await page.goto(origin + '/mobile.html?camera=denied'); await tap('Добавить еду');
    await app.getByRole('heading', { name: 'Камера недоступна' }).waitFor();
    assert.equal(await button('Сфотографировать еду').count(), 0); await snap('camera-unavailable');
    await tap('Выбрать из галереи'); await tap('Вернуться к добавлению');
    assert.equal(await button('Выбрать из галереи').evaluate(el => document.activeElement === el), true);
    await tap('Выбрать из галереи'); await choose('Завтрак'); await tap('Добавить фото · 1');
    await draft.waitFor(); await snap('gallery-draft');
    assert.equal(await button('Ещё фото этого блюда').count(), 0);
    const addGallery = button('Ещё из галереи'), sendGallery = button('Сохранить и разобрать');
    for (const action of [addGallery, sendGallery]) {
      const box = await action.boundingBox();
      assert.ok(box.width >= 44 && box.height >= 44 && box.x >= 0 && box.x + box.width <= viewport.width && box.y + box.height <= viewport.height + 1);
    }
    await addGallery.click(); await tap('К снимкам блюда');
    assert.equal(await addGallery.evaluate(el => el === document.activeElement), true);
    await addGallery.click(); await choose('Ужин'); await tap('Добавить фото · 1');
    await picture('Фото 2 из 2').waitFor(); const originalSecond = await button('Фото 2 из 2').getAttribute('data-photo-id');
    await tap('Действия со снимком'); assert.equal(await button('Переснять').count(), 0);
    await tap('Отмена'); await onPhoto('Фото 2 из 2');
    await photoAction('Заменить фото'); await choose('Завтрак'); await tap('Вернуться к снимку');
    assert.equal(await button('Фото 2 из 2').getAttribute('data-photo-id'), originalSecond);
    await onPhoto('Фото 2 из 2');
    await photoAction('Заменить фото'); await choose('Завтрак'); await tap('Заменить снимок');
    await onPhoto('Фото 2 из 2');
    assert.notEqual(await button('Фото 2 из 2').getAttribute('data-photo-id'), originalSecond);
    // Once a photo is replaced the gallery adds again.
    await addGallery.click(); await choose('Ужин');
    assert.equal(await secondChoice.getAttribute('aria-description'), 'Фото 3 в записи'); await tap('К снимкам блюда');
    await sendGallery.click(); await button('Добавить еду').waitFor(); await page.reload();
    await tap('Открыть дневник еды за сегодня');
    const galleryMeal = diary.locator('.entry-note');
    assert.equal(await galleryMeal.count(), 1); assert.match(await galleryMeal.getAttribute('aria-label'), /2 фото/);
    const stored = await galleryMeal.evaluate(() => ({
      gallery: JSON.parse(sessionStorage.getItem('chewy.gallery-preview.v1')),
      main: JSON.parse(localStorage.getItem('chewy.demo-session.v1')),
    }));
    assert.deepEqual(stored.main.jobs, afterExit.jobs); assert.deepEqual(stored.main.rewardEvents, afterExit.rewardEvents);
    assert.equal(stored.gallery.jobs.length, 1); assert.equal(stored.gallery.jobs[0].status, 'processing');
    assert.deepEqual(stored.gallery.jobs[0].photos.map(photo => [photo.source, photo.imageKey]), [['gallery', 'breakfast'], ['gallery', 'breakfast']]);
    assert.equal(stored.gallery.rewardEvents.length, 1);
    await page.clock.fastForward(21000); await galleryMeal.click(); await contribution.waitFor();
    await tap('Вернуться в дневник'); await diary.waitFor();
    await tap('Свернуть дневник'); await tap('Добавить еду'); await tap('Выбрать из галереи');
    await choose('Завтрак'); await tap('Добавить фото · 1'); await picture('Фото 1 из 1').waitFor();
    const galleryOnlyPhoto = await order();
    await photoAction('Убрать фото'); await app.getByRole('heading', {name:'Камера недоступна'}).waitFor();
    await undo.click(); assert.deepEqual(await order(), galleryOnlyPhoto);
    await tap('Выйти из добавления'); await tap('Выйти без записи');
    await page.goto(origin + '/mobile.html'); await tap('Добавить еду');
    await tap('Галерея'); await choose('Завтрак'); await tap('Добавить фото · 1');
    await tap('Ещё фото этого блюда'); await tap('Снять ещё кадр');
    await draftNote.fill('Ягоды отдельно');
    const draftBase = await sessionValue();
    const failWrite = field => app.locator('body').evaluate((_, field) => {
      const set = Storage.prototype.setItem;
      const count = JSON.parse(localStorage.getItem('chewy.demo-session.v1'))[field].length;
      Storage.prototype.setItem = function(key, value) {
        if (key === 'chewy.demo-session.v1' && JSON.parse(value)[field].length > count) {
          Storage.prototype.setItem = set;
          throw new DOMException('Simulated storage error', 'QuotaExceededError');
        }
        return set.call(this, key, value);
      };
    }, field);
    const failSubmission = () => failWrite('jobs');
    await failSubmission(); await tap('Сохранить и разобрать');
    const saveError = app.getByRole('alert').filter({hasText:'Блюдо ещё не сохранено'});
    await told(saveError); assert.equal(await app.getByRole('alert').count(), 1);
    assert.equal((await sessionValue()).jobs.length, draftBase.jobs.length); await snap('draft-save-failure');
    const trySave = button('Сохранить ещё раз');
    assert.equal(await trySave.getAttribute('aria-describedby'), await saveError.getAttribute('id'));
    assert.ok((await trySave.boundingBox()).y + (await trySave.boundingBox()).height <= viewport.height + 1);
    await button('Выйти из добавления').click({trial:true});
    assert.equal(await thumbs.count(), 2);
    await tap('Фото 1 из 2'); await saveError.waitFor(); await failSubmission(); await trySave.click();
    await saveError.waitFor(); await snap('review-save-failure');
    await tap('Выйти из добавления');
    const exitDialog = app.getByRole('dialog', {name:'Сохранить блюдо?'});
    await failSubmission(); await exitDialog.getByRole('button', {name:'Сохранить ещё раз'}).click();
    await exitDialog.getByRole('alert').getByText(/Снимки и детали остались здесь/).waitFor();
    await tap('Продолжить съёмку'); await trySave.click(); await button('Добавить еду').waitFor();
    await page.reload(); await tap('Открыть дневник еды за сегодня');
    const afterRetry = await sessionValue(); assert.equal(afterRetry.jobs.length, draftBase.jobs.length + 1);
    assert.deepEqual(afterRetry.rewardEvents, draftBase.rewardEvents);
    assert.deepEqual(afterRetry.entries, draftBase.entries);
    const justSaved = afterRetry.jobs.at(-1);
    assert.equal(justSaved.id, draftBase.entries.at(-1).id); assert.equal(justSaved.notes, 'Ягоды отдельно');
    assert.equal(justSaved.photos.length, 2); assert.equal(justSaved.status, 'processing');
    assert.equal(await app.locator('[data-meal-id="' + justSaved.id + '"]').count(), 1);
    await tap('Свернуть дневник'); await tap('Добавить еду'); await tap('Галерея'); await choose('Завтрак'); await tap('Добавить фото · 1');
    await picture('Фото 1 из 1').waitFor(); const initialPhoto = await order();
    await draftNote.fill('Завтрак в дороге'); await tap('Порция: большая');
    await photoAction('Убрать фото');
    await button('Сфотографировать еду').waitFor(); await snap('removed-last');
    assert.equal(await button('Сохранить и разобрать').count(), 0); assert.equal(await undo.evaluate(el => document.activeElement === el), true);
    const lastEntry = await sessionValue();
    // A note without a photo cannot be saved: leaving names what would be lost and keeps it by default.
    await tap('Вернуться в лагерь');
    const onlyDetails = app.getByRole('dialog', {name:'Выйти без деталей?'});
    await onlyDetails.getByText('Завтрак в дороге', {exact:true}).waitFor();
    await onlyDetails.getByText('Большая порция', {exact:true}).waitFor();
    assert.equal(await button('Продолжить добавление').evaluate(el => el === document.activeElement), true);
    assert.equal(await onlyDetails.getByRole('button').count(), 2); await snap('note-without-photo');
    await tap('Продолжить добавление');
    assert.equal(await button('Вернуться в лагерь').evaluate(el => el === document.activeElement), true);
    await undo.click();
    await picture('Фото 1 из 1').waitFor(); assert.deepEqual(await order(), initialPhoto); assert.equal(await undo.count(), 0);
    assert.equal(await button('Действия со снимком').evaluate(el => el === document.activeElement), true);
    assert.equal(await draftNote.inputValue(), 'Завтрак в дороге'); await tap('Сохранить и разобрать');
    await button('Добавить еду').waitFor(); const restoredMeal = await sessionValue();
    assert.deepEqual(restoredMeal.entries, lastEntry.entries); assert.deepEqual(restoredMeal.rewardEvents, lastEntry.rewardEvents);
    assert.equal(restoredMeal.jobs.at(-1).id, lastEntry.entries.at(-1).id); assert.equal(restoredMeal.jobs.at(-1).notes, 'Завтрак в дороге');
    assert.equal(restoredMeal.jobs.at(-1).portion, 2);
    assert.deepEqual(restoredMeal.jobs.at(-1).photos.map(photo => photo.id), initialPhoto);
    // A portion alone is asked about as well. Leaving keeps the reward of the photo and saves no meal.
    await tap('Добавить еду'); await tap('Сфотографировать еду'); await tap('Порция: небольшая'); await photoAction('Убрать фото');
    await tap('Вернуться в лагерь'); await onlyDetails.getByText('Небольшая порция', {exact:true}).waitFor(); await tap('Выйти без деталей');
    await button('Добавить еду').waitFor(); const leftDetails = await sessionValue();
    assert.deepEqual(leftDetails.jobs, restoredMeal.jobs); assert.equal(leftDetails.rewardEvents.length, restoredMeal.rewardEvents.length + 1);
    await tap('Добавить еду');
    await failWrite('entries'); await tap('Сфотографировать еду');
    const held = app.locator('.lens-live');
    const originalImage = await held.getAttribute('src');
    const addAgain = button('Добавить снова');
    await addAgain.waitFor(); assert.equal(await addAgain.evaluate(el => document.activeElement === el), true);
    assert.equal(await app.getByRole('alert').count(), 1); await snap('first-shot-write');
    assert.deepEqual((await sessionValue()).rewardEvents, leftDetails.rewardEvents);
    await tap('Переснять'); assert.equal(await app.getByRole('alert').count(), 0);
    assert.equal(await button('Сфотографировать еду').evaluate(el => el === document.activeElement), true);
    await failWrite('entries'); await tap('Сфотографировать еду');
    await failWrite('entries'); await addAgain.click();
    assert.equal(await held.getAttribute('src'), originalImage);
    assert.deepEqual((await sessionValue()).entries, leftDetails.entries);
    await addAgain.click(); await draft.waitFor();
    assert.equal(await picture('Фото 1 из 1').getAttribute('src'), originalImage);
    assert.equal(await button('Порция: обычная').getAttribute('aria-pressed'), 'true', 'a left portion does not reach the next entry');
    await draftNote.fill('Без соуса');
    await tap('Сохранить и разобрать'); await button('Добавить еду').waitFor();
    const savedShot = await sessionValue();
    assert.equal(savedShot.jobs.at(-1).notes, 'Без соуса'); assert.equal(savedShot.jobs.at(-1).photos[0].source, 'camera');
    assert.equal(savedShot.rewardEvents.length, leftDetails.rewardEvents.length + 1);
    await tap('Добавить еду'); await tap('Галерея'); await choose('Завтрак'); await choose('Ужин');
    await failWrite('entries'); await tap('Добавить фото · 2');
    const galleryRetry = button('Добавить снова · 2 фото');
    await galleryRetry.waitFor(); await told(app.getByRole('alert')); await snap('first-gallery-write');
    assert.equal(await app.getByRole('alert').count(), 1);
    assert.equal(await button('Выбрать фото: Ужин').getAttribute('aria-pressed'), 'true');
    await tap('Назад к камере'); assert.equal(await app.getByRole('alert').count(), 0);
    await tap('Галерея'); await choose('Завтрак'); await choose('Ужин');
    await failWrite('entries'); await tap('Добавить фото · 2');
    await choose('Ужин'); await choose('Завтрак');
    assert.ok(await button('Добавить фото').isDisabled()); await choose('Завтрак'); await choose('Обед');
    await failWrite('entries'); await galleryRetry.click(); assert.deepEqual((await sessionValue()).entries, savedShot.entries);
    await galleryRetry.click(); await tap('Сохранить и разобрать'); await button('Добавить еду').waitFor();
    const savedGallery = await sessionValue();
    assert.equal(savedGallery.jobs.length, savedShot.jobs.length + 1); assert.equal(savedGallery.rewardEvents.length, savedShot.rewardEvents.length + 1);
    assert.deepEqual(savedGallery.jobs.at(-1).photos.map(photo => [photo.source,photo.imageKey]), [['gallery','breakfast'],['gallery','meal']]);
    await tap('Открыть дневник еды за сегодня');
    const sentRow = diary.locator('[data-meal-id="' + savedGallery.jobs.at(-1).id + '"] .entry-note');
    assert.match(await sentRow.locator('.capture-notice-cover').getAttribute('src'), /breakfast[.]png/, 'the first photo is the cover');
    await sentRow.click(); await tap('Открыть отправленное фото 1 из 2');
    const sentAlbum = app.getByRole('dialog', {name:'Снимки блюда «Овсянка с ягодами»'});
    await sentAlbum.getByRole('button', {name:'Фото 2 из 2'}).click();
    await page.clock.fastForward(21000); await sentAlbum.getByText('Фото 2 из 2', {exact:true}).waitFor();
    assert.match(await sentAlbum.locator('figure img').getAttribute('src'), /meal[.]png/);
    await tap('К готовому разбору'); await contribution.waitFor();
    assert.equal(await button('Открыть снимок блюда').evaluate(el => el === document.activeElement), true);
    assert.match(await button('Открыть снимок блюда').locator('.record-cover').getAttribute('src'), /meal[.]png/);
    await tap('В лагерь'); await tap('Открыть дневник еды за сегодня');
    // The way back to the diary asks about a lone note too, and Escape keeps it.
    await diary.getByRole('button', {name:'Добавить еду'}).click(); await tap('Сфотографировать еду');
    await draftNote.fill('Соус отдельно'); await photoAction('Убрать фото'); await tap('Вернуться в дневник');
    await onlyDetails.getByText('Соус отдельно', {exact:true}).waitFor(); await page.keyboard.press('Escape');
    await onlyDetails.waitFor({state:'detached'});
    assert.equal(await button('Вернуться в дневник').evaluate(el => el === document.activeElement), true);
    await tap('Вернуться в дневник'); await onlyDetails.getByText('Соус отдельно', {exact:true}).waitFor();
    await tap('Выйти без деталей'); await diary.waitFor();
    const beforeAnother = await sessionValue(); assert.deepEqual(beforeAnother.jobs.map(job => job.id), savedGallery.jobs.map(job => job.id));
    await diary.getByRole('button', {name:'Добавить еду'}).click();
    await tap('Галерея'); await choose('Завтрак'); await tap('Добавить фото · 1');
    assert.equal(await draftNote.inputValue(), '', 'a left note does not reach the next entry');
    await tap('Ещё фото этого блюда'); await tap('Снять ещё кадр'); await tap('Сохранить и разобрать');
    await diary.waitFor();
    const another = await sessionValue();
    assert.equal(another.jobs.length, beforeAnother.jobs.length + 1);
    assert.equal(another.jobs.at(-1).photos.length, 2);
    assert.equal(another.rewardEvents.length, beforeAnother.rewardEvents.length + 1);
    const newJob = another.jobs.at(-1);
    const savedCard = diary.locator(`[data-meal-id="${newJob.id}"] .entry-note`);
    const pendingCard = diary.getByRole('button', {name:/2 фото, Овсянка с ягодами, Разбираем еду$/}).and(savedCard);
    await pendingCard.waitFor();
    assert.equal(await savedCard.count(), 1);
    assert.equal(await savedCard.getAttribute('data-status'), 'lens');
    assert.equal(await savedCard.locator('.entry-print img').count(), 2);
    assert.equal(await savedCard.evaluate(el => el === document.activeElement), true);
    const previousUnread = beforeAnother.jobs.filter(job => job.status === 'ready' && !job.seen).map(job => job.id);
    assert.deepEqual(another.jobs.filter(job => job.status === 'ready' && !job.seen).map(job => job.id), previousUnread);
    await snap('diary-submitted');
    await page.reload(); await tap('Открыть дневник еды за сегодня');
    await pendingCard.waitFor();
    await page.clock.fastForward(21000); await diary.getByRole('button', {name:/Разбор готов/}).and(savedCard).waitFor();
    assert.equal(await savedCard.getAttribute('data-status'), 'star'); await savedCard.click();
    await contribution.waitFor();
    assert.equal(await app.locator('[data-meal-contribution="protein"]').count(), 0);
    await tap('Вернуться в дневник'); assert.equal(await savedCard.evaluate(el => el === document.activeElement), true);
    assert.deepEqual(errors, []);
    console.log('PASS', viewport.width, viewport.height, 'gallery selection and replacement, saved note and portion, camera denied, first-photo and draft write retries, pending reload and result');
  } finally { await context.close(); }
}
try {
  for (const viewport of [{ width: 320, height: 568 }, { width: 390, height: 844 }]) await run(viewport);
} finally { await browser.close(); }

