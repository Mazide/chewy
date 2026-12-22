// Exercise the finished mobile story in fresh browser contexts. Set
// CHEWY_FLOW_ARTIFACTS to save the screens from the same verified journey.
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { mkdir } from 'node:fs/promises';
import { join } from 'node:path';
import { chromium, webkit } from 'playwright';

const origin = process.argv[2] ?? 'http://localhost:6006';
const key = 'chewy.demo-session.v1';
const engine = process.env.CHEWY_BROWSER === 'webkit' ? webkit : chromium;
const browser = await engine.launch();
const output = process.env.CHEWY_FLOW_ARTIFACTS;
const button = (root, name) => root.getByRole('button', { name, exact: true });
const overlaps = (a, b) => a.x < b.x + b.width && b.x < a.x + a.width && a.y < b.y + b.height && b.y < a.y + a.height;
const focused = locator => locator.evaluate(el => el === document.activeElement);

// A built Storybook inlines small drawings, so a stage is known by its picture and not by its address.
const art = new URL('../../content-pipeline/art-review/chewy-style-v1/', import.meta.url);
const plain = svg => svg.trim().replace(/>\s+</g, '><').replace(/"/g, "'").replace(/\s+/g, ' ');
const drawings = new Map(['tent', 'campfire', 'provisions-basket', 'daisies'].flatMap(id => readdirSync(new URL(id, art)).map(file =>
  [plain(readFileSync(new URL(id + '/' + file, art), 'utf8')), id + '/' + file.replace('.svg', '')])));
const drawn = async images => (await images.evaluateAll(items => Promise.all(items.map(im => fetch(im.src).then(answer => answer.text())))))
  .map(svg => drawings.get(plain(svg)));

async function run(viewport) {
  const context = await browser.newContext({ viewport, locale: 'ru-RU', timezoneId: 'Europe/London', reducedMotion: 'reduce', hasTouch: true, isMobile: true });
  const page = await context.newPage();
  page.setDefaultTimeout(10000);
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  const app = page.frameLocator('#mobile-app');
  const frame = () => page.frames().find(item => item.url().includes('/iframe.html'));
  const read = () => frame().evaluate(key => JSON.parse(localStorage.getItem(key)), key);
  const tap = name => button(app, name).click();
  const journal = () => tap('Открыть дневник еды за сегодня');
  const close = () => tap('Свернуть дневник');
  const list = app.getByRole('list', { name: 'Еда сегодня' });
  const ready = () => app.locator('.camp-ready-result button');
  const cards = () => list.getByRole('listitem');
  // A row and the camp note show the dish and drawings; the name of the button says the rest.
  const note = card => card.locator('.entry-note');
  const told = async (locator, text) => assert.equal(await locator.getAttribute('aria-label'), text);
  const piece = metric => app.locator(`[data-meal-contribution="${metric}"]`);
  const rows = () => app.locator('[data-meal-contribution]').evaluateAll(items => items.map(el => el.dataset.mealContribution));
  const snap = async name => {
    assert.ok(await frame().evaluate(() => document.documentElement.scrollWidth <= innerWidth && document.documentElement.scrollHeight <= innerHeight), 'no page overflow at ' + name);
    if (!output) return;
    const dir = join(output, String(viewport.width));
    await mkdir(dir, { recursive: true });
    await frame().evaluate(async () => {
      await document.fonts.ready;
      await Promise.all([...document.images].filter(im => im.loading !== 'lazy' && im.getBoundingClientRect().width).map(im => im.decode()));
      await new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)));
    });
    await page.screenshot({ path: join(dir, name + '.png') });
  };
  const gallery = async label => {
    await tap('Галерея'); await tap('Выбрать фото: ' + label); await tap('Добавить фото · 1');
  };
  const reachable = async locator => {
    const box = await locator.boundingBox();
    assert.ok(box && box.height >= 44 && box.x >= 0 && box.y >= 0 && box.x + box.width <= viewport.width + 1 && box.y + box.height <= viewport.height + 1, 'touch control fits: ' + JSON.stringify(box));
    await locator.click({ trial: true });
  };
  const stages = () => app.locator('[data-camp-component]').evaluateAll(items =>
    Object.fromEntries(items.map(el => [el.dataset.campComponent, Number(el.dataset.dailyStage)])));
  // The marked object paints the ring itself, so read the box of its pseudo-element.
  const rings = () => app.locator('[data-meal-highlight]').evaluateAll(items => items.flatMap(el => {
    const box = el.getBoundingClientRect(), style = getComputedStyle(el, '::after');
    if (style.content === 'none' || !parseFloat(style.borderTopWidth)) return [];
    const [left, right, top, bottom] = ['left', 'right', 'top', 'bottom'].map(side => parseFloat(style[side]));
    return [{ metric: el.dataset.campComponent, x: box.x + left, y: box.y + top, width: box.width - left - right, height: box.height - top - bottom }];
  }));
  // The frame of the hero is taller than the drawing, so measure the drawing.
  const chewy = () => app.locator('[data-scene-object="hero"] .custom-chewy').evaluate(svg => {
    const boxes = [...svg.querySelectorAll('path:not(defs *, clipPath *, mask *)')].map(path => path.getBoundingClientRect());
    const x = Math.min(...boxes.map(box => box.left)), y = Math.min(...boxes.map(box => box.top));
    return { x, y, width: Math.max(...boxes.map(box => box.right)) - x, height: Math.max(...boxes.map(box => box.bottom)) - y };
  });
  // The basket stands in front of the corner of the tent, so compare their paint and not their boxes.
  const paintedOver = (...metrics) => frame().evaluate(metrics => {
    const [a, b] = metrics.map(metric => {
      const image = document.querySelector(`[data-camp-component="${metric}"] img`), box = image.getBoundingClientRect();
      const scale = Math.min(box.width / image.naturalWidth, box.height / image.naturalHeight);
      const width = image.naturalWidth * scale, height = image.naturalHeight * scale;
      const canvas = Object.assign(document.createElement('canvas'), { width: innerWidth, height: innerHeight }).getContext('2d');
      canvas.drawImage(image, box.x + (box.width - width) / 2, box.bottom - height, width, height);
      return canvas.getImageData(0, 0, innerWidth, innerHeight).data;
    });
    return a.some((value, i) => i % 4 === 3 && value > 20 && b[i] > 20);
  }, metrics);
  const reload = async () => {
    await page.reload();
    await button(app, 'Добавить еду').waitFor();
    await frame().waitForFunction(key => localStorage.getItem(key) && !document.querySelector('[role="alert"]'), key);
  };
  try {
    await page.clock.install({ time: new Date('2026-11-30T12:00:00Z') });
    await page.goto(origin + '/mobile.html'); await button(app, 'Добавить еду').waitFor();
    await journal(); await app.getByRole('heading', { name: 'Пока нет записей' }).waitFor();
    const today = app.getByRole('dialog', { name: 'Сегодня' });
    const firstAction = button(today, 'Добавить еду');
    assert.equal(await firstAction.count(), 1);
    assert.equal(await firstAction.evaluate(el => !!el.closest('.record-actions')), true);
    await reachable(firstAction);
    assert.equal(await cards().count(), 0); await snap('empty');
    const beforeFirst = await read();
    await firstAction.click(); await button(app, 'Сфотографировать еду').waitFor(); await tap('Вернуться в дневник');
    await firstAction.waitFor(); assert.deepEqual(await read(), beforeFirst);
    await firstAction.click(); await gallery('Ужин'); await tap('Сохранить и разобрать');
    await list.waitFor(); assert.equal(await cards().count(), 1);
    await told(note(cards()), '12:00 · 1 фото, Курица с картофелем, Разбираем еду');
    assert.equal(await note(cards()).getAttribute('data-status'), 'lens');
    assert.equal(await focused(note(cards())), true);
    await close();
    const pendingNotice = app.locator('.camp-meal-notice .entry-note');
    await told(pendingNotice, 'Разбираем еду, Курица с картофелем, 12:00, 1 фото');
    assert.match(await pendingNotice.innerText(), /^Курица с картофелем\s+Разбираем еду$/);
    await snap('camp-pending'); await pendingNotice.click();
    const status = app.locator('.record-status');
    await status.getByRole('heading', { name: 'Разбираем еду', exact: true }).waitFor();
    assert.equal(await status.getAttribute('data-pending'), 'true');
    assert.match(await app.locator('.record-heading').innerText(), /^Курица с картофелем\s+Запись в\s+12:00$/);
    const submittedPhoto = button(app, 'Открыть отправленное фото 1 из 1');
    assert.equal(await submittedPhoto.getAttribute('aria-description'), 'Фото сохранено');
    await reachable(submittedPhoto); await submittedPhoto.click();
    const submittedAlbum = app.getByRole('dialog', {name:'Снимки блюда «Курица с картофелем»'});
    await submittedAlbum.getByText('Фото 1 из 1', {exact:true}).waitFor(); await tap('К записи');
    assert.equal(await focused(submittedPhoto), true);
    const aboutRecord = button(app, 'Детали записи');
    await aboutRecord.click(); await reachable(button(app, 'Отменить разбор')); await tap('Закрыть детали');
    assert.equal(await focused(aboutRecord), true);
    await snap('waiting-detail');
    await tap('В лагерь');
    await journal(); assert.equal(await cards().count(), 1);
    await told(note(cards()), '12:00 · 1 фото, Курица с картофелем, Разбираем еду');
    await snap('pending'); await close();
    await page.clock.fastForward(21000);
    await ready().click(); assert.deepEqual(await rows(), ['protein']);
    const pictures = app.getByRole('group', { name: 'Вклад этого блюда' }).locator('img:not(.record-mark)');
    assert.equal(await piece('protein').getAttribute('aria-description'), 'белок. Разложена → Поднят вход. На фото: курица');
    assert.deepEqual(await drawn(pictures), ['tent/01-laid-out', 'tent/02-front-raised']);
    await snap('chicken'); await tap('В лагерь');
    assert.equal(await ready().count(), 0, 'viewed result dismissed');
    await page.clock.fastForward(60000);

    await journal(); await button(today, 'Добавить еду').click(); await gallery('Завтрак');
    const award = app.locator('.draft-award[role="status"]');
    await award.waitFor(); assert.equal(await award.textContent(), '+11 монет за запись');
    const afterFirstAngle = await read();
    assert.equal(afterFirstAngle.inventory.coins, 22);
    const extraAngle = button(app, 'Ещё фото этого блюда'), sendMeal = button(app, 'Сохранить и разобрать');
    const draft = app.getByRole('region', { name: 'Перед отправкой' });
    const group = draft.getByRole('group', { name: 'Снимки одного приёма пищи' });
    await draft.getByRole('img', { name: 'Фото 1 из 1', exact: true }).waitFor();
    await reachable(extraAngle); await reachable(sendMeal); await snap('camera');
    await extraAngle.click();
    assert.equal(await focused(button(app, 'Снять ещё кадр')), true);
    await reachable(button(app, 'Снять ещё кадр')); await snap('new-shot');
    const taken = button(app, 'К снимкам блюда');
    assert.equal(await taken.getAttribute('aria-description'), '1 фото');
    await taken.click(); await draft.getByRole('img', { name: 'Фото 1 из 1', exact: true }).waitFor();
    assert.equal(await group.count(), 0); assert.equal(await award.count(), 0);
    await extraAngle.click(); await tap('Снять ещё кадр'); await button(group, 'Фото 2 из 2').waitFor();
    assert.equal(await group.getByRole('button').count(), 2);
    await reachable(extraAngle); await reachable(sendMeal);
    assert.equal(await award.count(), 0); assert.equal((await read()).inventory.coins, 22);
    assert.deepEqual((await read()).rewardEvents, afterFirstAngle.rewardEvents);
    await snap('two-photos'); await tap('Сохранить и разобрать'); await list.waitFor();
    assert.equal(await cards().count(), 2);
    assert.equal(await focused(note(cards().first())), true);
    const submitted = await read();
    const breakfast = submitted.jobs.at(-1);
    assert.equal(breakfast.status, 'processing');
    assert.deepEqual(breakfast.photos.map(p => p.imageKey), ['breakfast', 'breakfast']);
    assert.equal(submitted.jobs.length, 2); assert.equal(submitted.entries.length, 2);
    assert.equal(submitted.rewardEvents.length, 2); assert.equal(submitted.creditedDays.length, 1);
    await reload(); assert.deepEqual((await read()).jobs, submitted.jobs);
    assert.equal(await app.locator('.reward-wallet-button strong').innerText(), '22 монеты');
    await journal(); assert.equal(await cards().count(), 2);
    const oats = list.locator('[data-meal-id="' + breakfast.id + '"]');
    await told(note(oats), '12:01 · 2 фото, Овсянка с ягодами, Разбираем еду');
    assert.equal(await oats.locator('[data-piece]').count(), 0);
    assert.equal(await oats.locator('.entry-print img').count(), 2);
    await close(); await page.clock.fastForward(21000); await ready().waitFor();
    assert.deepEqual(await stages(), { protein: 1, carbs: 1, fats: 0, plants: 1 });
    await reachable(ready());
    await told(ready(), 'Открыть разбор, Овсянка с ягодами, 12:01, 2 фото, Разбор готов');
    assert.equal(await ready().getAttribute('data-status'), 'star');
    assert.equal(await ready().locator('.entry-print img').count(), 2);
    assert.equal(await ready().locator('.entry-print b').innerText(), '2');
    const menu = ['map', 'backpack', 'mirror'].map(id => `[data-camp-control="${id}"]`);
    const basket = await app.locator('[data-camp-component="fats"]').boundingBox();
    assert.ok(basket.x >= 0 && basket.x + basket.width <= viewport.width && basket.y >= 0 && basket.y + basket.height < viewport.height);
    for (const selector of ['.camp-ready-result', '.sandbox-add-food', '.food-journal-summary', '[data-scene-object="hero"]', ...menu]) {
      assert.ok(!overlaps(basket, await app.locator(selector).boundingBox()), 'basket clears ' + selector);
    }
    if (viewport.width === 320) {
      for (const other of ['pet', 'fuel']) assert.ok(!overlaps(basket, await app.locator(`[data-scene-object="${other}"]`).boundingBox()), 'basket clears ' + other);
    }
    assert.equal(await paintedOver('fats', 'protein'), false, 'basket clears the tent');
    await snap('camp'); await journal();
    assert.equal(await cards().count(), 2); assert.equal(await oats.count(), 1);
    assert.equal(await cards().last().locator('.entry-print img').count(), 1);
    await told(note(oats), '12:01 · 2 фото, Овсянка с ягодами, Разбор готов, Костёр → первое пламя, Ромашки → бутоны');
    assert.deepEqual(await drawn(oats.locator('[data-piece]')), ['campfire/02-kindling', 'daisies/02-buds']);
    await told(note(cards().last()), '12:00 · 1 фото, Курица с картофелем, Разбор просмотрен, Палатка → поднят вход');
    const supplies = app.getByRole('group', { name: 'Запасы за день' }).getByRole('button');
    assert.deepEqual(await supplies.evaluateAll(els => els.map(el => [el.getAttribute('aria-label'), el.dataset.confirmed, el.getAttribute('aria-description')])), [
      ['Белок', 'true', 'Палатка · Поднят вход. курица'],
      ['Углеводы', 'true', 'Костёр · Первое пламя. овсянка'],
      ['Жиры', 'false', 'Корзинка · Пустая. Пока без подтверждённого вклада.'],
      ['Овощи и фрукты', 'true', 'Ромашки · Бутоны. клубника, голубика'],
    ]);
    assert.deepEqual(await drawn(supplies.locator('img')), ['tent/02-front-raised', 'campfire/02-kindling', 'provisions-basket/01-empty', 'daisies/02-buds']);
    const journalScroll = today.locator('.record-page');
    const scrollArea = await journalScroll.boundingBox();
    const lastSupply = await supplies.last().boundingBox();
    assert.ok(lastSupply.y + lastSupply.height <= scrollArea.y + scrollArea.height + 1, 'all four daily sources visible for two meals');
    for (const supply of await supplies.all()) await reachable(supply);
    await snap('today');
    await supplies.nth(0).click();
    const details = today.locator('.day-detail');
    assert.equal(await details.evaluate(el => el.previousElementSibling.classList.contains('day-grass')), true);
    assert.equal(await supplies.nth(0).getAttribute('aria-expanded'), 'true');
    assert.match(await details.innerText(), /^Палатка · белок\s+Поднят вход\s+курица$/);
    // The meals that gave nothing to the chosen object step back.
    const sources = list.locator('li:not([data-muted])');
    assert.equal(await sources.count(), 1); await note(sources).getByText('Курица с картофелем', { exact: true }).waitFor();
    assert.ok(await oats.evaluate(el => getComputedStyle(el).opacity) < .5);
    await snap('source-links'); await note(sources).click();
    await app.getByRole('heading', { name: 'Курица с картофелем' }).waitFor(); assert.deepEqual(await rows(), ['protein']);
    await tap('Вернуться в дневник'); await details.getByText('Палатка · белок', { exact: true }).waitFor();
    assert.equal(await sources.count(), 1); assert.equal(await focused(note(sources)), true);
    await supplies.nth(0).click(); assert.equal(await details.isHidden(), true); await supplies.nth(2).click();
    assert.match(await details.innerText(), /^Корзинка · жиры\s+Пустая\s+Пока без подтверждённого вклада[.]$/);
    assert.equal(await sources.count(), 0);
    await supplies.nth(2).click();
    const dayVerdict = today.locator('.day-verdict'), reason = today.locator('.day-reason');
    await dayVerdict.click();
    assert.equal(await reason.evaluate(el => el.previousElementSibling.matches('.day-verdict[aria-expanded="true"]')), true);
    assert.equal(await reason.innerText(), 'В записях есть белок, углеводы с клетчаткой, овощи и фрукты.');
    await dayVerdict.click(); assert.equal(await reason.count(), 0);
    assert.equal(await focused(dayVerdict), true);
    await close(); await ready().locator(':scope > .record-mark').click();
    await app.getByRole('heading', { name: 'Овсянка с ягодами' }).waitFor();
    assert.deepEqual(await rows(), ['carbs', 'plants']);
    assert.deepEqual(await drawn(pictures), ['campfire/01-embers', 'campfire/02-kindling', 'daisies/01-leaves', 'daisies/02-buds']);
    assert.equal(await app.getByRole('group', { name: 'Запасы за день' }).count(), 0); await snap('oatmeal');
    const link = app.locator('.record-link');
    for (const [metric, ingredients, group, object, change] of [
      ['carbs', ['овсянка'], 'углеводы', 'Костёр', 'Тлеющие угли → Первое пламя'],
      ['plants', ['клубника', 'голубика'], 'овощи и фрукты', 'Ромашки', 'Листья → Бутоны'],
    ]) {
      const row = piece(metric), seen = ingredients.map(name => 'На фото: ' + name);
      await told(row, object);
      assert.equal(await row.getAttribute('aria-description'), [group, change, ...seen].join('. '));
      assert.deepEqual(await row.locator('.record-tag').allTextContents(), seen);
      await reachable(row);
      assert.ok(await row.locator('.record-tag').evaluateAll(tags => tags.every(el => {
        const box = el.getBoundingClientRect();
        return document.elementFromPoint(box.left + 4, box.top + box.height / 2)?.closest('[data-meal-contribution]') === el.closest('[data-meal-contribution]');
      })), 'the ingredient and the camp object share the same touch target');
      await row.click();
      await link.getByText(object + ' · ' + group, { exact: true }).waitFor(); await link.getByText(change, { exact: true }).waitFor();
      await reachable(button(link, 'Показать в лагере · ' + object));
      await row.click(); assert.equal(await link.isHidden(), true);
    }
    const albumLink = button(app, 'Снимки · 2');
    await albumLink.click();
    const album = app.getByRole('dialog', { name: 'Снимки блюда «Овсянка с ягодами»' });
    await button(album, 'Фото 2 из 2').click(); await album.getByText('Фото 2 из 2', { exact: true }).waitFor();
    await snap('saved-photos');
    await page.keyboard.press('ArrowLeft'); await album.getByText('Фото 1 из 2', { exact: true }).waitFor();
    assert.equal(await button(album, 'Предыдущее фото').isDisabled(), true);
    await button(album, 'Следующее фото').click(); await album.getByText('Фото 2 из 2', { exact: true }).waitFor();
    assert.equal(await button(album, 'Следующее фото').isDisabled(), true);
    const picture = album.locator('figure');
    const contact = { pointerType: 'touch', isPrimary: true, pointerId: 4 };
    await picture.dispatchEvent('pointerdown', { ...contact, clientX: 60, clientY: 190 });
    await picture.dispatchEvent('pointerup', { ...contact, clientX: 65, clientY: 265 });
    await album.getByText('Фото 2 из 2', { exact: true }).waitFor();
    await picture.dispatchEvent('pointerdown', { ...contact, clientX: 60, clientY: 190 });
    await picture.dispatchEvent('pointerup', { ...contact, clientX: 170, clientY: 195 });
    await album.getByText('Фото 1 из 2', { exact: true }).waitFor();
    await page.keyboard.press('Escape'); await album.waitFor({ state: 'hidden' });
    assert.equal(await focused(albumLink), true);
    const cover = button(app, 'Открыть снимок блюда');
    await cover.click(); await button(album, 'К разбору').click();
    assert.equal(await focused(cover), true);
    await tap('В лагерь'); assert.equal(await ready().count(), 0);
    const echo = app.locator('.camp-meal-change');
    assert.match(await echo.innerText(), /^Ромашки · Овсянка с ягодами\s+Листья → Бутоны$/);
    assert.deepEqual(await drawn(echo.locator('img:not(.record-mark)')), ['daisies/01-leaves', 'daisies/02-buds']);
    assert.ok(!overlaps(await echo.boundingBox(), await app.locator('.food-journal-summary').boundingBox()));
    await snap('camp-return');
    await page.clock.fastForward(4500); assert.equal(await echo.count(), 0, 'camp explanation expires');
    assert.deepEqual(await rings(), []);
    assert.equal(await app.locator('[data-camp-component="plants"] > :first-child').evaluate(el => getComputedStyle(el).filter), 'none');
    await journal(); await note(oats).click(); await tap('Вернуться в дневник');
    assert.equal(await cards().count(), 2); await close();
    assert.deepEqual((await read()).rewardEvents, submitted.rewardEvents);
    await journal(); await note(oats).click();
    assert.deepEqual(await rows(), ['carbs', 'plants'], 'no way to the tent from a meal that did not feed it');
    const daisies = button(app, 'Показать в лагере · Ромашки');
    await piece('plants').click(); await reachable(daisies); await daisies.click();
    const location = app.locator('.camp-location-label');
    await location.getByText('Бутоны', { exact: true }).waitFor();
    assert.equal(await focused(location), true);
    const marked = await app.locator('[data-camp-component="plants"]').boundingBox();
    // The label comes first, the mark on the object one render later.
    await app.locator('.camp-meal-highlight').waitFor({ state: 'attached' });
    const [ellipse, ...others] = await rings();
    assert.deepEqual([ellipse?.metric, others.length], ['plants', 0], 'one ring, on the selected daisies');
    assert.ok(Math.abs(ellipse.x + ellipse.width / 2 - marked.x - marked.width / 2) < 3, 'ring centered on selected daisies');
    assert.ok(Math.abs(ellipse.y + ellipse.height / 2 - marked.y - marked.height) < 6, 'ring lies at the feet of the daisies');
    await snap('locate-camp'); await page.clock.fastForward(5500); assert.deepEqual(await rings(), [ellipse]);
    const plantDrawing = app.locator('[data-camp-component="plants"] > :first-child');
    assert.match(await plantDrawing.evaluate(el => getComputedStyle(el).filter), /drop-shadow/);
    const linkedMeal = button(app, 'К разбору · Овсянка с ягодами, 12:01');
    await reachable(linkedMeal);
    const returnBox = await linkedMeal.boundingBox();
    assert.ok(!overlaps(returnBox, await chewy()), 'return link clears Chewy');
    for (const selector of ['[data-camp-component="fats"]', ...menu, '.reward-wallet-button']) {
      assert.ok(!overlaps(returnBox, await app.locator(selector).boundingBox()), 'return link clears ' + selector);
    }
    await linkedMeal.click(); await daisies.waitFor();
    assert.equal(await focused(daisies), true);
    await tap('Вернуться в дневник'); assert.equal(await focused(note(oats)), true);
    await note(oats).click(); await piece('plants').click(); await daisies.click();
    await location.click(); await location.waitFor({ state: 'hidden' });
    assert.deepEqual(await rings(), []); assert.deepEqual((await read()).rewardEvents, submitted.rewardEvents);
    assert.equal(await plantDrawing.evaluate(el => getComputedStyle(el).filter), 'none');

    // Submit a deterministic failure through the existing inspector. The retry,
    // pending state, reload and eventual result all use the finished app.
    await page.goto(origin + '/iframe.html?id=core-sandbox--all-screens&viewMode=story');
    await button(page, 'Инструменты пробы').click(); await page.getByLabel('Ответ анализа', { exact: true }).selectOption('offline');
    await button(page, 'Добавить еду').click(); await button(page, 'Сфотографировать еду').click();
    await button(page, 'Сохранить и разобрать').click(); await button(page, 'Добавить еду').waitFor();
    await page.goto(origin + '/mobile.html'); await button(app, 'Добавить еду').waitFor();
    await page.clock.fastForward(21000);
    const failedNotice = app.locator('.camp-meal-notice .entry-note');
    await failedNotice.getByText('Нет связи', { exact: true }).waitFor();
    assert.equal(await failedNotice.getAttribute('data-status'), 'offline');
    assert.ok(await failedNotice.locator('strong').evaluate(el => el.scrollHeight <= el.clientHeight + 1 && el.scrollWidth <= el.clientWidth), 'the failed meal name fits next to Retry');
    assert.ok(!overlaps(await app.locator('[data-camp-component="fats"]').boundingBox(), await app.locator('.camp-retry-notice').boundingBox()), 'retry clears the basket');
    await reachable(button(app, 'Повторить разбор'));
    await snap('camp-error'); await failedNotice.click(); await status.getByRole('heading', { name: 'Нет связи' }).waitFor();
    assert.equal(await status.getAttribute('data-pending'), 'false');
    await app.getByRole('heading', { name: 'Овощи с гарниром' }).waitFor();
    await reachable(button(app, 'Повторить разбор')); await snap('error-detail'); await tap('В лагерь');
    await journal();
    const errored = await read(), failed = errored.jobs.at(-1);
    assert.equal(failed.status, 'failed'); assert.equal(await cards().count(), 3);
    const failedCard = list.locator('[data-meal-id="' + failed.id + '"]');
    assert.match(await note(failedCard).getAttribute('aria-label'), /, Овощи с гарниром, Нет связи · запись сохранена$/); await snap('error');
    await note(failedCard).click(); await status.getByRole('heading', { name: 'Нет связи' }).waitFor();
    await tap('Вернуться в дневник'); await reachable(button(failedCard, 'Повторить разбор')); await tap('Повторить разбор');
    assert.match(await note(failedCard).getAttribute('aria-label'), /, Овощи с гарниром, Снова на разборе$/);
    assert.equal(await focused(note(failedCard)), true);
    await reload(); await page.clock.fastForward(21000); await ready().click();
    await app.getByRole('heading', { name: 'Овощи с гарниром' }).waitFor(); await tap('В лагерь');
    const retried = await read();
    assert.equal(retried.jobs.length, 3); assert.equal(retried.jobs.at(-1).id, failed.id);
    assert.equal(retried.jobs.at(-1).attempt, failed.attempt + 1);
    assert.deepEqual(retried.jobs.at(-1).photos, failed.photos); assert.deepEqual(retried.rewardEvents, errored.rewardEvents);
    // Return from an older meal in a scrollable diary. The first six are opened at once:
    // with enough seen rows below them the three new ones leave the screen.
    for (const [i, sample] of Array(3).fill(['Завтрак', 'Обед', 'Ужин']).flat().entries()) {
      await tap('Добавить еду'); await gallery(sample); await tap('Сохранить и разобрать');
      await button(app, 'Добавить еду').waitFor(); await page.clock.fastForward(25 * 60 * 1000);
      if (i < 6) { await ready().click(); await tap('В лагерь'); }
    }
    await journal();
    const findUnread = button(app, 'К новому разбору');
    await findUnread.waitFor({state:'hidden'});
    await supplies.nth(0).click(); await dayVerdict.click();
    await journalScroll.evaluate(el => { el.scrollTop = el.scrollHeight; });
    await findUnread.waitFor(); await reachable(findUnread);
    await snap('diary-find-result');
    const nextUnread = list.locator('.entry-note[data-unseen]').first();
    const unseenBeforeFind = (await read()).jobs.filter(job => job.status === 'ready' && !job.seen).length;
    await findUnread.click(); await findUnread.waitFor({state:'hidden'});
    assert.equal(await focused(nextUnread), true);
    assert.equal((await read()).jobs.filter(job => job.status === 'ready' && !job.seen).length, unseenBeforeFind, 'finding a card keeps it unread');
    await close(); await journal();
    await journalScroll.evaluate(el => { el.scrollTop = el.scrollHeight; });
    const original = note(list.locator('[data-meal-id="' + retried.jobs[0].id + '"]'));
    await original.scrollIntoViewIfNeeded();
    const offset = await journalScroll.evaluate(el => el.scrollTop);
    assert.ok(offset > 0, 'older meal requires scrolling');
    await original.click(); await app.getByRole('heading', { name: 'Курица с картофелем' }).waitFor();
    await snap('result-from-diary');
    await tap('Вернуться в дневник'); await original.waitFor(); await snap('diary-return');
    assert.equal(await focused(original), true, 'restores the selected meal');
    assert.ok(Math.abs(await journalScroll.evaluate(el => el.scrollTop) - offset) <= 2, 'restores the scroll position');
    await close(); await journal();
    assert.equal(await journalScroll.evaluate(el => el.scrollTop), 0, 'a fresh open starts at the newest meal');
    await close();
    const unread = (await read()).jobs.filter(job => job.status === 'ready' && !job.seen);
    assert.ok(unread.length >= 2); await snap('camp-queue');
    await journal(); await note(oats).click(); await piece('plants').click(); await daisies.click(); await location.waitFor();
    await reachable(ready()); assert.equal((await read()).jobs.filter(job => job.status === 'ready' && !job.seen).length, unread.length);
    await location.click();
    const summary = button(app, 'Открыть дневник еды за сегодня');
    for (const [i, job] of [...unread].reverse().entries()) {
      const remaining = unread.length - i;
      assert.equal(await summary.getAttribute('aria-description'), remaining > 1 ? 'Новые разборы · ' + remaining : null);
      assert.deepEqual(await summary.locator('b').allInnerTexts(), remaining > 1 ? [String(remaining)] : []);
      assert.equal(await summary.evaluate(el => getComputedStyle(el, '::after').content !== 'none'), remaining === 1, 'the dot never covers the number of new answers');
      assert.match(await ready().innerText(), /Разбор готов/);
      await ready().click(); await app.getByRole('heading', { name: job.result.name, exact: true }).waitFor(); await tap('В лагерь');
    }
    await tap('Добавить еду'); await gallery('Ужин'); await tap('Сохранить и разобрать');
    await button(app, 'Добавить еду').waitFor(); await page.clock.fastForward(21000);
    await ready().click();
    assert.equal(await piece('protein').getAttribute('aria-description'), 'белок. Собрана. На фото: курица');
    assert.deepEqual(await drawn(pictures), ['tent/03-assembled'], 'unchanged stage has one illustration');
    await snap('meal-steady');
    await tap('В лагерь'); assert.match(await echo.innerText(), /^Палатка · Курица с картофелем\s+Собрана$/);
    assert.deepEqual(await drawn(echo.locator('img')), ['tent/03-assembled']);
    const tent = app.locator('[data-camp-component="protein"]');
    assert.match(await tent.locator(':scope > :first-child').evaluate(el => getComputedStyle(el).filter), /drop-shadow/);
    assert.equal(await app.locator('[data-camp-component="fats"] > :first-child').evaluate(el => getComputedStyle(el).filter), 'none');
    const [tentRing, ...otherRings] = await rings();
    assert.deepEqual([tentRing?.metric, otherRings.length], ['protein', 0]);
    assert.ok(tentRing.x >= 0 && tentRing.x + tentRing.width <= viewport.width);
    assert.ok(overlaps(tentRing, await tent.boundingBox()));
    assert.ok(await tent.evaluate(el => {
      const front = document.querySelector('[data-camp-component="fats"]');
      return getComputedStyle(el).zIndex === getComputedStyle(front).zIndex && !!(el.compareDocumentPosition(front) & Node.DOCUMENT_POSITION_FOLLOWING);
    }), 'the basket is painted over the ring of the tent');
    await snap('camp-steady');
    await journal(); await list.waitFor();
    assert.deepEqual(await drawn(cards().first().locator('[data-piece]')), ['tent/03-assembled']);
    assert.doesNotMatch(await note(cards().first()).getAttribute('aria-label'), /→/, 'a contribution alone is not a stage transition');
    await snap('today-steady');
    const legacy = await read(), savedMeal = legacy.jobs.at(-1);
    delete savedMeal.campEffect;
    await frame().evaluate(({key, session}) => localStorage.setItem(key, JSON.stringify(session)), {key, session:legacy});
    await reload(); await journal(); await note(list.locator(`[data-meal-id="${savedMeal.id}"]`)).click();
    await piece('protein').getByText('курица').waitFor();
    assert.doesNotMatch(await piece('protein').getAttribute('aria-description'), /→/);
    assert.equal(await pictures.count(), 1, 'older records without stage history only confirm the contribution');

    // The campfire glows at night. The ring of the opened piece still lies under the logs.
    await page.clock.setSystemTime(new Date('2026-11-30T22:30:00Z')); await reload();
    await journal(); await note(oats).click(); await piece('carbs').click(); await tap('Показать в лагере · Костёр');
    await app.locator('.camp-meal-highlight').waitFor({ state: 'attached' });
    const fire = await app.locator('[data-camp-component="carbs"]').boundingBox(), [fireRing, ...moreRings] = await rings();
    assert.deepEqual([fireRing?.metric, moreRings.length], ['carbs', 0]);
    assert.ok(Math.abs(fireRing.y + fireRing.height / 2 - fire.y - fire.height) < 6 && fireRing.width < fire.width, 'the night ring lies under the logs');
    await snap('locate-night');
    assert.deepEqual(errors, []);
    console.log('PASS', viewport, 'empty, pending reload, two meals / three photos, direct camp result, diary return, stage change and stable stage, failed analysis and retry');
  } finally { await context.close(); }
}

try {
  for (const viewport of [{ width: 320, height: 568 }, { width: 390, height: 844 }]) await run(viewport);
} finally { await browser.close(); }
