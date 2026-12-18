import { nutritionSupplies } from './food-assessment.js';
import { campStage } from './meal-rules.js';

export const CAMP_DAILY_OBJECTS = [
  { id: 'tent', metric: 'protein', zone: 'workshop', board: 'Tent', name: 'Палатка', mapping: 'Белок', widthFactor: 1.05, ratio: 689 / 391, ground: .955, states: ['Разложена', 'Поднят вход', 'Собрана'], poses: ['01-laid-out', '02-front-raised', '03-assembled'] },
  { id: 'campfire', metric: 'carbs', zone: 'fuel', board: 'Campfire', name: 'Костёр', mapping: 'Углеводы', widthFactor: .54, ratio: 212 / 237, ground: .945, states: ['Тлеющие угли', 'Первое пламя', 'Разгорелся'], poses: ['01-embers', '02-kindling', '03-burning'] },
  { id: 'plants', metric: 'plants', zone: 'garden', board: 'Daisies', name: 'Ромашки', mapping: 'Овощи и фрукты', widthFactor: .92, ratio: 270 / 274, ground: .967, states: ['Листья', 'Бутоны', 'Цветы'], poses: ['01-leaves', '02-buds', '03-flowers'] },
  { id: 'lamp', metric: 'fats', zone: 'provisions', board: 'Lantern', name: 'Фонарь', mapping: 'Жиры', widthFactor: .61, ratio: 148 / 292, ground: .975, states: ['Погашен', 'Малый огонь', 'Яркий огонь'], poses: ['01-unlit', '02-low', '03-bright'] },
];

// Derived exclusively from saved results for the selected day. No new rewards
// or persistence path; correction, deletion and history keep session semantics.
export function dailyCampStages(meals) {
  const { values } = nutritionSupplies(meals);
  return Object.fromEntries(Object.entries(values).map(([metric, { fill }]) => [metric, campStage(fill)]));
}

export function dailyCampObjectFrame(object, component) {
  const width = object.frame[2] * component.widthFactor;
  const height = width / component.ratio;
  return [object.foot[0] - width / 2, object.foot[1] - height * component.ground, width, height];
}
