import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { INTRO_WORDS } from './onboarding-words.js';

// The same words check the app in chewy/chewyTests/IntroTextTests.swift.
const cases = JSON.parse(readFileSync(new URL('../../../chewy/chewyTests/IntroCases.json', import.meta.url), 'utf8'));

test('the first meeting says the same as in the app', () => {
  const { about, ...words } = cases;
  assert.equal(typeof about, 'string');
  assert.deepEqual(JSON.parse(JSON.stringify(INTRO_WORDS)), words);
});

test('every product of the example names its own camp object', () => {
  const metrics = INTRO_WORDS.products.map(product => product.metric);
  assert.deepEqual(metrics, ['protein', 'carbs', 'plants']);
});
