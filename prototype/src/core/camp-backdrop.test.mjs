import test from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import { scenes } from './style-catalog.js';
import { JOURNEY_BIOMES } from './journey-world.js';

// The app draws the camp backdrop of the story «B · В стиле Чуви» itself: chewy/chewy/StyleBackdrop.swift
// paints the sky of CampBackdrop.jsx over the plates of scripts/export-style-backdrops.mjs, with the numbers
// of StoryDesign.json. These tests keep those numbers, and what the Swift writes inline, the story's.
const read = path => readFileSync(new URL(path, import.meta.url), 'utf8');
const jsx = read('./CampBackdrop.jsx');
const swift = read('../../../chewy/chewy/StyleBackdrop.swift');
const backdropCss = read('./camp-backdrop.css');
const backdrop = JSON.parse(read('../../../chewy/chewy/StoryArt/StoryDesign.json')).backdrop;
const catalog = new URL('../../../chewy/chewy/StoryArt/CampArt.xcassets/', import.meta.url);

const constant = name => {
  const found = new RegExp(`const ${name} = ([\\s\\S]*?);\\n`).exec(jsx);
  assert.ok(found, `CampBackdrop.jsx has no ${name}`);
  return Function(`return (${found[1]})`)();
};

// Rules of a stylesheet: selectors and body, outside comments.
function rules(css) {
  const found = [];
  for (const [, selectors, body] of css.replace(/\/\*[\s\S]*?\*\//g, '').matchAll(/([^{}]+)\{([^{}]*)\}/g)) {
    found.push({ selectors: selectors.replace(/^@media[^{]*/, '').split(',').map(selector => selector.trim()), body });
  }
  return found;
}
const body = (css, selector) => {
  const rule = rules(css).find(rule => rule.selectors.includes(selector));
  assert.ok(rule, `no rule for ${selector}`);
  return rule.body;
};
const variables = selector => Object.fromEntries(
  [...body(backdropCss, selector).matchAll(/--([\w-]+):\s*([^;]+)/g)].map(([, name, value]) => [name, value.trim()]));
const filter = (css, selector) => /filter:\s*([^;]+)/.exec(body(css, selector))[1].trim();

test('the sky tables are the story’s', () => {
  assert.deepEqual(backdrop.horizons, constant('horizons'));
  assert.deepEqual(backdrop.waterDepth, constant('waterDepth'));
  assert.equal(backdrop.sunriseX, constant('sunriseX'));
  assert.deepEqual(backdrop.skyColors, constant('skyColors'));
  assert.deepEqual(backdrop.stars, constant('stars'));
  assert.equal(backdrop.cloud, constant('cloud'));
  assert.deepEqual(backdrop.cloudBanks, constant('cloudBanks'));
});

test('clouds, rain and the light of the time of day have the stylesheets’ colours and filters', () => {
  const pair = selector => [variables(selector).cloud, variables(selector)['cloud-line']];
  assert.deepEqual(backdrop.clouds, {
    day: pair('.camp-backdrop'),
    morning: pair('.camp-backdrop[data-phase=morning]'),
    evening: pair('.camp-backdrop[data-phase=evening]'),
    night: pair('.camp-backdrop[data-phase=night]'),
    rain: pair('.camp-backdrop[data-weather=rain]'),
    nightRain: pair('.camp-backdrop[data-phase=night][data-weather=rain]'),
  });
  assert.deepEqual(backdrop.rain, {
    day: variables('.camp-backdrop').rain, night: variables('.camp-backdrop[data-phase=night]').rain,
  });
  const lighting = read('./world-lighting.css');
  assert.deepEqual(backdrop.tints, {
    backdrop: {
      evening: filter(backdropCss, '.camp-backdrop[data-phase=evening] .camp-backdrop-base'),
      night: filter(backdropCss, '.camp-backdrop[data-phase=night] .camp-backdrop-base'),
    },
    pieces: Object.fromEntries(['morning', 'evening', 'night'].map(phase =>
      [phase, filter(lighting, `.sandbox-time-${phase} .sandbox-world-object`)])),
  });
});

test('what the sky writes inline is written the same in the app', () => {
  const sky = jsx.slice(jsx.indexOf('function Sky('), jsx.indexOf('export function CampBackdrop'));
  for (const [, d] of sky.matchAll(/ d="([^"]+)"/g)) assert.ok(swift.includes(`"${d}"`), `path ${d}`);
  for (const [colour] of sky.matchAll(/#[0-9a-f]{6}\b/g)) assert.ok(swift.includes(`"${colour}"`), colour);
  const pairs = [
    ['evening ? 414 : 338', 'evening ? 414 : 338'],
    ['horizon - (morning ? 16 : 10) : Math.round(horizon * .29)', 'horizon - (morning ? 16 : 10) : (horizon * 0.29).rounded()'],
    ['lowSun ? 32 : 23', 'lowSun ? 32 : 23'],
    ["offset={morning ? '.60' : '.66'}", 'morning ? 0.6 : 0.66'],
    ['stopOpacity=".88"', 'sun.opacity(0.88)'],
    ['offset=".4" stopColor={sunColor} stopOpacity=".46"', 'sun.opacity(0.46), location: 0.4'],
    ['rx="236" ry={horizon * .41}', 'sunX - 236, y: sunY - horizon * 0.41, width: 472, height: horizon * 0.82'],
    ['opacity={clear ? 1 : .45}', 'clear ? 1 : 0.45'],
    ['r={i%3===0?2.5:1.7}', 'i % 3 == 0 ? 2.5 : 1.7'],
    ['translate(0 ${horizon * .28})', 'horizon * 0.28'],
    ['fill="#eef5ef" opacity=".48"', 'layer.opacity = 0.48'],
    ['fill="var(--cloud-line)" opacity=".25"', 'layer.opacity = 0.25'],
    ['strokeWidth="1.3"', 'lineWidth: 1.3'],
    ["animationDelay:(-8*i)+'s',animationDuration:(28+4*i)+'s'", 'let duration = 28 + 4 * Double(i)'],
    ['scale(1 ${waterDepth[id] / 52})', 'depth / 52'],
    ['x:(i%8)*80+((i*37)%83)-18, y:Math.floor(i/8)*107+(i*29)%89-30',
      'Double((i % 8) * 80 + (i * 37) % 83 - 18)'],
    ['delay:-(i*43%137)/100, duration:.68+(i%5)*.1, length:10+(i%4)*3',
      'let delay = -Double(i * 43 % 137) / 100'],
    ['l${-length*.23} ${length}', 'x - length * 0.23, y: y + length'],
    ['strokeWidth={i%4===0?2.1:1.35}', 'i % 4 == 0 ? 2.1 : 1.35'],
  ];
  for (const [story, app] of pairs) {
    assert.ok(jsx.includes(story), `CampBackdrop.jsx no longer writes ${story}`);
    assert.ok(swift.includes(app), `StyleBackdrop.swift should write ${app} for ${story}`);
  }
  const stylesheet = [
    ['camp-backdrop-cloud-drift 36s ease-in-out infinite alternate', 'cubic-bezier(.42, 0, .58, 1)'],
    ['from{transform:translateX(-30px)}to{transform:translateX(36px)}', '-30 + 66 * Self.easeInOut(progress)'],
    ['0%{transform:translate(5px,-20px);opacity:0}18%{opacity:.72}83%{opacity:.63}100%{transform:translate(-18px,77px);opacity:0}',
      '0.72 * p / 0.18 : p < 0.83 ? 0.72 - 0.09 * (p - 0.18) / 0.65 : 0.63 * (1 - p) / 0.17'],
    ['translate(5px,-20px)', '5 - 23 * p, y: -20 + 97 * p'],
    ['.camp-rain path{opacity:.42}', 'layer.opacity = 0.42'],
    ['radial-gradient(ellipse 46% 19% at 32.5% 37%, #ffe5a930, transparent)', 'size.width * 0.46, y: size.height * 0.19'],
    ['at 32.5% 37%', 'size.width * 0.325, y: size.height * 0.37'],
    ['#ffe5a930', '"#ffe5a9"'],
  ];
  for (const [story, app] of stylesheet) {
    assert.ok(backdropCss.includes(story), `camp-backdrop.css no longer writes ${story}`);
    assert.ok(swift.includes(app), `StyleBackdrop.swift should write ${app} for ${story}`);
  }
});

test('the story stretches the backdrop over the scene, as the app does', () => {
  // StyleBackdrop.swift fills its frame with every layer: the story's camp sets the backdrop's height
  // to the scene's and stretches its plates, so the proportion 853 : 1844 holds only on screens of that shape.
  const layout = read('./camp-layout-study.css');
  assert.ok(body(layout, '.art-v1 .sandbox-background .camp-backdrop').includes('height: 100%'));
  assert.ok(body(layout, '.art-v1 .sandbox-background .camp-backdrop img').includes('object-fit: fill'));
  assert.ok(backdropCss.includes('.camp-prepared-plate > :is(canvas, img) { display: block; width: 100%; height: 100%; }'));
  assert.ok(!swift.includes('GeometryReader'), 'StyleBackdrop.swift should not fit the backdrop to a proportion');
});

test('every scene has its plates in the app, and the biomes point at scenes', () => {
  assert.deepEqual(Object.keys(backdrop.horizons).sort(), Object.keys(scenes).sort());
  for (const id of Object.keys(scenes)) {
    for (const kind of ['terrain', 'ground', ...(id === '01-lake' ? [] : ['details'])]) {
      assert.ok(existsSync(new URL(`v1-${kind}-${id}.imageset/art.png`, catalog)), `${kind} of ${id}`);
    }
  }
  for (const [biome, scene] of Object.entries(backdrop.biomes)) {
    assert.ok(JOURNEY_BIOMES[biome], biome);
    assert.ok(scenes[scene], scene);
  }
});
