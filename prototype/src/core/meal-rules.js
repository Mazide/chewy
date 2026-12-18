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

export function mealHeadline({ outcome = 'food', components }) {
  const clear = components.filter(item => item.certainty === 'clear');
  if (outcome !== 'food' || !clear.length) return 'needsDetails';
  const confirmed = new Set(clear.flatMap(item => item.directions));
  if (components.some(item => item.directions.some(direction => !confirmed.has(direction)))) return 'partial';
  return !confirmed.size ? 'noted' : confirmed.size >= 3 ? 'varied' : 'contributes';
}

// What the result says about a meal: its products in three lists, never amounts. A product is
// listed once: seen on a photo, named by the person, or still unclear.
export function mealSummary({ outcome = 'food', components, unknowns = [] }) {
  const lists = { seen: [], named: [], unclear: [] };
  const listed = new Set();
  const add = (list, text) => {
    const name = text.trim().toLocaleLowerCase('ru');
    if (name && !listed.has(name)) lists[list].push(name);
    listed.add(name);
  };
  const clear = outcome === 'food' ? components.filter(item => item.certainty === 'clear') : [];
  for (const item of clear) if (item.source !== 'user') add('seen', item.label);
  for (const item of clear) if (item.source === 'user') add('named', item.label);
  for (const item of components) if (item.certainty !== 'clear') add('unclear', item.label);
  for (const text of unknowns) add('unclear', text);
  return { headline: mealHeadline({ outcome, components }), ...lists };
}

// One line about the records of a day. `directions` are those with a confirmed product.
export function dayVerdict(meals) {
  const directions = DIRECTIONS.filter(direction => meals.some(meal => mealContribution(meal)[direction]));
  const unclear = meals.some(meal => ['partial', 'needsDetails'].includes(mealHeadline(meal)));
  const key = unclear ? 'unclear'
    : directions.length && !directions.includes('vegetablesFruit') ? 'vegetables'
    : directions.length >= 3 ? 'varied' : 'building';
  return { key, directions };
}
