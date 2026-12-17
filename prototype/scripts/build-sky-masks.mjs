// Generate alpha stencils for the flat journey art. Original paintings stay intact.
import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { chromium } from 'playwright';
import { JOURNEY_BIOMES } from '../src/core/journey-world.js';

const assets = new URL('../public/', import.meta.url);
const catalog = new URL('../../chewy/chewy/StoryArt/CampArt.xcassets/', import.meta.url);
const plates = Object.entries(JOURNEY_BIOMES).map(([id, biome]) => [id, biome.background]);
plates.push(['quiet-lake', '/assets/variant-motion/quiet-lake/poster.png']);
const browser = await chromium.launch();
try {
  const page = await browser.newPage();
  for (const [id, path] of plates) {
    if (id === 'forest') continue; // Existing full-resolution cloud stencil.
    const source = await readFile(new URL(path.slice(1), assets));
    const png = await page.evaluate(async ({ src, animated }) => {
      const image = new Image();
      image.src = src;
      await image.decode();
      const canvas = document.createElement('canvas');
      const w = canvas.width = image.width, h = canvas.height = image.height;
      const ctx = canvas.getContext('2d');
      ctx.drawImage(image, 0, 0);
      const data = ctx.getImageData(0, 0, w, h).data;
      const mask = ctx.createImageData(w, h);
      // Flood from the open sky. Disconnected lakes and snow can be the same blue.
      const seed = Math.floor(w / 2);
      const color = data.slice(4 * seed, 4 * seed + 3);
      const queue = [seed];
      const seen = new Uint8Array(w * h);
      for (let i = 0; i < queue.length; i++) {
        const p = queue[i];
        if (seen[p] || p >= w * h) continue;
        seen[p] = 1;
        if (color.some((v, c) => Math.abs(data[p * 4 + c] - v) > 16)) continue;
        mask.data.fill(255, p * 4, p * 4 + 4);
        if (p % w) queue.push(p - 1);
        if (p % w < w - 1) queue.push(p + 1);
        if (p >= w) queue.push(p - w);
        queue.push(p + w);
      }
      if (queue.length < w * h * .15 || queue.length > w * h * 1.55) throw Error('Inspect skyline');
      // Leave space for small shifts between frames of the animated lake.
      if (animated) {
        const alpha = mask.data.slice();
        for (let i = 3; i < alpha.length; i += 4) {
          if (!alpha[i - 8] || !alpha[i + 8] || !alpha[i + 8 * w]) mask.data[i] = 0;
        }
      }
      ctx.putImageData(mask, 0, 0);
      return canvas.toDataURL().split(',')[1];
    }, { src: 'data:image/png;base64,' + source.toString('base64'), animated: id === 'quiet-lake' });
    const bytes = Buffer.from(png, 'base64');
    const folder = new URL('camp-sky-' + id + '.imageset/', catalog);
    await mkdir(folder, { recursive: true });
    await writeFile(new URL('assets/camp-life/sky-' + id + '.png', assets), bytes);
    await writeFile(new URL('art.png', folder), bytes);
    await writeFile(new URL('Contents.json', folder), JSON.stringify({
      images: [{ filename: 'art.png', idiom: 'universal' }], info: { author: 'xcode', version: 1 },
    }, null, 2) + '\n');
  }
} finally {
  await browser.close();
}
