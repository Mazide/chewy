import test from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import { JOURNEY_STOPS } from './journey-world.js';

// The app draws a stop of the journey as the story «Путешествие · Живой лагерь» does: chewy/chewy/JourneyBackdrop.swift
// paints the sky of CampBackdrop.jsx down to the stop's skyline, the stop's ground that
// scripts/export-journey-backdrops.mjs writes from JourneyBackdrop.jsx, and the birds and the air
// that JourneyBackdrop.jsx writes inline. StoryDesign.json carries the numbers of journey-camp.css.
// These tests keep the app's numbers and inline code the story's.
const read = path => readFileSync(new URL(path, import.meta.url), 'utf8');
const jsx = read('./JourneyBackdrop.jsx');
const css = read('./journey-camp.css');
const swift = read('../../../chewy/chewy/JourneyBackdrop.swift');
const design = JSON.parse(read('../../../chewy/chewy/StoryArt/StoryDesign.json'));
const cases = JSON.parse(read('../../../chewy/chewyTests/CampSceneCases.json'));
const { journey } = design;

// Rules of a stylesheet with the media query they sit in; attribute quotes dropped.
function rules(text) {
  const found = [];
  const part = /@media([^{]+)\{|([^{}]+)\{([^{}]*)\}|\}/g;
  let media = null;
  for (const [, query, selectors, body] of text.replace(/\/\*[\s\S]*?\*\//g, '').matchAll(part)) {
    if (query !== undefined) media = query.replace(/\s+/g, '');
    else if (selectors === undefined) media = null;
    else found.push({ media, selectors: selectors.replace(/"/g, '').split(',').map(s => s.trim()), body });
  }
  return found;
}
const sheet = rules(css);
const body = (selector, media = null) => {
  const rule = sheet.find(rule => rule.media === media && rule.selectors.includes(selector));
  assert.ok(rule, `journey-camp.css has no rule for ${selector}`);
  return rule.body;
};
const part = (text, name) => {
  const value = new RegExp('--' + name + ':\\s*([\\d.]+)%').exec(text);
  return value ? +(value[1] / 100).toFixed(6) : undefined;
};

test('the app follows the stops of the journey', () => {
  assert.deepEqual(design.stops.map(({ name, biome }) => [name, biome]), JOURNEY_STOPS.map(({ name, biome }) => [name, biome]));
  // Every third stop has the same variant, and the app has the places of the three.
  assert.ok(jsx.includes("id:'stop-'+(i+1),variant:i%3"));
  assert.ok(swift.includes('"journey-stop-\\(stop + 1)"'));
  assert.equal(journey.places.length, 3);
});

test('every stop has its ground in the app', () => {
  JOURNEY_STOPS.forEach((stop, i) => {
    const file = new URL(`../../../chewy/chewy/StoryArt/Journey/journey-stop-${i + 1}.svg`, import.meta.url);
    assert.ok(existsSync(file), stop.name);
    const svg = readFileSync(file, 'utf8');
    assert.match(svg, /^<svg viewBox="0 0 390 844" preserveAspectRatio="none" stroke="#343529"/, stop.name);
    assert.doesNotMatch(svg, /class=|style=/, stop.name);
  });
});

test('the sky and the light of a stop are the story’s', () => {
  const [, high, coast, other] = /horizon=\{\['snow','alpine'\]\.includes\(b\)\?(\d+):b==='coast'\?(\d+):(\d+)\}/.exec(jsx);
  assert.deepEqual(journey.horizons, { snow: +high, alpine: +high, coast: +coast });
  assert.equal(journey.horizon, +other);
  const backdropCss = read('./camp-backdrop.css');
  assert.ok(backdropCss.includes(`.camp-backdrop[data-phase=evening] .camp-backdrop-base { filter: ${journey.tints.evening}; }`));
  assert.ok(css.includes(`.art-v1[data-stop] .journey-view[data-phase=night] .camp-backdrop-base {filter:${journey.tints.night}}`));
  assert.deepEqual(Object.keys(journey.tints).sort(), ['evening', 'night']);
  // The fire lights Chewy and the supplies in the evening and at night while it burns.
  const lit = '.art-v1[data-stop][data-atmosphere=true]:not([data-stage=0]) :is(.sandbox-time-evening,.sandbox-time-night) [data-scene-object=';
  const { color, opacity, pieces } = journey.firelight;
  assert.deepEqual(Object.keys(pieces).sort(), ['hero', 'provisions']);
  for (const [zone, { filter, shadow }] of Object.entries(pieces)) {
    const found = sheet.find(rule => rule.selectors.join(',') === lit + zone + ']');
    assert.ok(found, zone);
    const [, own, x, y, blur, hex, alpha] = /filter:\s*(.+?)\s+drop-shadow\((-?\d+)px (\d+)px (\d+)px (#[0-9a-f]{6})([0-9a-f]{2})\)/.exec(found.body);
    assert.equal(filter, own, zone);
    assert.deepEqual(shadow, [+x, +y, +blur], zone);
    assert.equal(color, hex);
    assert.ok(Math.abs(opacity - parseInt(alpha, 16) / 255) < 1e-9);
  }
});

// What a variant of a stop moves, by the rules of journey-camp.css.
function stopPlaces() {
  const fuel = body('.art-v1[data-stop] [data-scene-object=fuel]');
  return [0, 1, 2].map(variant => {
    const places = { fuel: { x: part(fuel, 'x'), ground: part(fuel, 'ground') } };
    if (variant) {
      places.fuel.x = part(body(`.art-v1[data-stop][data-variant=${variant}] [data-scene-object=fuel]`), 'x');
      const pet = body(`.art-v1[data-variant=${variant}] [data-scene-object=pet]`);
      places.pet = { x: part(pet, 'x'), ground: part(pet, 'ground') };
    }
    const garden = sheet.find(rule => !rule.media && rule.selectors.includes(`.art-v1[data-variant=${variant}] [data-scene-object=garden]`));
    if (garden) places.garden = { ground: part(garden.body, 'ground') };
    return places;
  });
}

test('a stop moves the fire, the pet and the garden as the story does', () => {
  assert.deepEqual(journey.places, stopPlaces());
  const [, height] = /@media\(max-height:(\d+)px\)\{\s*\.art-v1\[data-stop\] \[data-scene-object=hero\] \{--size:(\d+)%\}/.exec(css) ?? [];
  assert.equal(journey.short.height, +height);
  assert.deepEqual(journey.short.sizes, { hero: part(body('.art-v1[data-stop] [data-scene-object=hero]', `(max-height:${height}px)`), 'size') });
});

test('the places of a stop give the rooms the browser lays out', () => {
  const looks = Object.fromEntries(cases.args.split(';').map(pair => pair.split(':')));
  for (const { width, height, rooms, stops } of cases.screens) {
    assert.equal(stops.length, journey.places.length);
    stops.forEach((measured, variant) => {
      for (const [zone, room] of Object.entries(measured)) {
        const plain = rooms[zone];
        const shift = journey.places[variant][zone] ?? {};
        const size = height <= journey.short.height && journey.short.sizes[zone];
        // A stop only moves a room, or makes it narrower on a short screen: the rest is the plain camp's.
        const wide = size ? width * size : plain[2];
        const tall = size ? plain[3] * wide / plain[2] : plain[3];
        const x = shift.x !== undefined ? width * shift.x - wide / 2 : plain[0] + plain[2] / 2 - wide / 2;
        const ground = shift.ground !== undefined ? height * shift.ground : plain[1] + plain[3];
        const expected = [x, ground - tall, wide, tall];
        expected.forEach((value, i) => assert.ok(Math.abs(value - room[i]) < .5,
          `${zone} at variant ${variant} on ${width} × ${height} (${looks.supplies}): ${expected} ≠ ${room}`));
      }
    });
  }
});

test('what the birds and the air write inline is written the same in the app', () => {
  const pairs = [
    ['const flakes=b===\'snow\', leaves=b===\'grove\', dark=phase===\'night\';', 'biome == "snow"'],
    ['const flakes=b===\'snow\', leaves=b===\'grove\'', 'biome == "grove"'],
    ["const flies=dark&&['lake','meadow','forest','mushroom'].includes(b);", '["lake", "meadow", "forest", "mushroom"].contains(biome)'],
    ['const birds=atmosphere&&!dark&&!flakes', 'phase != .night && !flakes'],
    ['stroke="#34483c" strokeWidth="2.4" strokeLinecap="round"', 'Color(css: "#34483c")), style: StrokeStyle(lineWidth: 2.4, lineCap: .round)'],
    ['repeat(flakes?58:flies?15:9', 'flakes ? 58 : flies ? 15 : 9'],
    ['translate(${(i*137+v*57)%390} ${flies?233+(i*41)%348:(i*127)%820-80})',
      'Double((i * 137 + variant * 57) % 390)'],
    ['flies?233+(i*41)%348:(i*127)%820-80', 'flies ? 233 + (i * 41) % 348 : (i * 127) % 820 - 80'],
    ["animationDelay:-i*1.73+'s',animationDuration:(flies?3+i%4:6+i%7)+'s'", 'Double(i) * 1.73'],
    ['flies?3+i%4:6+i%7', 'flies ? 3 + i % 4 : 6 + i % 7'],
    ["fill={i%2?'#da893f':'#efbd50'} stroke=\"#755332\"", 'i % 2 == 1 ? "#da893f" : "#efbd50"'],
    ['stroke="#755332"', 'Color(css: "#755332")), lineWidth: 1'],
    ["r={flies?2:i%3*.6+1} fill={flies?'#fff596':'#fff'}", 'flies ? 2 : CGFloat(i % 3) * 0.6 + 1'],
    ["fill={flies?'#fff596':'#fff'}", 'Color(css: "#fff596")'],
  ];
  for (const [story, app] of pairs) {
    assert.ok(jsx.includes(story), `JourneyBackdrop.jsx no longer writes ${story}`);
    assert.ok(swift.includes(app), `JourneyBackdrop.swift should write ${app} for ${story}`);
  }
  for (const [, d] of jsx.slice(jsx.indexOf('const birds='), jsx.indexOf('if(camp.plate)')).matchAll(/ d="([^"]+)"/g)) {
    assert.ok(swift.includes(`"${d}"`), `path ${d}`);
  }
  const stylesheet = [
    ['[data-live=true] .journey-birds {animation:journey-cross 29s linear infinite}', 'time / 29'],
    ['@keyframes journey-cross {from{transform:translate(-155px,16px)}to{transform:translate(580px,-55px)}}', 'CGSize(width: -155 + 735 * p, height: 16 - 71 * p)'],
    ['[data-live=true] .journey-fall {animation:journey-fall linear infinite}', '`journey-fall`, linear'],
    ['@keyframes journey-fall {0%{opacity:0}20%,75%{opacity:.85}50%{transform:translate(-26px,75px) rotate(100deg)}100%{opacity:0;transform:translate(16px,160px) rotate(260deg)}}',
      'let opacity = p < 0.2 ? 0.85 * p / 0.2 : p < 0.75 ? 0.85 : 0.85 * (1 - p) / 0.25'],
    ['50%{transform:translate(-26px,75px) rotate(100deg)}', 'return (opacity, -26 * t, 75 * t, 100 * t)'],
    ['100%{opacity:0;transform:translate(16px,160px) rotate(260deg)}', 'return (opacity, -26 + 42 * t, 75 + 85 * t, 100 + 160 * t)'],
    ['[data-live=true] .journey-fly {animation:journey-fly ease-in-out infinite alternate}', 'if Int(cycles.rounded(.down)) % 2 == 1 { p = 1 - p }'],
    ['@keyframes journey-fly {0%{opacity:.15}50%{opacity:1;transform:translate(12px,-19px)}100%{opacity:.2;transform:translate(-9px,-27px)}}',
      'return (0.15 + 0.85 * t, 12 * t, -19 * t)'],
    ['100%{opacity:.2;transform:translate(-9px,-27px)}', 'return (1 - 0.8 * t, 12 - 21 * t, -19 - 8 * t)'],
    ['.journey-fly {filter:drop-shadow(0 0 4px #fff474)}', '.shadow(color: Color(css: "#fff474"), radius: 2)'],
  ];
  for (const [story, app] of stylesheet) {
    assert.ok(css.includes(story), `journey-camp.css no longer writes ${story}`);
    assert.ok(swift.includes(app), `JourneyBackdrop.swift should write ${app} for ${story}`);
  }
});

test('the ground of a stop moves only as the export knows', () => {
  // scripts/export-journey-backdrops.mjs turns these classes into SMIL; a new one needs it too.
  const exporter = read('../../scripts/export-journey-backdrops.mjs');
  const base = jsx.slice(0, jsx.indexOf('export function JourneyBackdrop'));
  const classes = [...base.matchAll(/className="([\w-]+)"/g)].map(([, name]) => name);
  assert.deepEqual([...new Set(classes)].sort(), ['journey-grass', 'journey-mill', 'journey-ripple']);
  assert.ok(exporter.includes("const moving=['journey-grass','journey-ripple','journey-mill'];"));
});
