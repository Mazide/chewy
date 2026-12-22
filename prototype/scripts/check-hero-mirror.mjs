import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { chromium } from 'playwright';
import { DEMO_STORAGE_KEY } from '../src/core/demo-session.js';

const origin = process.argv[2] ?? 'http://localhost:6006';
const browser = await chromium.launch();
try {
  const page = await browser.newPage({
    viewport: { width: 390, height: 844 }, reducedMotion: 'reduce', isMobile: true, hasTouch: true,
  });
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  // By night Chewy may be asleep in his shelter: look at him by day.
  await page.clock.install({ time: new Date(2026, 10, 2, 12) });
  const button = name => page.getByRole('button', { name, exact: true });
  const tap = name => button(name).click();
  const read = () => page.evaluate(key => JSON.parse(localStorage.getItem(key)), DEMO_STORAGE_KEY);
  // Compare the drawing itself so a working picker with a stale preview fails.
  // The mood is left out: in the camp the eyes, the mouth and the tilt of the head belong to what Chewy is doing.
  const drawing = async () => {
    const shapes = await page.locator('.hero-appearance > svg').evaluate(el => {
      // React generates fresh SVG clip IDs whenever a preview mounts.
      const ids = Array.from(el.querySelectorAll('[id]'), node => node.id);
      const stableValue = (node, key) => {
        const value = node.getAttribute(key);
        if (key === 'id') return ids.indexOf(value);
        return value.replace(/url\(#([^)]*)\)/g, (_, id) => `url(#${ids.indexOf(id)})`);
      };
      const mood = '[data-expression], .custom-chewy-eyes, .custom-chewy-eyes + path';
      const describe = node => node.getAttribute('transform')?.endsWith(' 256 355)') ? describe(node.firstElementChild)
        : [node.tagName, node.getAttributeNames().sort().map(key => [key, stableValue(node, key)]),
          Array.from(node.children).filter(child => !child.matches(mood)).map(describe)];
      return Array.from(el.children, describe);
    });
    return createHash('sha256').update(JSON.stringify(shapes)).digest('hex');
  };

  await page.goto(`${origin}/iframe.html?id=chewy--app&viewMode=story`);
  await page.waitForFunction(key => localStorage.getItem(key) && !document.querySelector('[role="alert"]'), DEMO_STORAGE_KEY);
  const original = await drawing();
  const before = await read();
  await tap('Зеркало');
  assert.equal(await drawing(), original);
  const reflection = page.locator('.hero-mirror-frame .hero-appearance > svg');
  const framing = () => reflection.evaluate(svg => svg.viewBox.baseVal.height);
  const fullHeight = await framing();
  const choices = [
    ['Тело', 'Женское'], ['Тело', 'Оттенок кожи: Бронзовый'],
    ['Лицо', 'Веснушки'], ['Лицо', 'Усы'], ['Волосы', 'Каре'],
    ['Шляпы', 'Кепка'], ['Очки', 'Звёзды'],
    ['Верх', 'Цвет верха: Вереск'], ['Верх', 'Лавовая куртка'],
    ['Штаны', 'Цвет низа: Мох'], ['Штаны', 'Лавовые джоггеры'], ['Обувь', 'Лавовые кеды'],
  ];
  for (const [category, choice] of choices) {
    await tap(category);
    if (['Лицо', 'Волосы', 'Шляпы', 'Очки'].includes(category)) {
      assert.ok(await framing() < fullHeight / 2, `Head framing for ${category}`);
    } else {
      assert.equal(await framing(), fullHeight, `Full figure for ${category}`);
    }
    if (!choice.includes(':')) {
      const illustrations = await page.locator('.hero-mirror-cards button')
        .evaluateAll(tiles => tiles.map(tile => {
          const svg = tile.querySelector('svg');
          const rect = svg?.getBoundingClientRect();
          return rect?.width >= 32 && rect.height >= 32 && svg.getBBox().height > 0 ? svg.innerHTML : '';
        }));
      assert.ok(illustrations.length > 1 && illustrations.every(Boolean), `Visible tile art for ${category}`);
      assert.equal(new Set(illustrations).size, illustrations.length, `Distinct items for ${category}`);
    }
    const previous = await drawing();
    await tap(choice);
    assert.equal(await button(choice).getAttribute('aria-pressed'), 'true');
    assert.notEqual(await drawing(), previous, choice);
  }
  const applied = await drawing();
  assert.deepEqual((await read()).heroAppearance, before.heroAppearance);
  await tap('Готово');
  await button('Зеркало').waitFor();
  assert.equal(await drawing(), applied);
  const saved = await read();
  assert.deepEqual(saved.inventory.owned, before.inventory.owned);
  assert.deepEqual(saved.rewardEvents, before.rewardEvents);
  assert.equal(saved.inventory.applied.headwear, 'hat-cap');
  assert.equal(saved.heroAppearance.eyewear, 'star');

  await page.reload();
  await button('Зеркало').waitFor();
  assert.equal(await drawing(), applied);
  await tap('Зеркало');
  await tap('Волосы');
  await page.getByRole('checkbox', { name: 'Показать шляпу' }).uncheck();
  const reflectionHat = page.locator('.hero-mirror-frame .hero-appearance');
  assert.equal(await reflectionHat.getAttribute('data-headwear'), 'none');
  assert.equal((await read()).inventory.applied.headwear, 'hat-cap');
  await tap('Шляпы');
  assert.equal(await button('Кепка').getAttribute('aria-pressed'), 'true');
  assert.equal(await reflectionHat.getAttribute('data-headwear'), 'hat-cap');
  assert.equal(await button('Панама у берега').count(), 0);
  await tap('Без шляпы');
  await tap('Волосы');
  await tap('Кудри');
  await tap('Отмена');
  await button('Зеркало').waitFor();
  assert.equal(await drawing(), applied);
  assert.equal((await read()).inventory.applied.headwear, 'hat-cap');

  await tap('Путь');
  assert.equal(await drawing(), applied);
  await tap('Исследовать рядом');
  assert.equal(await drawing(), applied);
  await tap('Мои находки');
  assert.equal(await drawing(), applied);
  assert.deepEqual(errors, []);
  console.log('PASS mirror: visual tiles, portrait and full-body framing, independent layers, draft, save, cancel, reload, path and wardrobe');
} finally {
  await browser.close();
}
