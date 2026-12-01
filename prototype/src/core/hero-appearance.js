import { EXPLORATION_ROUTES } from './exploration-study.js';

export const DEFAULT_HERO_APPEARANCE = Object.freeze({
  base: 'boy', skin: 'peach', hair: 'short', freckles: false, moustache: false, eyewear: 'none',
  topStyle: 'shirt', shirt: 'cream', bottomStyle: 'trousers', trousers: 'blue', shoes: 'wraps',
});

export const HERO_OPTIONS = {
  base: [['boy', 'Мужское'], ['girl', 'Женское']],
  skin: [
    ['light', 'Светлый', '#f4d8c5'], ['peach', 'Персиковый', '#f3cba5'],
    ['bronze', 'Бронзовый', '#bc8663'], ['brown', 'Коричневый', '#8b5a40'],
    ['deep', 'Тёмный', '#573a2b'],
  ],
  hair: [['short', 'Короткие'], ['bob', 'Каре'], ['curls', 'Кудри']],
  eyewear: [
    ['none', 'Без очков'], ['round', 'Круглые'], ['browline', 'Классические'], ['monocle', 'Монокль'],
    ['loupe', 'Лупа часовщика'], ['star', 'Звёзды'], ['spiral', 'Спирали'], ['ember', 'Лавовые очки'],
  ],
  topStyle: [
    ['shirt', 'Рубашка'], ['sweater', 'Свитер'], ['vest', 'Жилет'],
    ['lava', 'Лавовая куртка'], ['frog', 'Плащ-лягушка'],
  ],
  shirt: [
    ['cream', 'Молочный', '#efeacf'], ['sage', 'Шалфей', '#a7b899'],
    ['clay', 'Глина', '#c98870'], ['blue', 'Туман', '#96b2ba'], ['rose', 'Вереск', '#bc9aab'],
  ],
  bottomStyle: [['trousers', 'Брюки'], ['shorts', 'Шорты'], ['cargo', 'Карго'], ['lava', 'Лавовые джоггеры']],
  trousers: [
    ['blue', 'Синий', '#477b98'], ['brown', 'Каштан', '#826651'],
    ['moss', 'Мох', '#667c5a'], ['slate', 'Графит', '#5c6264'], ['sand', 'Песок', '#bca782'],
  ],
  shoes: [
    ['wraps', 'Обмотки'], ['boots', 'Ботинки'], ['sneakers', 'Кеды'],
    ['lava', 'Лавовые кеды'], ['frog', 'Сапоги-лягушки'], ['slippers', 'Тапочки-зайцы'],
  ],
};

function validChoice(field, value) {
  if (typeof DEFAULT_HERO_APPEARANCE[field] === 'boolean') return typeof value === 'boolean';
  return HERO_OPTIONS[field].some(([id]) => id === value);
}

export function normalizeHeroAppearance(value) {
  const appearance = { ...DEFAULT_HERO_APPEARANCE };
  for (const field of Object.keys(appearance)) {
    if (validChoice(field, value?.[field])) appearance[field] = value[field];
  }
  return appearance;
}

export function isValidHeroAppearance(value) {
  if (!value || typeof value !== 'object') return false;
  return Object.keys(DEFAULT_HERO_APPEARANCE).every(field =>
    (field === 'eyewear' && !Object.hasOwn(value, field)) || validChoice(field, value[field]));
}

const starterHeadwear = [[null, 'Без шляпы'], ['hat-beanie', 'Вязаная шапка'], ['hat-cap', 'Кепка']];
const foundHeadwear = EXPLORATION_ROUTES.map(route => [route.findingId, route.findingName]);
const headwearLabels = new Map([...starterHeadwear, ...foundHeadwear]);

export function heroHeadwearLabel(id) {
  return headwearLabels.get(id);
}

export function heroHeadwearOptions(owned = []) {
  return [...starterHeadwear, ...foundHeadwear.filter(([id]) => owned.includes(id))];
}

export function canWearHeadwear(id, owned) {
  return heroHeadwearOptions(owned).some(([choice]) => choice === id);
}
