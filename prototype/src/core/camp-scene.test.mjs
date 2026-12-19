import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

// The camp stands the same in the story «B · В стиле Чуви» and in the app. The stylesheet places the pieces,
// StoryDesign.json carries the same places to iOS, and CampSceneCases.json holds what the browser lays out
// (scripts/check-camp-scene.mjs measures it). chewy/chewyTests/CampSceneTests.swift reads the same cases.
const read = path => readFileSync(new URL(path, import.meta.url), 'utf8');
const design = JSON.parse(read('../../../chewy/chewy/StoryArt/StoryDesign.json'));
const cases = JSON.parse(read('../../../chewy/chewyTests/CampSceneCases.json'));

// Rules of the stylesheet with the media query they sit in, if any.
function rules(css) {
  const found = [];
  const part = /@media([^{]+)\{|([^{}]+)\{([^{}]*)\}|\}/g;
  let media = null;
  for (const [, query, selectors, body] of css.replace(/\/\*[\s\S]*?\*\//g, '').matchAll(part)) {
    if (query !== undefined) media = query.trim();
    else if (selectors === undefined) media = null;
    else found.push({ media, selectors: selectors.split(',').map(selector => selector.trim()), body });
  }
  return found;
}
const sheet = rules(read('./camp-layout-study.css'));
const part = (body, name) => {
  const value = new RegExp('--' + name + ':\\s*([\\d.]+)%').exec(body);
  return value ? +(value[1] / 100).toFixed(6) : undefined;
};
const shape = body => {
  const value = /--shape:\s*([\d.]+)(?:\s*\/\s*([\d.]+))?/.exec(body);
  return value ? [+value[1], +(value[2] ?? 1)] : undefined;
};
const find = (selector, media = null) => sheet.filter(rule => rule.media === media && rule.selectors.includes(selector));
const zones = ['workshop', 'provisions', 'hero', 'garden', 'pet', 'fuel'];
const shortScreen = 720;

function place(zone) {
  const selector = `[data-scene-object="${zone}"]`;
  const [base] = find('.hearth ' + selector);
  const [box] = find('.scene-trial ' + selector);
  const [short] = find('.hearth ' + selector, `(max-height: ${shortScreen}px)`);
  // A drawing of the style may bring its own proportion, as the pet does.
  const [style] = find('.art-v1 ' + selector);
  return {
    x: part(base.body, 'x'), ground: part(base.body, 'ground'), size: part(base.body, 'size'),
    shape: (style && shape(style.body)) ?? shape(box.body),
    ...(short && { shortGround: part(short.body, 'ground') }),
    ...(/scaleX\(-1\)/.test(base.body) && { mirrored: true }),
  };
}

test('the app carries the places of the camp scene', () => {
  for (const zone of zones) assert.deepEqual(design.scene[zone], place(zone), zone);
  // The app tells a short screen by the same height: StoryDesign.shortScreen.
  assert.ok(sheet.some(rule => rule.media === `(max-height: ${shortScreen}px)`));
});

// The story's Controls put a look in each slot, and a look may bring its own width, centre and proportion.
const slots = { workshop: 'shelter', provisions: 'light', garden: 'garden', fuel: 'fire' };
const chosen = Object.fromEntries(cases.args.split(';').map(pair => pair.split(':')));
function look(zone) {
  const id = chosen[slots[zone]];
  return id && find(`.art-v1[data-${slots[zone]}="${id}"] [data-scene-object="${zone}"]`)[0];
}

test('the shared cases measure the looks the app shows by default', () => {
  for (const [zone, slot] of Object.entries(slots)) {
    if (chosen[slot]) assert.equal(design.components.find(item => item.zone === zone)?.id, chosen[slot], zone);
  }
});

test('the places give the rooms the browser lays out', () => {
  assert.ok(cases.screens.some(screen => screen.height <= shortScreen));
  assert.ok(cases.screens.some(screen => screen.height > shortScreen));
  for (const { width, height, rooms } of cases.screens) {
    for (const zone of zones) {
      const at = place(zone);
      const own = look(zone);
      const size = (own && part(own.body, 'size')) ?? at.size;
      const x = (own && part(own.body, 'x')) ?? at.x;
      const [across, high] = (own && shape(own.body)) ?? at.shape;
      const wide = width * size;
      const tall = wide * high / across;
      const ground = height * (height <= shortScreen ? at.shortGround ?? at.ground : at.ground);
      const room = [width * x - wide / 2, ground - tall, wide, tall];
      room.forEach((value, i) => assert.ok(Math.abs(value - rooms[zone][i]) < .5, `${zone} on ${width} × ${height}: ${room}`));
    }
  }
});

test('another look of a piece is as wide in the app as in the scene', () => {
  const looks = [...design.components, ...design.alternatives];
  let checked = 0;
  for (const { selectors, body, media } of sheet) {
    for (const selector of selectors) {
      const [, id, zone] = /^\.art-v1\[data-\w+="([\w-]+)"\] \[data-scene-object="(\w+)"\]$/.exec(selector) ?? [];
      const look = looks.find(item => item.id === id && item.zone === zone);
      if (!look || media) continue;
      for (const [name, key] of [['size', 'size'], ['x', 'x']]) {
        if (part(body, name) === undefined) continue;
        assert.equal(look[key], part(body, name), `${id}: ${name}`);
        checked += 1;
      }
    }
  }
  assert.ok(checked >= 4);
});
