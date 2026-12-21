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
    ['const close=Math.min(1,p.lid/.68)', 'let close = min(1, p["lid"] / 0.68)'],
    ['const sweep=Math.max(0,(p.lid-.32)/.68)', 'let sweep = max(0, (p["lid"] - 0.32) / 0.68)'],
    ['const half=radius+(17-radius)*sweep', 'let half = radius + (17 - radius) * sweep'],
    ['const bend=p.bend*sweep', 'let bend = p["bend"] * sweep'],
    ['strokeWidth={4*p.brow}', 'style: Self.line(4 * p["brow"])'],
    ['fill={open>.1?\'#743e31\':\'none\'}', 'open > 0.1'],
    ['Math.min(1,Math.max(0,(open-4)/10),Math.max(0,smile/5))', 'min(1, max(0, (open - 4) / 10), max(0, smile / 5))'],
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

// While Chewy does something at a stop, chewy/chewy/HeroArms.swift draws the arms of JourneyLife.jsx
// and StoryHero.swift moves him as journey-camp.css does; the numbers are in `hero.actions`.
const life = read('./JourneyLife.jsx');
const arms = read('../../../chewy/chewy/HeroArms.swift');
const { actions } = hero;
const rule = selector => {
  const at = css.indexOf(selector + ' {');
  assert.ok(at >= 0, selector);
  return css.slice(at, css.indexOf('}', at));
};
const keyframes = name => {
  const at = css.indexOf(`@keyframes ${name} {`);
  assert.ok(at >= 0, name);
  let depth = 0, end = css.indexOf('{', at);
  do {
    if (css[end] === '{') depth++;
    if (css[end] === '}') depth--;
    end++;
  } while (depth > 0);
  return css.slice(at, end);
};

test('the arms of an activity are the story\'s paths', () => {
  const drawing = life.slice(life.indexOf('function Hand('), life.indexOf('export function JourneyHero'));
  // Every path, can, water and nut included, is drawn by the app.
  const paths = [...drawing.matchAll(/(?:d=|[?:])\s*["']([Mm][^"']+)["']/g)].map(m => m[1]);
  assert.equal(paths.length, 16);
  for (const d of paths) assert.ok(arms.includes(`"${d}"`), d);
  for (const fill of ['#83a89b', '#e7ba65', '#bfedf4', '#b47443', '#e4b46e']) assert.ok(arms.includes(fill), fill);
  assert.match(drawing, /stroke="#bfedf4" strokeWidth="7" strokeDasharray="11 20"/);
  assert.match(drawing, /strokeWidth="2\.6"/);
  // Each activity's sleeves and hands, by the story's conditions.
  const camp = drawing.slice(drawing.indexOf('function CampArms'));
  const sleeves = [...camp.matchAll(/<path fill=\{fabric\} d=\{([\s\S]*?)\}\/>/g)].map(m => m[1]);
  const hands = [...camp.matchAll(/<Hand skin=\{skin\} x=\{(.*?)\} y=\{(.*?)\} r=\{(.*?)\}\/>/g)].map(m => m.slice(1, 4));
  assert.equal(sleeves.length, 2);
  assert.equal(hands.length, 4);
  assert.equal(camp.match(/\{water\?<Hand/g).length, 2);
  for (const action of ['water', 'pet', 'stock', 'warm']) {
    const value = text => new Function('water', 'pet', 'stock', `return (${text})`)(action === 'water', action === 'pet', action === 'stock');
    const hand = i => hands[action === 'water' ? i : i + 1].map(value).join(', ');
    const row = `"${action}": [Arm(sleeve: "${value(sleeves[0])}", hand: [${hand(0)}]), Arm(sleeve: "${value(sleeves[1])}", hand: [${hand(2)}])]`;
    assert.ok(arms.includes(row), row);
  }
  const [, x, y, r] = drawing.match(/<Hand x=\{(-?\d+)\} y=\{(-?\d+)\} r=\{(-?\d+)\} skin=\{skin\}\/>/);
  assert.ok(arms.includes(`hand: [${x}, ${y}, ${r}])`));
  assert.match(drawing, /translate\(517 0\) scale\(-1 1\)/);
  assert.match(arms, /translationX: 517, y: 0\)\.scaledBy\(x: -1, y: 1\)/);
  assert.match(read('./CustomChewy.jsx'), /fitted \? 'translate\(19\.5 0\) scale\(\.925 1\)'/);
  assert.match(arms, /translationX: 19\.5, y: 0\)\.scaledBy\(x: 0\.925, y: 1\)/);
  assert.match(read('./CustomChewy.jsx'), /const ink = '#24241b';[\s\S]*const linen = '#efeacf';/);
});

