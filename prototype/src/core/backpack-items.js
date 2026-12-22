import { DEMO_GEAR_COST } from './demo-config.js';
import { DEMO_GARDEN_ITEMS, gardenAppearance, buyGardenAppearance, applyGardenAppearance } from './demo-inventory.js';
import { EXPLORATION_ROUTES } from './exploration-study.js';
import { JOURNEY_BIOMES } from './journey-world.js';
import { pets } from './style-catalog.js';
import { collection } from './style-series.js';

export const kinds = {
  all:'Все', garden:'Сад', shelter:'Укрытие', fire:'Очаг', supplies:'Припасы',
  light:'Свет', pet:'Питомцы', background:'Фоны', headwear:'Шляпы', outfit:'Наряды', prop:'Реквизит',
};
const defaults = ['tent', 'campfire', 'provisions-basket'];
const plates = ['Тихое озеро', 'Золотая роща', 'Цветущий луг', 'Морское побережье', 'Горная долина', 'Пустыня', 'Песчаный пляж', 'Хвойный лес'];
const gear = (slot, id, name, cost = DEMO_GEAR_COST) => ({ slot, id, name, cost });
const pieces = collection.filter(item => item.id !== 'daisies' && item.slot !== 'light');
const piece = item => ({
  ...gear(item.slot, item.id, item.name, defaults.includes(item.id) ? 0 : DEMO_GEAR_COST),
  art:item, description:item.stages.map(stage => stage[1]).join(' · '),
});
export const trailLook = { topStyle:'vest', bottomStyle:'cargo', shoes:'boots' };
export const backpackItems = [
  ...DEMO_GARDEN_ITEMS.map(item => ({ ...item, slot:'garden' })),
  ...defaults.map(id => piece(pieces.find(item => item.id === id))),
  ...pieces.filter(item => !defaults.includes(item.id)).map(piece),
  gear('light', 'light-none', 'Без фонаря', 0),
  ...collection.filter(item => item.slot === 'light').map(piece),
  ...Object.entries(pets).map(([id, name]) => gear('pet', id, name, id === 'pet' ? 0 : DEMO_GEAR_COST)),
  gear('background', 'world-auto', 'По маршруту', 0),
  ...['01-lake','02-grove','03-meadow','04-coast','05-alpine','06-desert','07-beach','08-conifers'].map((id, i) => gear('background', id, plates[i])),
  ...Object.entries(JOURNEY_BIOMES).map(([id, biome]) => gear('background', 'world-' + id, biome.name + ' · тропа')),
  ...EXPLORATION_ROUTES.map(route => ({ ...gear('headwear', route.findingId, route.findingName), finding:true, description:route.name })),
  gear('outfit', 'outfit-trail', 'Походный наряд'),
  gear('prop', 'prop-stick', 'Палочка с зефиром'),
];

export function buyItem(inventory, item) {
  if (item.finding || ownsItem(inventory, item) || inventory.coins < item.cost) return inventory;
  if (item.slot === 'garden' && !item.art) return buyGardenAppearance(inventory, item.id);
  return { ...inventory, coins:inventory.coins - item.cost, owned:[...inventory.owned, item.id] };
}

export const ownsItem = (inventory, item) => !item.cost || inventory.owned.includes(item.id);
export function inCamp(inventory, item) {
  const current = item.slot === 'garden' ? gardenAppearance(inventory) : inventory.applied[item.slot];
  return current ? current === item.id : !item.cost;
}

// A preview has no side effects. Only the session store can commit this selection.
export function tryItem(inventory, item) {
  if (inCamp(inventory, item)) return inventory;
  if (item.slot === 'garden' && !item.art && ownsItem(inventory, item)) return applyGardenAppearance(inventory, item.id);
  return { ...inventory, applied:{ ...inventory.applied, [item.slot]:item.cost ? item.id : null } };
}
