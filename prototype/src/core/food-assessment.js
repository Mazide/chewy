// Authored examples for visual review, not nutrition inference or a validated score.
import { randomDemoContribution } from './camp-meal-demo.js';
import { DEMO_CONTRIBUTION } from './demo-config.js';
import { mealContribution } from './meal-rules.js';

const METRICS = { protein: 'protein', fiberRichCarbs: 'carbs', unsaturatedFats: 'fats', vegetablesFruit: 'plants' };
const plant = label => ({ label, directions: ['vegetablesFruit'], certainty: 'clear' });
const oil = { label: 'оливковое масло', directions: ['unsaturatedFats'], certainty: 'clear' };

// The products seen in a dish, as [amount, 'names'] for every camp metric at the usual portion.
const suppliesFrom = components => Object.fromEntries(Object.entries(mealContribution({ components }))
  .map(([direction, { amount, sources }]) => [METRICS[direction], [amount, sources.join(', ')]]));
const productsOf = ([, names]) => names.split(', ');

const UNKNOWN = {
  tone: 'unknown', label: 'Нужны детали', short: 'Уточнить состав',
  reason: 'По этой записи пока нельзя уверенно оценить состав блюда.',
  next: 'Можно дописать ингредиенты и то, что осталось за кадром.',
  groups: {}, qualities: [],
};

const EXAMPLES = {
  meal: {
    names: ['Овощи с гарниром'], tone: 'good', label: 'Хорошо собрано', short: 'Разные группы вместе',
    reason: 'Овощи занимают большую часть тарелки. Есть нут и зерновой гарнир.',
    next: 'Осталось уточнить вид крупы: цельнозерновой вариант лучше подходит к ориентиру.',
    groups: { veg: 'present', protein: 'present', wholegrain: 'unknown' },
    qualities: ['Разные овощи', 'Бобовые'],
    components: [plant('брокколи'), plant('морковь'), plant('кабачок'),
      { label: 'нут', directions: ['protein', 'fiberRichCarbs'], certainty: 'clear' },
      { label: 'крупа', directions: ['fiberRichCarbs'], certainty: 'uncertain' }],
  },
  breakfast: {
    names: ['Овсянка с ягодами'], tone: 'consider', label: 'Можно дополнить', short: 'Злаки и ягоды',
    reason: 'Овсянка и ягоды дают злаки и фрукты. Белковая часть по снимку неясна.',
    next: 'Если это основной завтрак, можно добавить подходящий йогурт или орехи.',
    groups: { veg: 'present', protein: 'unknown', wholegrain: 'present' },
    qualities: ['Цельные злаки', 'Ягоды'],
    components: [{ label: 'овсянка', directions: ['fiberRichCarbs'], certainty: 'clear' }, plant('клубника'), plant('голубика')],
  },
  chicken: {
    names: ['Курица с картофелем'], tone: 'consider', label: 'Можно дополнить овощами', short: 'Можно добавить овощи',
    reason: 'Белковая часть есть. Овощей, кроме картофеля, на снимке не видно.',
    next: 'К этому блюду подойдут салат или тушёные овощи. Картофель не заменяет овощную часть ориентира.',
    groups: { veg: 'missing', protein: 'present', wholegrain: 'missing' },
    qualities: ['Белковая часть есть'], target: 'veg',
    components: [{ label: 'курица', directions: ['protein'], certainty: 'clear' }, { label: 'картофель', directions: [], certainty: 'clear' }],
  },
  apple: {
    names: ['Яблоко'], tone: 'good', label: 'Фрукт к сегодняшнему дню', short: 'Фрукт к дню',
    reason: 'Яблоко добавляет фрукт. Перекусу не обязательно повторять состав целого обеда.',
    next: 'Общий баланс посмотрим по остальным записям.',
    groups: { veg: 'present' }, qualities: ['Цельный фрукт'],
    components: [{ label: 'яблоко', directions: ['fiberRichCarbs', 'vegetablesFruit'], certainty: 'clear' }],
  },
};

function assessDemoMeal(meal) {
  const key = meal?.imageKey ?? (meal?.preset === 'oatmeal' ? 'breakfast' : meal?.preset);
  if (!EXAMPLES[key]) return UNKNOWN;
  const { components, ...words } = EXAMPLES[key];
  const example = { ...words, supplies: suppliesFrom(components) };
  const notes = meal?.notes?.trim() ?? '';
  // An edited dish must not inherit an assessment merely because its photo stayed the same.
  if (!example.names.includes(meal?.name)) return UNKNOWN;
  // Explicit authored clarification, not an ingredient parser or photo inference.
  const oilClarifications = ['с оливковым маслом', 'в салате было оливковое масло', 'заправил оливковым маслом', 'заправила оливковым маслом'];
  if (key === 'meal' && oilClarifications.includes(notes.toLocaleLowerCase('ru').replace(/[.!]$/, ''))) return {
    ...example, qualities: [...example.qualities, 'Оливковое масло'],
    supplies: suppliesFrom([...components, oil]),
  };
  if (notes && notes !== 'Соус отдельно') return UNKNOWN;
  return example;
}

