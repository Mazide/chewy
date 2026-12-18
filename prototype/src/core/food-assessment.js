// Mock answers of the analysis for the example photos. An answer names products only; the words
// and the contribution come from the rules in meal-rules.js, as in the app.
import { randomDemoContribution } from './camp-meal-demo.js';
import { DEMO_CONTRIBUTION } from './demo-config.js';
import { dayVerdict, DIRECTIONS, mealContribution, mealSummary } from './meal-rules.js';
import { dayWords, HEADLINE_WORDS, HINT_WORDS } from './meal-words.js';

const METRICS = { protein: 'protein', fiberRichCarbs: 'carbs', unsaturatedFats: 'fats', vegetablesFruit: 'plants' };
const product = (label, ...directions) => ({ label, directions, certainty: 'clear' });
const unsure = (label, ...directions) => ({ label, directions, certainty: 'uncertain' });
const oil = { ...product('оливковое масло', 'unsaturatedFats'), source: 'user' };

// The products of a dish as [amount, 'names'] for every camp metric at the usual portion.
const suppliesFrom = components => Object.fromEntries(Object.entries(mealContribution({ components }))
  .map(([direction, { amount, sources }]) => [METRICS[direction], [amount, sources.join(', ')]]));
const productsOf = ([, names]) => names.split(', ');
const answer = components => ({ outcome: 'food', components, supplies: suppliesFrom(components) });

const UNKNOWN = { outcome: 'insufficient_evidence', components: [], unknowns: ['состав блюда'] };

const EXAMPLES = {
  meal: { name: 'Овощи с гарниром', components: [product('брокколи', 'vegetablesFruit'), product('морковь', 'vegetablesFruit'),
    product('кабачок', 'vegetablesFruit'), product('нут', 'protein', 'fiberRichCarbs'), unsure('крупа', 'fiberRichCarbs')] },
  breakfast: { name: 'Овсянка с ягодами', components: [product('овсянка', 'fiberRichCarbs'),
    product('клубника', 'vegetablesFruit'), product('голубика', 'vegetablesFruit')] },
  chicken: { name: 'Курица с картофелем', components: [product('курица', 'protein'), product('картофель')] },
  apple: { name: 'Яблоко', components: [product('яблоко', 'fiberRichCarbs', 'vegetablesFruit')] },
};

// `partial` adds something the photo does not settle, as the «Состав неясен» mock answer does.
function assessDemoMeal(meal, partial = false) {
  const key = meal?.imageKey ?? (meal?.preset === 'oatmeal' ? 'breakfast' : meal?.preset);
  const example = EXAMPLES[key];
  // An edited dish must not inherit an answer merely because its photo stayed the same.
  if (!example || example.name !== meal?.name) return UNKNOWN;
  const notes = meal?.notes?.trim() ?? '';
  // Explicit authored clarification, not an ingredient parser or photo inference.
  const oilClarifications = ['с оливковым маслом', 'в салате было оливковое масло', 'заправил оливковым маслом', 'заправила оливковым маслом'];
  const named = key === 'meal' && oilClarifications.includes(notes.toLocaleLowerCase('ru').replace(/[.!]$/, ''));
  if (notes && notes !== 'Соус отдельно' && !named) return UNKNOWN;
  return answer([...example.components, ...(named ? [oil] : []), ...(partial ? [unsure('заправка', 'unsaturatedFats')] : [])]);
}

export function demoMealName(imageKey) {
  return EXAMPLES[imageKey]?.name ?? 'Блюдо';
}

// The mock answer is saved when analysis completes. Viewing a result or changing
// the illustrative fixtures must not reinterpret a previously completed answer.
export function snapshotMealAssessment(meal) {
  return JSON.parse(JSON.stringify(assessDemoMeal(meal)));
}

// A seeded mock, so repeated delivery of the same attempt cannot reroll food.
// Saved assessments stay authoritative on reload and in the journal/history.
export function snapshotRandomAssessment(seed) {
  let value = 2166136261;
  for (const character of seed) value = Math.imul(value ^ character.charCodeAt(0), 16777619) >>> 0;
  const random = () => { value = (Math.imul(value, 1664525) + 1013904223) >>> 0; return value / 4294967296; };
  const contribution = randomDemoContribution(random);
  const sources = { protein: 'белковая часть', carbs: 'злаки', fats: 'масло', plants: 'овощи и фрукты' };
  // Test amounts, not the rule: the camp may jump several stages at once.
  return { outcome: 'food',
    components: Object.entries(METRICS).filter(([, metric]) => contribution[metric] !== undefined).map(([direction, metric]) => product(sources[metric], direction)),
    supplies: Object.fromEntries(Object.entries(contribution).map(([metric, amount]) => [metric, [amount * 5, sources[metric]]])),
  };
}

// The uncertain mock answer retains only evidence from a compatible authored
// fixture. Changed names or unsupported notes never inherit the old dish's facts.
export function snapshotUncertainAssessment(meal) {
  return JSON.parse(JSON.stringify(assessDemoMeal(meal, true)));
}

export function mealAssessment(meal) {
  return meal?.assessment ?? assessDemoMeal(meal);
}

// Answers saved before they listed their products had authored words and the supplies only.
// Their products are the ones the supplies name.
function savedEvidence({ tone, supplies = {} }) {
  const products = new Map();
  for (const [direction, metric] of Object.entries(METRICS)) if (supplies[metric]?.[0] > 0)
    for (const label of productsOf(supplies[metric])) products.set(label, [...(products.get(label) ?? []), direction]);
  const components = [...products].map(([label, directions]) => product(label, ...directions));
  if (tone !== 'unknown') return { outcome: 'food', components };
  if (!components.length) return UNKNOWN;
  return { outcome: 'food', components: [...components,
    unsure('остальной состав', ...DIRECTIONS.filter(direction => !supplies[METRICS[direction]]))] };
}

