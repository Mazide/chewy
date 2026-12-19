// Writes the camp backdrops of Chewy Art Style v1 for the iOS app, as CampBackdrop
// prepares them for the story «B · В стиле Чуви»: for each scene the terrain with its
// sky cut out (`v1-terrain-<scene>`), the details that lie on it (`v1-details-<scene>`)
// and the stencil of its ground for the morning light (`v1-ground-<scene>`).
// The sky behind them the app draws itself: chewy/chewy/StyleBackdrop.swift.
//
//   node scripts/export-style-backdrops.mjs [asset catalog]
//
// Reads the plates from content-pipeline; no Storybook server is needed.
import { chromium } from 'playwright';
import assert from 'node:assert/strict';
import { mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { scenes } from '../src/core/style-catalog.js';

const here = dirname(fileURLToPath(import.meta.url));
const art = resolve(here, '../../content-pipeline/art-review');
const catalog = resolve(process.argv[2] || join(here, '../../chewy/chewy/StoryArt/CampArt.xcassets'));
// The widest iPhone at 3x, in the 853 × 1844 proportion of the backdrop.
const width = 1320, height = Math.round(width * 1844 / 853);
const origin = 'https://art.local/';
const plate = id => origin + 'chewy-style-v1/backgrounds/' + id + '.svg';
const mask = (kind, id) => origin + 'camp-svg-v1/backgrounds/' + kind + '-masks/' + id + '.svg';

// Each picture is a list of layers drawn over each other: [url, compositing].
function pictures(id) {
  // The lake plate is whole; every other plate shows its terrain alone at `#terrain`.
  const lake = id === '01-lake';
  const out = {
    terrain: [[plate(id) + (lake ? '' : '#terrain'), 'source-over'], [mask('sky', id), 'destination-out']],
    ground: [[mask('ground', id), 'source-over']],
  };
  if (!lake) out.details = [[plate('details/' + id), 'source-over']];
  return out;
}

const browser = await chromium.launch();
try {
  const page = await browser.newPage();
  await page.route(origin + '**', route => {
    const path = decodeURIComponent(new URL(route.request().url()).pathname.slice(1));
    if (!path) return route.fulfill({ contentType: 'text/html', body: '<!doctype html><title>plates</title>' });
    return route.fulfill({ contentType: 'image/svg+xml', body: readFileSync(join(art, path)) });
  });
  await page.goto(origin);
  for (const name of readdirSync(catalog).filter(name => /^v1-(terrain|details|ground)-/.test(name))) {
    rmSync(join(catalog, name), { recursive: true });
  }
  let count = 0;
  for (const id of Object.keys(scenes)) {
    for (const [kind, layers] of Object.entries(pictures(id))) {
      const { png, sky, bottom } = await page.evaluate(async ({ layers, width, height }) => {
        const canvas = document.createElement('canvas');
        canvas.width = width;
        canvas.height = height;
        const context = canvas.getContext('2d');
        for (const [src, operation] of layers) {
          const image = new Image();
          image.src = src;
          await image.decode();
          context.globalCompositeOperation = operation;
          context.drawImage(image, 0, 0, width, height);
        }
        const bottom = context.getImageData(0, Math.round(.97 * height), width, 1).data
          .filter((_, i) => i % 4 === 3).reduce((sum, a) => sum + a, 0) / width / 255;
        const sky = context.getImageData(width / 2, Math.round(.04 * height), 1, 1).data[3] / 255;
        return { png: canvas.toDataURL('image/png').split(',')[1], sky, bottom };
      }, { layers, width, height });
      // The sky is open above the middle of the terrain; the ground is solid at the bottom.
      if (kind !== 'details') assert.ok(sky === 0 && bottom > .95, `${kind} of ${id}: sky ${sky}, bottom ${bottom}`);
      const folder = join(catalog, `v1-${kind}-${id}.imageset`);
      mkdirSync(folder, { recursive: true });
      writeFileSync(join(folder, 'art.png'), Buffer.from(png, 'base64'));
      writeFileSync(join(folder, 'Contents.json'), JSON.stringify({
        images: [{ filename: 'art.png', idiom: 'universal' }], info: { author: 'xcode', version: 1 },
      }, null, 2) + '\n');
      count++;
    }
  }
  console.log(`${count} backdrop layers of ${width} × ${height} in ${catalog}`);
} finally {
  await browser.close();
}
