// Words about a meal and a day. They are chosen by the rules in meal-rules.js and never by the
// analysis; the app has the same words in chewy/chewy/MealText.swift, MealRuleCases.json checks both.
export const HEADLINE_WORDS = {
  varied: 'Разные группы вместе',
  contributes: 'Есть вклад',
  noted: 'Еда записана',
  partial: 'Состав понятен частично',
  needsDetails: 'Нужны детали',
};

export const HINT_WORDS = {
  partial: 'Остальные ингредиенты можно уточнить.',
  needsDetails: 'Укажи ингредиенты, чтобы разобрать блюдо.',
};

export const LIST_WORDS = { seen: 'На фото', named: 'С твоих слов', unclear: 'Неясно' };

export const DIRECTION_WORDS = {
  protein: 'белок',
  fiberRichCarbs: 'углеводы с клетчаткой',
  unsaturatedFats: 'ненасыщенные жиры',
  vegetablesFruit: 'овощи и фрукты',
};

const DAY_WORDS = {
  unclear: ['Есть что уточнить', 'Часть состава ещё неизвестна. Уточнения помогут собрать картину дня.'],
  vegetables: ['Можно добавить овощи', 'К следующему обеду можно добавить салат или овощной гарнир.'],
  varied: ['Разные группы на месте'],
  building: ['День складывается', 'Первые продукты уже в дневнике. Остальные записи помогут увидеть сочетание групп.'],
};

export function dayWords({ key, directions }) {
  const [title, text] = DAY_WORDS[key];
  return { title, text: text ?? `В записях есть ${directions.map(direction => DIRECTION_WORDS[direction]).join(', ')}.` };
}
