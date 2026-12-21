import { CAMP_DAILY_OBJECTS, dailyCampStages } from './camp-daily-states.js';
import { gardenAppearance } from './demo-inventory.js';
import { mealReading, nutritionSupplies } from './food-assessment.js';
import { collection } from './style-series.js';

const defaults = { shelter:'tent', fire:'campfire', supplies:'provisions-basket', garden:'daisies' };
const slots = { protein:'shelter', carbs:'fire', fats:'supplies', plants:'garden' };

// The style stories choose a look per slot. Older saves only had garden decor.
export function recordObjects(inventory, preview = {}) {
  return Object.entries(slots).map(([metric, slot]) => {
    const { zone, mapping } = CAMP_DAILY_OBJECTS.find(object => object.metric === metric);
    const selected = preview[slot] ?? inventory.applied[zone] ?? inventory.applied[slot];
    const fallback = slot === 'garden' && gardenAppearance(inventory) === 'garden-lush' ? 'lettuce-bed' : defaults[slot];
    const art = collection.find(item => item.slot === slot && item.id === selected)
      ?? collection.find(item => item.id === fallback);
    return { ...art, zone, metric, mapping: mapping.toLocaleLowerCase('ru') };
  });
}

export function recordOutcome(meal, effect, objects) {
  const reading = mealReading(meal);
  const { values } = nutritionSupplies([meal]);
  const after = effect?.after ?? dailyCampStages([meal]);
  const pieces = objects.filter(item => values[item.metric].fill > 0).map(item => {
    const { metric, stages } = item;
    const sources = [...new Set(values[metric].sources.map(name => name.trim().toLocaleLowerCase('ru')).filter(Boolean))];
    // Older records have no snapshot of the preceding camp. Don't invent a change.
    const from = effect?.before?.[metric] ?? after[metric];
    const to = after[metric];
    const change = from === to ? stages[to][1] : stages[from][1] + ' → ' + stages[to][1];
    return { ...item, sources, from, to, change };
  });
  const placed = new Set(pieces.flatMap(item => item.sources));
  const loose = [...reading.seen, ...reading.named].filter(name => !placed.has(name));
  const removed = objects.filter(({metric}) => !values[metric].fill && effect?.before?.[metric] > after[metric]);
  return { reading, pieces, loose, removed };
}
