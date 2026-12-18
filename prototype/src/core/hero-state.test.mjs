import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { HERO_DEMO_TIMING, resolveHeroState, shouldWelcomeBack } from './hero-state.js';
import { HERO_WORDS } from './hero-words.js';
import { resolveDayPhase } from './journey-world.js';

// The same cases check the app in chewy/chewyTests/RewardRuleTests.swift.
const cases = JSON.parse(readFileSync(new URL('../../../chewy/chewyTests/HeroCases.json', import.meta.url), 'utf8'));

const now = new Date(2026, 9, 29, 12).getTime();

test('the hero is calmly idle without a recent photo or a return event', () => {
  assert.equal(resolveHeroState({ now }), 'idle');
  assert.equal(resolveHeroState({ now, lastPhotoAt: now - 30 * 24 * 3600000 }), 'idle');
  for (const phase of ['morning', 'day', 'evening']) {
    assert.equal(resolveHeroState({ phase, now }), 'idle');
  }
});

test('a first photo makes the hero happy immediately without requiring an analysis', () => {
  assert.equal(resolveHeroState({ now, lastPhotoAt: now }), 'happy');
  assert.equal(resolveHeroState({ now, lastPhotoAt: now - HERO_DEMO_TIMING.happyMs + 1 }), 'happy');
  assert.equal(resolveHeroState({ now, lastPhotoAt: now - HERO_DEMO_TIMING.happyMs }), 'idle');
  assert.equal(resolveHeroState({ now, lastPhotoAt: now + 1 }), 'idle');
});

test('sleep takes precedence over both a photo and a warm return', () => {
  assert.equal(resolveHeroState({ phase: 'night', now }), 'sleeping');
  assert.equal(resolveHeroState({ phase: 'night', now, lastPhotoAt: now, returning: true }), 'sleeping');
  assert.equal(resolveHeroState({ phase: 'night', now, returning: true }), 'sleeping');
});

test('returning is an explicit event and a new photo takes precedence during the day', () => {
  assert.equal(resolveHeroState({ now, returning: true }), 'returning');
  assert.equal(resolveHeroState({ now, returning: true, lastPhotoAt: now }), 'happy');
  assert.equal(resolveHeroState({ now, returning: false }), 'idle');
});

test('a welcome requires a previous visit and enough elapsed demo time', () => {
  assert.equal(shouldWelcomeBack(null, now), false);
  assert.equal(shouldWelcomeBack(undefined, now), false);
  assert.equal(shouldWelcomeBack(now, now), false);
  assert.equal(shouldWelcomeBack(now + 1, now), false);
  assert.equal(shouldWelcomeBack(now - HERO_DEMO_TIMING.returnAfterMs + 1, now), false);
  assert.equal(shouldWelcomeBack(now - HERO_DEMO_TIMING.returnAfterMs, now), true);
  assert.equal(shouldWelcomeBack(now - 30 * 24 * 3600000, now), true);
  assert.equal(shouldWelcomeBack(now, now + HERO_DEMO_TIMING.returnAfterMs), true);
});

test('invalid timestamps do not create happiness or a welcome', () => {
  for (const value of [undefined, null, NaN, Infinity, '']) {
    assert.equal(resolveHeroState({ now, lastPhotoAt: value }), 'idle');
    assert.equal(shouldWelcomeBack(value, now), false);
    assert.equal(shouldWelcomeBack(now, value), false);
  }
  assert.equal(resolveHeroState({ now: NaN, lastPhotoAt: now }), 'idle');
});

test('the app and Storybook resolve the same hero states', () => {
  assert.ok(cases.states.length >= 10);
  for (const item of cases.states) {
    // The camp takes its phase from the London clock; in January that is UTC.
    const phase = resolveDayPhase('auto', new Date(Date.UTC(2026, 0, 15, item.hour)));
    const lastPhotoAt = item.sincePhoto == null ? null : now - item.sincePhoto * 1000;
    assert.equal(resolveHeroState({ phase, now, lastPhotoAt, returning: item.returning }), item.state, JSON.stringify(item));
  }
  for (const item of cases.returns) {
    const lastSeenAt = item.away == null ? null : now - item.away * 1000;
    assert.equal(shouldWelcomeBack(lastSeenAt, now), item.returning, JSON.stringify(item));
  }
});

test('the app and Storybook say the same about the hero', () => {
  assert.deepEqual({ ...HERO_WORDS }, cases.words);
});
