import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { campStage, DIRECTIONS, mealContribution, mealHeadline } from './meal-rules.js';
import { DEMO_CONTRIBUTION } from './demo-config.js';
import { demoMealName, mealAssessment } from './food-assessment.js';

const cases = JSON.parse(readFileSync(new URL('../../../chewy/chewyTests/MealRuleCases.json', import.meta.url), 'utf8'));
const contribution = meal => mealContribution(meal, DEMO_CONTRIBUTION.portions[['small', 'regular', 'large'].indexOf(meal.portion)]);

for (const meal of cases.meals) test(`shared rule, meal: ${meal.name}`, () => {
  assert.deepEqual(contribution(meal), meal.contribution);
  assert.equal(mealHeadline(meal), meal.headline);
});

for (const day of cases.days) test(`shared rule, day: ${day.name}`, () => {
  const meals = day.meals.map(name => contribution(cases.meals.find(meal => meal.name === name)));
  assert.deepEqual(Object.fromEntries(DIRECTIONS.map(direction => [direction,
    campStage(meals.reduce((sum, meal) => sum + (meal[direction]?.amount ?? 0), 0))])), day.stages);
});

test('the example dishes give the same contribution as in the app', () => {
  const metrics = { protein: 'protein', carbs: 'fiberRichCarbs', fats: 'unsaturatedFats', plants: 'vegetablesFruit' };
  const dishes = cases.meals.filter(meal => meal.dish);
  assert.deepEqual(dishes.map(meal => meal.dish), ['meal', 'breakfast', 'chicken']);
  for (const { dish, contribution } of dishes) {
    const { supplies } = mealAssessment({ imageKey: dish, name: demoMealName(dish) });
    assert.deepEqual(Object.fromEntries(Object.entries(supplies).map(([metric, [amount, source]]) =>
      [metrics[metric], { amount, sources: source.split(', ') }])), contribution);
  }
});
