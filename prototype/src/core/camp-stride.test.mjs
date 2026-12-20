import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { strideFrame, legContour } from './camp-stride.js';

// The app's Chewy steps as the story's: chewy/chewy/Logic/CampStride.swift ports camp-stride.js,
// and chewy/chewy/HeroStep.swift builds the stepping legs as CustomChewy.jsx does.
const read = path => readFileSync(new URL(path, import.meta.url), 'utf8');
const numbers = d => d.match(/-?\d+(\.\d+)?(e-?\d+)?/g).map(Number);
const close = (a, b, what) => assert.ok(Math.abs(a - b) < 1e-6, `${what}: ${a} ≠ ${b}`);

test('the shared stride cases are the story\'s', () => {
  const cases = JSON.parse(read('../../../chewy/chewyTests/StrideCases.json'));
  assert.equal(cases.length, 45);
  for (const c of cases) {
    const frame = strideFrame(c.t, c.steps, c.dx, c.dy, c.width);
    for (const key of ['turn', 'facing', 'rise', 'lean']) close(frame[key], c[key], key);
    frame.legs.forEach((leg, i) => {
      for (const key of ['kneeX', 'kneeY', 'shift', 'footY', 'arm']) close(leg[key], c.legs[i][key], key);
      close(+leg.boot.match(/rotate\((-?[\d.e-]+)deg\)/)[1], c.legs[i].turn, 'boot');
      assert.match(leg.boot, /^translate\(-?[\d.e-]+px,-?[\d.e-]+px\) rotate/);
      for (const cut of ['trousers', 'shorts', 'cargo']) {
        numbers(legContour(leg, i, cut)).forEach((value, j) => close(value, c.contours[cut][i][j], cut));
      }
    });
  }
  assert.match(read('./camp-stride.js'), /return `M\$\{hip-w\} \$\{h\} L\$\{knee-w\} \$\{y-14\} Q\$\{knee-w\} \$\{y\} \$\{knee-w\+\(ankle-knee\)\*\.12\} \$\{y\+14\} L\$\{ankle-w\} \$\{end\} L\$\{ankle\+w\} \$\{end\} L\$\{knee\+w\+\(ankle-knee\)\*\.12\} \$\{y\+14\} Q\$\{knee\+w\} \$\{y\} \$\{knee\+w\} \$\{y-14\} L\$\{hip\+w\} \$\{h\}Z`/);
});

test('the stepping hero is built as CustomChewy builds it', () => {
  const chewy = read('./CustomChewy.jsx');
  const swift = read('../../../chewy/chewy/Logic/CampStride.swift');
  const hero = read('../../../chewy/chewy/StoryHero.swift');
  assert.match(chewy, /const hem=cut==='shorts'\?747:690;/);
  assert.match(swift, /cut == "shorts" \? 747 : 690/);
  assert.match(chewy, /transformOrigin:\(i\?361:150\)\+'px 925px'/);
  assert.match(swift, /CGPoint\(x: 150, y: 925\), CGPoint\(x: 361, y: 925\)/);
  assert.match(chewy, /<rect x=\{i\*253\} width="253" height="1060"\/>/);
  assert.match(swift, /static let middle: Double = 253/);
  assert.match(chewy, /fill=\{cut==='shorts'\?skin:pants\}/);
  assert.match(hero, /bottom == "shorts" \? Self\.paint\("skin", skin\) : Self\.paint\("trousers", trousers\)/);
  assert.match(chewy, /translate\(\$\{stride\.facing\*9-1\} \$\{-6\.5-stride\.rise\*stride\.turn\*12\}\)/);
  assert.match(hero, /CGSize\(width: \$0\.facing \* 9, height: -\$0\.rise \* \$0\.turn \* 12\)/);
  // The walk drives the stride with the eased share of its way, as useCampTravel.js does.
  assert.match(read('./useCampTravel.js'), /const distanceAt=t=>t\*t\*\(3-2\*t\);/);
  assert.match(read('./useCampTravel.js'), /driver\.current\?\.\(strideFrame\(distanceAt\(t\),steps,-x,-y,goal\.width\)\)/);
  assert.match(hero, /at: t \* t \* \(3 - 2 \* t\), steps: walk\.steps, dx: -walk\.shift\.width, dy: -walk\.shift\.height,\s+width: walk\.to\.width/);
});
