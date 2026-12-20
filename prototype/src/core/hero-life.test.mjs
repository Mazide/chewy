import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

// The app's Chewy keeps the face and the living head of the story «Путешествие · Живой лагерь»:
// chewy/chewy/HeroFace.swift draws the poses of ChewyFace.jsx, and StoryHero.swift turns the
// head, the gaze and the fringe as journey-camp.css does. The numbers live in the section `hero`
// of StoryDesign.json; these tests keep them the story's.
const read = path => readFileSync(new URL(path, import.meta.url), 'utf8');
const face = read('./ChewyFace.jsx');
const css = read('./journey-camp.css').replace(/\/\*[\s\S]*?\*\//g, '');
const swift = read('../../../chewy/chewy/HeroFace.swift');
const { hero } = JSON.parse(read('../../../chewy/chewy/StoryArt/StoryDesign.json'));

// An object literal of the component, read as the browser reads it.
function literal(name, scope = {}) {
  const start = face.indexOf(name + '={');
  assert.ok(start >= 0, name);
  let depth = 0, end = start + name.length + 1;
  do {
    if (face[end] === '{') depth++;
    if (face[end] === '}') depth--;
    end++;
  } while (depth > 0);
  return new Function(...Object.keys(scope), 'return ' + face.slice(start + name.length + 1, end))(...Object.values(scope));
}

test('the poses of the face are the story\'s', () => {
  const base = literal('const base');
  const expressions = literal('export const expressions', { base });
  assert.deepEqual(hero.face.base, base);
  assert.deepEqual(Object.keys(hero.face.expressions).sort(), Object.keys(expressions).sort());
  for (const [name, [, pose]] of Object.entries(expressions)) {
    assert.deepEqual({ ...base, ...hero.face.expressions[name] }, { ...base, ...pose }, name);
  }
});

test('a pose changes as the story changes it', () => {
  const [, sleeping, surprised, other] = face.match(/name==='sleeping'\?(\d+):name==='surprised'\?(\d+):(\d+)/).map(Number);
  assert.deepEqual(hero.face.seconds, { sleeping: sleeping / 1000, surprised: surprised / 1000, other: other / 1000 });
  const [, head, mouth] = face.match(/\['tilt','nod'\]\.includes\(key\) \? ([\d.]+) : \['smile','open'\]\.includes\(key\) \? ([\d.]+)/);
  assert.deepEqual(hero.face.delays, { tilt: +head, nod: +head, smile: +mouth, open: +mouth });
  const [, x, y] = face.match(/rotate\(\$\{p\.tilt\} (\d+) (\d+)\)/);
  assert.deepEqual(hero.pivots.tilt, [+x, +y]);
});

test('the app draws the features of the story', () => {
  // The shapes are code on both sides: the formulas must read the same.
  const pairs = [
    ['const cx=253+p.x*.32,cy=p.mouthY+p.y*.36+(moustache?10:0)', 'let cx = 253 + p["x"] * 0.32'],
    ['const handle=span*(.33+p.round*.94)', 'let handle = span * (0.33 + p["round"] * 0.94)'],
    ['const top=4*smile/3, bottom=4*(smile+open)/3', 'let top = 4 * smile / 3'],
    ['[171,334].map(x=><ellipse key={x} cx={x} cy="246" rx="18" ry="8" fill="#dd785a"', 'for x in [171.0, 334.0]'],
    ['[196,310].map(x=><ellipse key={x} cx={x} cy="218" rx={p.width} ry={p.height}/>)', 'for x in [196.0, 310.0]'],
    ['d={`M${x-17} 219q17 ${-2*p.bend} 34 0`}', 'lid.addQuadCurve(to: CGPoint(x: x + 17, y: 219), control: CGPoint(x: x, y: 219 - 2 * p["bend"]))'],
    ['d={`M${x-14} ${192-p.raise*(i?1:.6)}q13 -8 27 -1`}', 'let brow = 192 - p["raise"] * (x > 200 ? 1 : 0.6)'],
    ['fill={open>.1?\'#743e31\':\'none\'}', 'open > 0.1'],
    ['{open>4&&smile>0&&<path stroke="none" fill="#f39b7b"', 'if open > 4, smile > 0'],
  ];
  for (const [story, app] of pairs) {
    assert.ok(face.includes(story), 'story: ' + story);
    assert.ok(swift.includes(app), 'app: ' + app);
  }
  for (const colour of ['#dd785a', '#743e31', '#f39b7b']) assert.ok(swift.includes(colour), colour);
});

test('the head lives as the stop\'s head does', () => {
  const keyframes = name => {
    const body = css.match(new RegExp('@keyframes ' + name + ' \\{(.+?)\\}\\n'))[1];
    const keys = [];
    for (const [, stops, value] of body.matchAll(/([\d.%,]+)\{[a-z]+:([^}]+)\}/g)) {
      const numbers = [...value.matchAll(/-?[\d.]+/g)].map(Number);
      for (const stop of stops.split(',')) keys.push([parseFloat(stop) / 100, ...numbers]);
    }
    return keys.sort((a, b) => a[0] - b[0]);
  };
  const seconds = name => Number(css.match(new RegExp('animation:' + name + ' ([\\d.]+)s ease-in-out infinite'))[1]);
  assert.deepEqual(hero.life.glance, { seconds: seconds('chewy-glance'), keys: keyframes('chewy-glance') });
  assert.deepEqual(hero.life.tuft, { seconds: seconds('chewy-tuft'), keys: keyframes('chewy-tuft') });
  const watch = keyframes('chewy-watch').map(([t, x, y]) => [t, x, y]);
  assert.deepEqual(hero.life.watch, { seconds: seconds('chewy-watch'), keys: watch });
  const origin = name => css.match(new RegExp('\\.art-v1\\[data-stop\\] \\.' + name + ' \\{transform-origin:(\\d+)px (\\d+)px\\}'))
    .slice(1).map(Number);
  assert.deepEqual(hero.pivots.head, origin('chewy-head'));
  assert.deepEqual(hero.pivots.gaze, origin('chewy-gaze'));
  assert.deepEqual(hero.pivots.fringe, origin('chewy-fringe'));
  assert.equal(hero.life.squeeze, Number(css.match(/\.chewy-gaze \{transform:translate\(var\(--sight,0px\),var\(--down,0px\)\) scaleX\(([\d.]+)\)\}/)[1]));
  assert.equal(hero.life.settle, Number(css.match(/:is\(\.chewy-head,\.chewy-gaze,\.chewy-fringe\)\{transition:transform ([\d.]+)s ease-out\}/)[1]));
});
