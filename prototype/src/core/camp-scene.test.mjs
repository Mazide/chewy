import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

// The camp stands the same in the story «B · В стиле Чуви» and in the app. The stylesheet places the pieces,
// StoryDesign.json carries the same places to iOS, and CampSceneCases.json holds what the browser lays out
// (scripts/check-camp-scene.mjs measures it). chewy/chewyTests/CampSceneTests.swift reads the same cases.
const read = path => readFileSync(new URL(path, import.meta.url), 'utf8');
const design = JSON.parse(read('../../../chewy/chewy/StoryArt/StoryDesign.json'));
const cases = JSON.parse(read('../../../chewy/chewyTests/CampSceneCases.json'));

// Selectors of a rule, split at the commas outside brackets. `.a:is(b,c) d` stands for `.ab d` and `.ac d`.
function selectorsOf(list) {
  const found = [];
  let depth = 0, start = 0;
  for (let i = 0; i <= list.length; i++) {
    if (list[i] === '(') depth += 1;
    else if (list[i] === ')') depth -= 1;
    else if (i === list.length || (list[i] === ',' && depth === 0)) {
      found.push(list.slice(start, i).trim());
      start = i + 1;
    }
  }
  return found.flatMap(selector => {
    const is = /^(.*?):is\(([^()]*)\)(.*)$/.exec(selector);
    return is ? is[2].split(',').map(choice => is[1] + choice.trim() + is[3]) : [selector];
  });
}

// Rules of the stylesheet with the media query they sit in, if any.
function rules(css) {
  const found = [];
  const part = /@media([^{]+)\{|([^{}]+)\{([^{}]*)\}|\}/g;
  let media = null;
  for (const [, query, selectors, body] of css.replace(/\/\*[\s\S]*?\*\//g, '').matchAll(part)) {
    if (query !== undefined) media = query.trim();
    else if (selectors === undefined) media = null;
    else found.push({ media, selectors: selectorsOf(selectors), body });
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
const slots = { workshop: 'shelter', provisions: 'supplies', garden: 'garden', fuel: 'fire' };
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
      const ground = height * ((own && part(own.body, 'ground')) ?? (height <= shortScreen ? at.shortGround ?? at.ground : at.ground));
      const room = [width * x - wide / 2, ground - tall, wide, tall];
      room.forEach((value, i) => assert.ok(Math.abs(value - rooms[zone][i]) < .5, `${zone} on ${width} × ${height}: ${room}`));
    }
  }
});

test('another look of a piece is as wide in the app as in the scene', () => {
  const looks = [...design.components, ...design.alternatives];
  const seen = new Set();
  let checked = 0;
  for (const { selectors, body, media } of sheet) {
    for (const selector of selectors) {
      const [, id, zone] = /^\.art-v1\[data-\w+="([\w-]+)"\] \[data-scene-object="(\w+)"\]$/.exec(selector) ?? [];
      const look = looks.find(item => item.id === id && item.zone === zone);
      if (!look || media) continue;
      seen.add(id);
      for (const name of ['size', 'x', 'ground']) {
        if (part(body, name) === undefined) continue;
        assert.equal(look[name], part(body, name), `${id}: ${name}`);
        checked += 1;
      }
      const [across, high] = shape(body) ?? [];
      if (across) {
        assert.ok(Math.abs(look.ratio - across / high) < 1e-9, `${id}: shape ${across}/${high}, ratio ${look.ratio}`);
        checked += 1;
      }
    }
  }
  // Every look the story offers in a slot is a look of the app.
  for (const id of ['tipi', 'hammock', 'strawberries', 'sunflowers', 'provisions-shelf', 'provisions-crate', 'provisions-sack', 'provisions-picnic']) {
    assert.ok(seen.has(id), id);
  }
  assert.ok(checked >= 20);
});

// `.art-v1 .camp-decor` puts a light up in the middle of the clearing; a light may bring its own width and left edge.
const decor = (body, name) => {
  const value = new RegExp('(?:^|[;{\\s])' + name + ':\\s*([\\d.]+)%').exec(body);
  return value ? +(value[1] / 100).toFixed(6) : undefined;
};
test('a light stands where the story puts it up and as the browser lays it out', () => {
  const [base] = find('.art-v1 .camp-decor');
  assert.equal(design.lights.length, 3);
  for (const light of design.lights) {
    const [own] = find(`.art-v1 .camp-decor[data-light="${light.id}"]`);
    const width = (own && decor(own.body, 'width')) ?? decor(base.body, 'width');
    const left = (own && decor(own.body, 'left')) ?? decor(base.body, 'left');
    assert.equal(light.size, width, `${light.id}: width`);
    assert.ok(Math.abs(light.x - (left + width / 2)) < 1e-9, `${light.id}: centre`);
    assert.ok(Math.abs(light.ground - (1 - decor(base.body, 'bottom'))) < 1e-9, `${light.id}: ground`);
    for (const { width: w, height: h, lights } of cases.screens) {
      const wide = w * light.size, tall = wide / light.ratio;
      const room = [w * light.x - wide / 2, h * light.ground - tall, wide, tall];
      room.forEach((value, i) => assert.ok(Math.abs(value - lights[light.id][i]) < .5, `${light.id} on ${w} × ${h}: ${room}`));
    }
  }
});
