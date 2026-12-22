// Prototype fixtures only. These values do not define the final product economy.
export const DEMO_CAMP_STAGE_BOUNDARIES = Object.freeze([25, 65]);

// What one meal adds to one camp component. The app keeps the same numbers in GameConfig.swift.
export const DEMO_CONTRIBUTION = Object.freeze({
  firstProduct: 30,
  nextProduct: 10,
  mealLimit: 50,
  portions: Object.freeze([0.75, 1, 1.25]),
});

// Photos of one meal: the analysis takes no more in one request. The app keeps the same number in GameConfig.swift.
export const DEMO_MEAL_PHOTOS = 6;

export const DEMO_REWARDS = Object.freeze({
  baseCoins: 10,
  baseMultiplier: 1,
  multiplierStep: 0.1,
  maxMultiplier: 2,
  graceDays: 2,
  decayPerDay: 0.1,
});

// Visibility windows for placeholder reactions, not final product timing.
export const HERO_DEMO_TIMING = Object.freeze({
  happyMs: 60_000,
  returnAfterMs: 6 * 60 * 60 * 1000,
});

// Prices exercise buying and insufficient funds; they are not the product economy.
export const DEMO_GARDEN_COSTS = Object.freeze({
  'garden-base': 0,
  flowers: 5,
  'garden-lush': 8,
  'garden-bloom': 30,
});

export const DEMO_GEAR_COST = 5;
