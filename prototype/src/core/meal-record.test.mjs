import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { recordObjects, recordOutcome } from './meal-record.js';
import { demoMealName } from './food-assessment.js';

const examples = JSON.parse(readFileSync(new URL('../../../chewy/chewyTests/MealRuleCases.json', import.meta.url)));
const objects = recordObjects({ applied:{} });
const directions = { protein:'protein', carbs:'fiberRichCarbs', fats:'unsaturatedFats', plants:'vegetablesFruit' };

test('every clear product is placed under each piece it fed or shown once on its own', () => {
  for (const example of examples.meals) {
    const supplies = {};
    for (const [metric, direction] of Object.entries(directions)) {
      const share = example.contribution[direction];
      if (share) supplies[metric] = [share.amount, share.sources.join(', ')];
    }
    const { reading, pieces, loose } = recordOutcome({ assessment:{ ...example, supplies } }, null, objects);
    assert.equal(reading.headline, example.headline, example.name);
    assert.deepEqual(reading.unclear, example.shown.unclear);
    assert.deepEqual(reading.named, example.shown.named);
    assert.deepEqual(pieces.map(item => item.metric), Object.keys(supplies));
    for (const item of pieces) {
      assert.deepEqual(item.sources, example.contribution[directions[item.metric]].sources.map(name => name.trim().toLocaleLowerCase('ru')));
    }
    const placed = pieces.flatMap(item => item.sources);
    assert.deepEqual([...new Set([...placed, ...loose])].sort(), [...example.shown.seen, ...example.shown.named].sort());
    assert.ok(loose.every(name => !placed.includes(name)));
  }
});

test('the recorded transition uses the current look, including unchanged and removed stages', () => {
  const selected = recordObjects({ applied:{ workshop:'tipi', garden:'strawberries', provisions:'provisions-sack' } }, {fire:'kettle-fire'});
  assert.deepEqual(selected.map(item => item.id), ['tipi','kettle-fire','provisions-sack','strawberries']);
  const meal = { imageKey:'chicken', name:demoMealName('chicken') };
  const effect = { before:{ protein:1, plants:2 }, after:{ protein:1, plants:1 } };
  const { pieces, loose, removed } = recordOutcome(meal, effect, selected);
  assert.deepEqual(pieces.map(item => item.change), ['Полотно']);
  assert.deepEqual(loose, ['картофель']);
  assert.deepEqual(removed.map(item => item.name), ['Клубника']);
  assert.equal(recordOutcome(meal, null, objects).pieces[0].change, 'Поднят вход');
  assert.equal(recordOutcome(meal, { ...effect, before:{protein:0} }, objects).pieces[0].change, 'Разложена → Поднят вход');
});