test('an activity sets the face, the head and the arms as the story does', () => {
  const hero = life.slice(life.indexOf('export function JourneyHero'));
  const expression = new Function(`return ${hero.match(/\?'idle':(\(\{[^)]*\}\))\[action\]/)[1]}`)();
  assert.deepEqual(actions.expressions, expression);
  const armed = hero.match(/\[([^\]]+)\]\.includes\(action\)\?props=>/)[1].split(',').map(s => s.replace(/'/g, ''));
  assert.deepEqual(actions.arms, [...armed, 'joy']);
  assert.match(hero, /action==='joy'\?HappyArms/);
  assert.deepEqual(actions.asleep, hero.match(/asleep=action==='(\w+)'\|\|action==='(\w+)'/).slice(1));
  assert.match(rule('.journey-asleep .custom-chewy-eyes'), new RegExp(`scale\\(${actions.eyes[0]},${String(actions.eyes[1]).replace('0.', '\\.')}\\)`));
  // The head's turn, the gaze's shift and the fringe's sway of each activity.
  const vars = selector => Object.fromEntries([...rule(selector).matchAll(/--(\w+):(-?\d+)/g)].map(([, k, v]) => [k, +v]));
  const near = vars('.art-v1[data-stop]:is([data-action=stock],[data-action=warm],[data-action=pet])');
  for (const name of ['stock', 'warm', 'pet']) assert.deepEqual(actions.poses[name], near);
  assert.deepEqual(actions.poses.water, vars('.art-v1[data-stop][data-action=water]'));
  assert.deepEqual(actions.poses.joy, vars('.art-v1[data-stop][data-action=joy]'));
  // The hop, the cheer, the lift and the water.
  const percents = text => [...text.matchAll(/([\d.,%]+)\{translate:0 (-?[\d.]+)%?\}/g)]
    .flatMap(([, at, y]) => at.split(',').map(p => [parseFloat(p) / 100, Math.round(y * 1e4) / 1e6])).sort((a, b) => a[0] - b[0]);
  assert.deepEqual(actions.hop.keys, percents(keyframes('chewy-hop')));
  assert.match(css, new RegExp(`chewy-hop ${String(actions.hop.seconds).replace('0.', '\\.')}s ease-in-out`));
  const { cheer, lift, water } = actions;
  assert.match(css, new RegExp(`chewy-cheer ${String(cheer.seconds).replace('0.', '\\.')}s ease-in-out ${cheer.count} alternate`));
  assert.match(keyframes('chewy-cheer'), new RegExp(`rotate\\(${cheer.angle}deg\\)`));
  assert.match(css, new RegExp(`\\.chewy-cheer \\{transform-origin:${cheer.pivot[0]}px ${cheer.pivot[1]}px\\}`));
  assert.match(css, new RegExp(`journey-lift ${String(lift.seconds).replace('0.', '\\.')}s ease-out`));
  assert.match(keyframes('journey-lift'), new RegExp(`from\\{opacity:0;translate:0 ${lift.rise}px\\}`));
  assert.match(css, new RegExp(`journey-water ${String(water.seconds).replace('0.', '\\.')}s linear infinite`));
  assert.match(keyframes('journey-water'), new RegExp(`stroke-dashoffset:${water.offset}`));
  assert.match(css, new RegExp(`transition:left ${String(actions.pet).replace('0.', '\\.')}s ease-in-out,bottom`));
});

test('inside the shelter he shows as the story\'s window shows him', () => {
  const { inside } = actions;
  const box = text => ['left', 'top', 'width', 'height'].map(k => text.match(new RegExp(`(?:^|[;{])${k}:([\\d.]+)%`))?.[1]);
  const base = box(rule('.journey-inside'));
  const frame = (selector, turn) => box(rule(selector)).map((v, i) => +(v ?? base[i]) / 100).concat(turn);
  assert.deepEqual(inside.frames.peek, base.map(v => +v / 100).concat(0));
  assert.deepEqual(inside.frames.sleep, frame('[data-action=sleep] .journey-inside', +rule('[data-action=sleep] .journey-inside').match(/rotate\((-?\d+)deg\)/)[1]));
  assert.deepEqual(inside.frames.rest, frame('[data-action=rest] .journey-inside', +rule('[data-action=rest] .journey-inside').match(/rotate\((-?\d+)deg\)/)[1]));
  const [rx, ry, cx, cy] = rule('.journey-inside').match(/ellipse\((\d+)% (\d+)% at (\d+)% (\d+)%\)/).slice(1).map(v => +v / 100);
  assert.deepEqual(inside.clip, [rx, ry, cx, cy]);
  // He dozes there and back, or ducks into the tent and peeks out again.
  assert.match(css, /journey-doze 3s ease-in-out infinite alternate/);
  assert.equal(inside.doze.seconds, 6);
  assert.match(keyframes('journey-doze'), new RegExp(`translateY\\(${inside.doze.keys[1][1] * 100}%\\)`));
  assert.match(css, new RegExp(`journey-peek ${inside.peek.seconds}s ease-in-out infinite`));
  const peek = [...keyframes('journey-peek').matchAll(/([\d%,]+)\{transform:translateY\((\d+)%?\)\}/g)]
    .flatMap(([, at, y]) => at.split(',').map(p => [parseFloat(p) / 100, Math.round(y * 1e4) / 1e6])).sort((a, b) => a[0] - b[0]);
  assert.deepEqual(inside.peek.keys, peek);
  assert.match(css, new RegExp(`journey-emerge ${String(inside.emerge.seconds).replace('0.', '\\.')}s ease-out`));
  assert.match(keyframes('journey-emerge'), new RegExp(`translate:0 ${inside.emerge.rise}px`));
});
