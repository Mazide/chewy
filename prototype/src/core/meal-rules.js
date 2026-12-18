// Turns the products seen in a meal into camp progress. The app keeps the same rules in
// chewy/chewy/Logic/MealRules.swift; MealRuleCases.json checks both.
import { DEMO_CAMP_STAGE_BOUNDARIES, DEMO_CONTRIBUTION } from './demo-config.js';

export const DIRECTIONS = ['protein', 'fiberRichCarbs', 'unsaturatedFats', 'vegetablesFruit'];

// Counts clearly identified products only. The same product named twice counts once.
export function mealContribution({ outcome = 'food', components }, portionFactor = 1) {
  const { firstProduct, nextProduct, mealLimit } = DEMO_CONTRIBUTION;
  const products = new Map();
  for (const { label, directions, certainty } of outcome === 'food' ? components : []) {
    if (certainty !== 'clear') continue;
    for (const direction of directions) {
      const known = products.get(direction) ?? new Map();
      const name = label.trim().toLocaleLowerCase('ru');
      if (!known.has(name)) known.set(name, label);
      products.set(direction, known);
    }
  }
  return Object.fromEntries([...products].map(([direction, known]) => [direction, {
    amount: Math.min(mealLimit, firstProduct + (known.size - 1) * nextProduct) * portionFactor,
    sources: [...known.values()],
  }]));
}

export function campStage(amount) {
  return DEMO_CAMP_STAGE_BOUNDARIES.filter(boundary => amount >= boundary).length;
}

export function mealHeadline({ outcome, components }) {
  const clear = components.filter(item => item.certainty === 'clear');
  if (outcome !== 'food' || !clear.length) return 'needsDetails';
  const confirmed = new Set(clear.flatMap(item => item.directions));
  if (components.some(item => item.directions.some(direction => !confirmed.has(direction)))) return 'partial';
  return !confirmed.size ? 'noted' : confirmed.size >= 3 ? 'varied' : 'contributes';
}
