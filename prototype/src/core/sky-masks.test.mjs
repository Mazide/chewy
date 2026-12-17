import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { JOURNEY_BIOMES } from './journey-world.js';

const load = path => readFileSync(new URL(path, import.meta.url));
const ratio = png => png.readUInt32BE(16) / png.readUInt32BE(20);

test('sky stencils cover the same crop as the journey art on web and iOS', () => {
  const backgrounds = { ...JOURNEY_BIOMES, 'quiet-lake': { background: '/assets/variant-motion/quiet-lake/poster.png' } };
  for (const [name, { background }] of Object.entries(backgrounds)) {
    const id = name === 'forest' ? 'mask' : name;
    const plate = load('../../public' + background);
    const mask = load('../../public/assets/camp-life/sky-' + id + '.png');
    const folder = '../../../chewy/chewy/StoryArt/CampArt.xcassets/camp-sky-' + id + '.imageset/';
    const native = load(folder + JSON.parse(load(folder + 'Contents.json')).images[0].filename);
    for (const stencil of [mask, native]) {
      assert.ok(Math.abs(ratio(plate) - ratio(stencil)) < .001, name);
      assert.ok([4, 6].includes(stencil[25]), name + ' needs PNG alpha');
    }
  }
});
