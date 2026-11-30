import { nutritionSupplies } from './food-assessment.js';
import { CAMP_DAILY_OBJECTS } from './camp-daily-states.js';

export const CAMP_SUPPLY_METAPHORS = {
  protein: { zone:'workshop', label:'Палатка', detail:'Белок помогает обустроить место Чуви: палатка расправляется.' },
  carbs: { zone:'fuel', label:'Костёр', detail:'Углеводы поддерживают огонь: костёр разгорается.' },
  fats: { zone:'provisions', label:'Масляная лампа', detail:'Жиры — масло для лампы: больше масла и мягкого света.' },
  plants: { zone:'garden', label:'Растения', detail:'Овощи и фрукты добавляют зелень: растения подрастают.' },
};

// An ephemeral visual demo, never an award or a progression event.
export function createCampSupplyMoment(meal, effect, currentStages, requestedMetric) {
  const values = nutritionSupplies([meal]).values;
  const stageMatches = ({ metric, states }) => !!states[effect?.before?.[metric]] && !!states[effect?.after?.[metric]]
    && currentStages?.[metric] === effect.after[metric];
  const changed = CAMP_DAILY_OBJECTS.filter(item => stageMatches(item) && effect.before[item.metric] !== effect.after[item.metric]);
  let candidates = changed.length ? changed : CAMP_DAILY_OBJECTS.filter(({ metric }) => values[metric].fill > 0);
  if (requestedMetric) {
    candidates = CAMP_DAILY_OBJECTS.filter(({ metric, states }) => metric === requestedMetric && (
      values[metric].fill > 0 || states[effect?.before?.[metric]] && states[effect?.after?.[metric]] && effect.before[metric] !== effect.after[metric]
    ));
  }
  if (!candidates.length) return null;
  const object = candidates.reduce((best, item) => values[item.metric].fill > values[best.metric].fill ? item : best);
  const stage = stageMatches(object) ? effect.after[object.metric] : null;
  return { metric: object.metric, dish: meal.name, stage, beforeStage: stage == null ? null : effect.before[object.metric],
    changed: changed.includes(object), createdAt: Date.now(),
    ...(requestedMetric && { requested: true, dayKey: meal.dayKey }) };
}