export function demoMealName(imageKey) {
  return EXAMPLES[imageKey]?.names[0] ?? 'Блюдо';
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
  return { tone: 'good', label: 'Тестовый состав', short: 'Разные группы вместе',
    reason: 'В этом примере есть белковая часть, злаки, овощи и масло.',
    next: 'Вклад этой записи уже добавлен в лагерь.',
    groups: { veg: 'present', protein: 'present', wholegrain: 'present' }, qualities: [],
    supplies: Object.fromEntries(Object.entries(contribution).map(([metric, amount]) => [metric, [amount * 5, sources[metric]]])),
  };
}

// The uncertain mock answer retains only evidence from a compatible authored
// fixture. Changed names or unsupported notes never inherit the old dish's facts.
export function snapshotUncertainAssessment(meal) {
  const assessment = snapshotMealAssessment(meal);
  if (assessment.tone === 'unknown') return assessment;
  return { ...assessment, tone: 'unknown', label: 'Состав понятен частично', short: 'Есть что уточнить',
    reason: 'Известные продукты учтены. Остальную часть состава пока нельзя уверенно определить.',
    next: 'Можно уточнить ингредиенты и то, что осталось за кадром.' };
}

export function mealAssessment(meal) {
  return meal?.assessment ?? assessDemoMeal(meal);
}

export function confirmedFoodSources(assessment) {
  const contributions = Object.values(assessment?.supplies ?? {});
  return [...new Set(contributions.filter(([amount]) => amount > 0).flatMap(productsOf))];
}

export function validMealAssessment(value) {
  return value && ['good', 'consider', 'unknown'].includes(value.tone)
    && ['label', 'short', 'reason', 'next'].every(key => typeof value[key] === 'string')
    && value.groups && typeof value.groups === 'object' && !Array.isArray(value.groups)
    && Object.entries(value.groups).every(([key, state]) => ['veg', 'protein', 'wholegrain'].includes(key) && ['present', 'missing', 'unknown'].includes(state))
    && Array.isArray(value.qualities) && value.qualities.every(item => typeof item === 'string')
    && (value.supplies === undefined || (value.supplies && typeof value.supplies === 'object' && !Array.isArray(value.supplies)
      && Object.entries(value.supplies).every(([key, contribution]) => NUTRITION_METRICS.some(metric => metric.key === key)
        && Array.isArray(contribution) && contribution.length === 2 && Number.isFinite(contribution[0]) && contribution[0] >= 0 && typeof contribution[1] === 'string')));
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
  return { values, hasUnknown: rows.some(({ assessment }) => assessment.tone === 'unknown') };
}

// Presence only: a colored camp component is not a completed nutritional target.
export function dailyCampContributions(meals) {
  const { values } = nutritionSupplies(meals);
  return Object.fromEntries(NUTRITION_METRICS.map(({ key }) => [key, values[key].fill > 0]));
}

export function dayAssessment(meals) {
  if (!meals.length) return { tone: 'unknown', label: 'День начинается', short: 'Чистая страница', reason: 'Добавь еду — здесь появятся состав дня и подсказки.', groups: {}, qualities: [] };
  const assessments = meals.map(mealAssessment);
  const known = assessments.filter(item => item.tone !== 'unknown');
  const groups = Object.fromEntries(['veg', 'protein', 'wholegrain'].map(key => [key, assessments.some(item => item.groups[key] === 'present') ? 'present' : 'unknown']));
  const qualities = [...new Set(assessments.flatMap(item => item.qualities))].filter(label => ['Разные овощи', 'Бобовые', 'Цельные злаки', 'Цельный фрукт'].includes(label));
  if (known.length < assessments.length) return { ...UNKNOWN, label: 'Не всё понятно по записям', short: 'Есть что уточнить', reason: 'Часть состава ещё неизвестна. Уточнения помогут собрать картину дня.', groups, qualities };
  if (known.some(item => item.target === 'veg') && !qualities.includes('Разные овощи')) return { tone: 'consider', label: 'Овощи пока не видны', short: 'Можно добавить овощи', reason: 'К следующему обеду можно добавить салат или овощной гарнир.', groups, qualities };
  if (Object.values(groups).every(state => state === 'present')) return { tone: 'good', label: 'Разные группы на месте', short: 'Разные группы на месте', reason: 'В записях есть овощи, фрукты, белковые продукты и цельные злаки.', groups, qualities };
  return { tone: 'consider', label: 'День складывается', short: 'День складывается', reason: 'Первые продукты уже в дневнике. Остальные записи помогут увидеть сочетание групп.', groups, qualities };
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
  return key === 'empty' ? [] : key === 'unclear' ? [{ ...meal, id: 'sample-unclear', name: 'Домашнее блюдо' }] : key === 'vegetables' ? [breakfast, chicken] : key === 'varied' ? [breakfast, meal] : key === 'fats' ? [breakfast, { ...meal, notes: 'С оливковым маслом' }, chicken] : [breakfast, meal, chicken];
}