export function mealEvidence(meal) {
  const assessment = mealAssessment(meal);
  return assessment.components ? assessment : savedEvidence(assessment);
}

// What the result says about a meal, by the same rules and words as in the app.
export function mealReading(meal) {
  const summary = mealSummary(mealEvidence(meal));
  const needsCorrection = ['partial', 'needsDetails'].includes(summary.headline);
  return { ...summary, title: HEADLINE_WORDS[summary.headline], hint: HINT_WORDS[summary.headline],
    needsCorrection, tone: needsCorrection ? 'unknown' : 'good' };
}

const validSupplies = value => value === undefined || (value && typeof value === 'object' && !Array.isArray(value)
  && Object.entries(value).every(([key, contribution]) => NUTRITION_METRICS.some(metric => metric.key === key)
    && Array.isArray(contribution) && contribution.length === 2 && Number.isFinite(contribution[0]) && contribution[0] >= 0 && typeof contribution[1] === 'string'));
const validComponent = item => item && typeof item.label === 'string' && Array.isArray(item.directions)
  && item.directions.every(direction => DIRECTIONS.includes(direction)) && ['clear', 'uncertain'].includes(item.certainty)
  && (item.source === undefined || ['image', 'user'].includes(item.source));

export function validMealAssessment(value) {
  if (!value || !validSupplies(value.supplies)) return false;
  if (value.components !== undefined) return ['food', 'non_food', 'insufficient_evidence'].includes(value.outcome)
    && Array.isArray(value.components) && value.components.every(validComponent)
    && (value.unknowns === undefined || (Array.isArray(value.unknowns) && value.unknowns.every(text => typeof text === 'string')));
  // Saved before answers listed their products.
  return ['good', 'consider', 'unknown'].includes(value.tone)
    && ['label', 'short', 'reason', 'next'].every(key => typeof value[key] === 'string')
    && value.groups && typeof value.groups === 'object' && !Array.isArray(value.groups)
    && Object.entries(value.groups).every(([key, state]) => ['veg', 'protein', 'wholegrain'].includes(key) && ['present', 'missing', 'unknown'].includes(state))
    && Array.isArray(value.qualities) && value.qualities.every(item => typeof item === 'string');
}

export const NUTRITION_METRICS = [
  { key: 'protein', label: 'Белок', color: '#ad7155', pale: '#e8b89b' },
  { key: 'carbs', label: 'Углеводы с клетчаткой', color: '#af8733', pale: '#ecd48a' },
  { key: 'fats', label: 'Ненасыщенные жиры', color: '#648883', pale: '#b0d0c7' },
  { key: 'plants', label: 'Овощи и фрукты', color: '#6e8c4e', pale: '#bdd19b' },
];

// Illustration units only: these capacities and weights are not dietary targets.
export function nutritionSupplies(meals) {
  const unique = [...new Map(meals.map((meal, index) => [meal.id ?? Symbol(index), meal])).values()];
  const rows = unique.map(meal => ({ meal, assessment: mealAssessment(meal) }));
  const values = Object.fromEntries(NUTRITION_METRICS.map(({ key }) => {
    const sources = new Set();
    let fill = 0;
    for (const { meal, assessment } of rows) {
      const contribution = assessment.supplies?.[key];
      if (!contribution) continue;
      fill += contribution[0] * (DEMO_CONTRIBUTION.portions[meal.portion] ?? 1);
      productsOf(contribution).forEach(product => sources.add(product));
    }
    return [key, { fill: Math.min(100, fill), sources: [...sources] }];
  }));
  return { values, hasUnknown: unique.some(meal => mealReading(meal).needsCorrection) };
}

// Presence only: a colored camp component is not a completed nutritional target.
export function dailyCampContributions(meals) {
  const { values } = nutritionSupplies(meals);
  return Object.fromEntries(NUTRITION_METRICS.map(({ key }) => [key, values[key].fill > 0]));
}

// One line about the records of a day. An empty day has its own words.
export function dayAssessment(meals) {
  if (!meals.length) return { tone: 'unknown', short: 'Чистая страница', reason: 'Добавь еду — здесь появятся состав дня и подсказки.' };
  const verdict = dayVerdict(meals.map(mealEvidence));
  const { title, text } = dayWords(verdict);
  return { ...verdict, tone: { unclear: 'unknown', varied: 'good' }[verdict.key] ?? 'consider', short: title, reason: text };
}

export const NUTRITION_DAY_EXAMPLES = {
  auto: 'Сегодняшние записи', mixed: 'Пример · разные блюда',
  fats: 'Пример · масло уточнено',
  vegetables: 'Пример · овощи не видны', varied: 'Пример · разные группы', unclear: 'Пример · состав неизвестен', empty: 'Пустой день',
};

export function nutritionExampleMeals(key) {
  const meal = { id: 'sample-meal', imageKey: 'meal', name: 'Овощи с гарниром', time: '13:20' };
  const breakfast = { id: 'sample-breakfast', imageKey: 'breakfast', name: 'Овсянка с ягодами', time: '08:40' };
  const chicken = { id: 'sample-chicken', imageKey: 'chicken', name: 'Курица с картофелем', time: '19:10' };
  return key === 'empty' ? [] : key === 'unclear' ? [{ ...meal, id: 'sample-unclear', name: 'Домашнее блюдо' }] : key === 'vegetables' ? [chicken] : key === 'varied' ? [breakfast, meal] : key === 'fats' ? [breakfast, { ...meal, notes: 'С оливковым маслом' }, chicken] : [breakfast, meal, chicken];
}
