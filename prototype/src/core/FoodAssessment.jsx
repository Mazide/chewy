import { useId, useLayoutEffect, useRef, useState } from 'react';
import { confirmedFoodSources, dayAssessment, mealAssessment, NUTRITION_METRICS, nutritionSupplies } from './food-assessment.js';
import './food-assessment.css';
import './nutrition-compact.css';
import { CampSupplyIcon } from './CampSupplyIcon.jsx';
import { CampStageDrawing } from './CampStageDrawing.jsx';
import { CAMP_DAILY_OBJECTS, dailyCampStages } from './camp-daily-states.js';
import { CAMP_SUPPLY_METAPHORS } from './camp-supply-metaphors.js';
import { samplePhoto } from './study-content.js';
import { formatCaptureTime } from './capture-session.js';

const supplyLevel = (fill, binary = false) => binary ? fill > 0 ? 'есть подтверждённый вклад' : 'пока нет подтверждённого вклада' : fill >= 100 ? 'запас наполнен' : fill >= 60 ? 'запас растёт' : fill > 0 ? 'есть вклад' : 'пока нет подтверждённого вклада';

export function MiniSupplies({ meals, binaryContributions = false }) {
  const { values } = nutritionSupplies(meals);
  return <span className="nutrition-mini-supplies" role="img" aria-label={NUTRITION_METRICS.map(({ key, label }) => `${label}: ${supplyLevel(values[key].fill, binaryContributions)}`).join('; ')}>
    {NUTRITION_METRICS.map(({ key, color }) => <span key={key} style={{ '--supply-color':color }}><i style={{ height:`${binaryContributions ? values[key].fill > 0 ? 100 : 0 : values[key].fill}%` }} /></span>)}
  </span>;
}

function SupplyMeters({ meals, onSelect, selected, detailId, binaryContributions, historical, sourceSummary }) {
  const { values } = nutritionSupplies(meals);
  return <ul className="nutrition-supplies" aria-label={historical ? 'Запасы героя за выбранный день' : 'Запасы героя сегодня'}>
    {NUTRITION_METRICS.map(({ key, label, color }) => {
      const { fill, sources } = values[key];
      const width = binaryContributions && fill ? 100 : fill;
      return <li key={key} style={{ '--supply-color':color }}>
        <button type="button" className="nutrition-supply-button" data-supply-metric={key} data-confirmed={sourceSummary ? fill > 0 : undefined} aria-label={`${label}: ${supplyLevel(fill, binaryContributions)}`} aria-expanded={selected === key} aria-controls={detailId} onClick={event => onSelect(key, event)}>
          <span className="nutrition-supply-icon"><CampSupplyIcon metric={key} /></span>
          <span className="nutrition-supply-body"><strong>{({ carbs:'Углеводы', fats:'Жиры' }[key] ?? label)}</strong>
            {sourceSummary ? <small className="nutrition-day-source">{sources.join(', ') || (fill ? 'Есть вклад' : 'Пока без вклада')}</small> : <span className={`nutrition-supply-track${fill ? '' : ' nutrition-supply-unconfirmed'}`} aria-hidden="true">
              <span className="nutrition-supply-existing" style={{ width:`${width}%` }} />
            </span>}
          </span>
        </button>
      </li>;
    })}
  </ul>;
}

export function PlateGuide({ small = false }) {
  return <span className={`nutrition-plate${small ? ' nutrition-plate-small' : ''}`} role="img" aria-label="Ориентир Гарвардской тарелки: половина овощей и фруктов, оставшаяся часть — белковые продукты и цельные злаки"><span className="nutrition-plate-veg" aria-hidden="true">✿</span><span className="nutrition-plate-protein" aria-hidden="true">◒</span><span className="nutrition-plate-grain" aria-hidden="true">❧</span></span>;
}

export function AssessmentMethod({ binaryContributions = false, mealView = false }) {
  return <details className="nutrition-method"><summary>{mealView ? 'Как устроен разбор' : 'Как устроены запасы'}</summary><p>{mealView ? 'Вклад складывается из продуктов, которые удалось узнать в этом блюде.' : binaryContributions ? 'Цвет показывает подтверждённый вклад записанной еды в компонент лагеря за день. Серый означает, что такого вклада пока нет. Это не измерение суточной нормы; собирать все компоненты каждый день не обязательно.' : 'Шкалы показывают вклад записанной еды в запасы Чуви. Их заполнение — игровой ориентир, а не измерение суточной нормы. Закрывать все шкалы каждый день не обязательно.'}</p><p>Качество углеводов смотрим по источникам клетчатки: цельным злакам, бобовым, овощам и цельным фруктам. Один продукт может пополнять несколько запасов. Масло, орехи, семена или рыба могут дать вклад в ненасыщенные жиры, когда состав известен.</p><div className="nutrition-method-plate"><PlateGuide small /><p>Гарвардская тарелка — отдельный ориентир пропорций: половина овощей и фруктов, остальное — белковые продукты и цельные злаки.</p></div><p>ВОЗ добавляет ориентиры по разнообразию, клетчатке, соли, свободным сахарам и жирам. Соль и сахар не нужно накапливать; их оцениваем отдельно, когда есть данные.</p><a href="https://nutritionsource.hsph.harvard.edu/healthy-eating-plate/" target="_blank" rel="noreferrer">Гарвардская тарелка</a><span aria-hidden="true"> · </span><a href="https://www.who.int/news-room/fact-sheets/detail/healthy-diet" target="_blank" rel="noreferrer">Рекомендации ВОЗ</a></details>;
}

function SourceMeals({ meals, metric, onOpen }) {
  const contributing = [...meals].reverse().filter(meal => mealAssessment(meal).supplies?.[metric]?.[0] > 0);
  return <ul className="nutrition-source-meals" aria-label="Блюда с этим вкладом">{contributing.map(meal => {
    const photos = meal.photos ?? [];
    const cover = photos[0]?.imageKey ?? meal.imageKey;
    return <li key={meal.id}><button type="button" data-source-meal={meal.id} data-source-metric={metric} onClick={() => onOpen(meal.id, metric)}>
      {photos.length > 1 ? <span className="nutrition-source-photo-set" aria-hidden="true">
        {photos.slice(0,2).map(photo => <img key={photo.id} src={samplePhoto(photo.imageKey).src} alt="" />)}
      </span> : <img src={samplePhoto(cover).src} alt="" />}
      <span><small>{meal.time}{photos.length > 0 && ` · ${photos.length} фото`} · {mealAssessment(meal).supplies[metric][1]}</small>
        <strong>{meal.name}</strong></span><b aria-hidden="true">›</b>
    </button></li>;
  })}</ul>;
}

function DayCampObject({ meals, metric, historical }) {
  const object = CAMP_DAILY_OBJECTS.find(item => item.metric === metric);
  const stage = dailyCampStages(meals)[metric];
  return <figure className="nutrition-day-object">
    <CampStageDrawing board={object.board} pose={object.poses[stage]} />
    <figcaption><small>{historical ? 'Лагерь в этот день' : 'В лагере сегодня'}</small>
      <strong>{object.name} · {object.states[stage].toLocaleLowerCase('ru')}</strong>
    </figcaption>
  </figure>;
}

export function DayFoodAssessment({ meals, binaryContributions = false, historical = false, sourceSummary = false, onOpenSource, initialMetric }) {
  const assessment = dayAssessment(meals);
  const [expanded, setExpanded] = useState(initialMetric ?? null);
  const trigger = useRef(null);
  const detail = useRef(null);
  const detailId = useId();
  const selectedMetric = NUTRITION_METRICS.find(metric => metric.key === expanded);
  const sources = selectedMetric ? nutritionSupplies(meals).values[selectedMetric.key].sources : [];
  const toggle = (key, event) => { trigger.current = event.currentTarget; setExpanded(current => current === key ? null : key); };
  const closeDetail = () => {
    const origin = trigger.current ?? detail.current.closest('.nutrition-day').querySelector(`[data-supply-metric="${expanded}"]`);
    origin?.focus({ preventScroll: !sourceSummary });
    setExpanded(null);
  };
  useLayoutEffect(() => {
    if (sourceSummary && expanded) detail.current?.scrollIntoView({ block: 'nearest' });
  }, [sourceSummary, expanded]);
  const nextToSupplies = sourceSummary && expanded !== 'assessment';
  const details = <section ref={detail} id={detailId} className="nutrition-detail" hidden={!expanded} aria-label={selectedMetric?.label ?? 'Об оценке дня'}>
    {expanded && <><header><h4>{selectedMetric?.label ?? (historical ? 'Об этом дне' : 'О сегодняшнем дне')}</h4><button type="button" aria-label="Свернуть пояснение" onClick={closeDetail}>×</button></header>
      {selectedMetric ? <>{sourceSummary ? <DayCampObject meals={meals} metric={selectedMetric.key} historical={historical} /> : <p className="nutrition-metaphor"><CampSupplyIcon metric={selectedMetric.key} /><span>{CAMP_SUPPLY_METAPHORS[selectedMetric.key].detail}</span></p>}
        {onOpenSource && sources.length ? <SourceMeals meals={meals} metric={selectedMetric.key} onOpen={onOpenSource} /> : <p>{sources.length ? `${historical ? 'Из записей за этот день' : 'Из записей сегодня'}: ${sources.join(', ')}.` : meals.length ? 'В записях пока нет подтверждённого источника. Можно открыть блюдо и уточнить состав.' : historical ? 'За этот день пока нет готовых записей еды.' : 'Источники появятся с первой записью еды.'}</p>}</> : <p>{assessment.reason}</p>}
      <AssessmentMethod binaryContributions={binaryContributions} />
    </>}
  </section>;
  return <section className={`nutrition-day nutrition-compact nutrition-tone-${assessment.tone}`} aria-label="Запасы и оценка дня">
    <h3>{historical ? 'Запасы за этот день' : 'Запасы за сегодня'}</h3>
    <SupplyMeters meals={meals} onSelect={toggle} selected={expanded} detailId={detailId} binaryContributions={binaryContributions} historical={historical} sourceSummary={sourceSummary} />
    {nextToSupplies && details}
    {!!meals.length && <button type="button" className="nutrition-day-verdict" aria-expanded={expanded === 'assessment'} aria-controls={detailId} onClick={event => toggle('assessment', event)}><span>{assessment.short}</span><span className="nutrition-disclosure-chevron" aria-hidden="true">⌄</span></button>}
    {!nextToSupplies && details}
  </section>;
}

function StageComparison({ component, before, after }) {
  const { board, poses, states } = component;
  return <div className="meal-stage-comparison" role="group" aria-label="Изменение в лагере">
    <figure><CampStageDrawing board={board} pose={poses[before]} /><figcaption><small>Было</small>{states[before]}</figcaption></figure>
    <span aria-hidden="true">→</span>
    <figure><CampStageDrawing board={board} pose={poses[after]} /><figcaption><small>Стало</small>{states[after]}</figcaption></figure>
  </div>;
}

function MealContributions({ meal, effect, illustrated, previous, dayLabel, onLocate, firstDayGuide }) {
  const { values } = nutritionSupplies([meal]);
  const rows = [], recalculated = [];
  for (const component of CAMP_DAILY_OBJECTS) {
    const { metric, states, board, poses } = component;
    const mapping = firstDayGuide ? NUTRITION_METRICS.find(item => item.key === metric).label : component.mapping;
    const name = firstDayGuide && metric === 'fats' ? CAMP_SUPPLY_METAPHORS.fats.label : component.name;
    const { fill, sources } = values[metric];
    const before = states[effect?.before?.[metric]];
    const after = states[effect?.after?.[metric]];
    const changed = before && after && before !== after;
    if (!fill && !changed) continue;
    if (illustrated) {
      const ingredients = fill ? sources.filter(Boolean).join(', ') : '';
      const berriesOnLeaves = firstDayGuide && !changed && effect?.after?.[metric] === 0 && metric === 'plants' && ingredients === 'ягоды';
      const destination = <><small>В лагере</small><b>{name}{onLocate && <i aria-hidden="true"> ›</i>}</b></>;
      const list = fill ? rows : recalculated;
      const stageStyle = changed ? (effect.after[metric] < effect.before[metric] ? ' meal-stage-recalculated' : ' meal-object-transition') : '';
      list.push(<li key={metric} data-meal-contribution={fill ? metric : undefined} data-camp-recalculation={fill ? undefined : metric} className={`meal-contribution-card${stageStyle}`}>
        <div className="meal-ingredient"><strong>{ingredients || mapping}</strong>
          {ingredients ? <span>{mapping}</span> : !fill && <span>Прежний вклад снят</span>}
        </div>
        {onLocate ? <button type="button" className="meal-destination meal-locate" data-locate-metric={metric} aria-label={`Показать в лагере · ${name}`} onClick={() => onLocate(metric)}>{destination}</button>
          : <span className="meal-destination">{destination}</span>}
        {changed ? <StageComparison component={component} before={effect.before[metric]} after={effect.after[metric]} />
          : fill > 0 && <div className="meal-steady-state">
            {before && after && <CampStageDrawing board={board} pose={poses[effect.after[metric]]} />}
            <div><strong>{berriesOnLeaves ? 'Ягоды учтены' : 'Вклад учтён'}</strong>{before && after && <p className="meal-stage-steady">{berriesOnLeaves ? 'У ромашек пока листья.' : `Та же стадия · ${after.toLocaleLowerCase('ru')}`}</p>}</div>
          </div>}
      </li>);
      continue;
    }
    const source = [mapping, sources.join(', ')].filter(Boolean).join(' · ');
    rows.push(<li key={metric} data-meal-contribution={metric}>
      <span className="meal-object-icon">{after
        ? <CampStageDrawing board={board} pose={poses[effect.after[metric]]} />
        : <CampSupplyIcon metric={metric} />}</span>
      <div><strong>{name}</strong>
        <span>{fill ? source : 'После уточнения состава'}</span>
        {changed ? <p className="meal-stage-change"><span>{before}</span> → {after.toLocaleLowerCase('ru')}</p>
          : after && <p className="meal-stage-steady">Та же стадия · {after.toLocaleLowerCase('ru')}</p>}
      </div>
      {onLocate && <button type="button" className="meal-locate" aria-label={`Показать в лагере · ${name}`} onClick={() => onLocate(metric)}>В лагере ›</button>}
    </li>);
  }
  const title = previous ? 'Вклад до уточнения' : 'Вклад этого блюда';
  const recalculationTitle = previous ? 'Пересчёт прежнего разбора' : 'Изменения после уточнения';
  const showContributions = rows.length > 0 || !recalculated.length;
  const effectDate = illustrated && dayLabel && <p className="meal-effect-day">В лагере за {dayLabel}</p>;
  return <>
    {showContributions && <section className="nutrition-meal-stores" aria-label={title}>
      <h3>{title}</h3>{effectDate}
      {rows.length ? <ul className="meal-contributions">{rows}</ul> : <p>{illustrated ? 'Пока без подтверждённого вклада.' : 'Пока нет подтверждённого вклада. Можно уточнить состав блюда.'}</p>}
    </section>}
    {recalculated.length > 0 && <section className="nutrition-meal-stores meal-recalculation" aria-label={recalculationTitle}>
      <h3>{recalculationTitle}</h3>{!showContributions && effectDate}
      <ul className="meal-contributions">{recalculated}</ul>
    </section>}
  </>;
}

function UncertainIngredients({ assessment, imageKey }) {
  const sources = confirmedFoodSources(assessment);
  let hint = 'Укажи ингредиенты, чтобы разобрать блюдо.';
  if (sources.length) hint = imageKey === 'meal' && !assessment.supplies?.fats
    ? 'Вид масла по снимку неясен.' : 'Остальные ингредиенты можно уточнить.';
  return <aside className="meal-uncertain-summary" aria-label={assessment.label}>
    <strong>{assessment.label}</strong>
    {sources.length > 0 && <p className="meal-confirmed-sources"><span>На фото</span> {sources.join(' · ')}</p>}
    <p>{hint}</p>
  </aside>;
}

export function MealFoodAssessment({ meal, campEffect, dayLabel, photo, photoPicker, illustrated = false, previous = false, onLocate, firstDayGuide = false }) {
  const assessment = mealAssessment(meal);
  const uncertain = illustrated && assessment.tone === 'unknown';
  const [expanded, setExpanded] = useState(false);
  const trigger = useRef(null);
  const detailId = useId();
  const verdict = <button type="button" ref={trigger} className="nutrition-meal-verdict" aria-expanded={expanded} aria-controls={detailId} onClick={() => setExpanded(!expanded)}><span>{uncertain ? 'Подробнее о разборе' : assessment.label}</span><span className="nutrition-disclosure-chevron" aria-hidden="true">⌄</span></button>;
  const contributions = <MealContributions meal={meal} effect={campEffect} illustrated={illustrated} previous={previous} dayLabel={dayLabel} onLocate={onLocate} firstDayGuide={firstDayGuide} />;
  return <section className={`nutrition-meal nutrition-compact nutrition-tone-${assessment.tone}`} aria-label="Оценка блюда">
    <header className="nutrition-meal-opening">{photo}<div>
      {dayLabel && !illustrated && <small>{dayLabel}</small>}
      <h3 className="nutrition-meal-title">{meal.name}</h3>
      {illustrated ? <div className="meal-entry-meta">
        {meal.recordedAt != null && <time dateTime={new Date(meal.recordedAt).toISOString()}>{dayLabel ? `${dayLabel} · ` : 'Запись в '}{formatCaptureTime(meal.recordedAt)}</time>}
        {photoPicker && <>{meal.recordedAt != null && <span aria-hidden="true">·</span>}{photoPicker}</>}
      </div> : verdict}
    </div></header>
    {uncertain && <UncertainIngredients assessment={assessment} imageKey={meal.imageKey} />}
    {illustrated ? <>{contributions}{verdict}</> : photoPicker}
    <section id={detailId} className="nutrition-detail" hidden={!expanded} aria-label="Об оценке блюда">
      {expanded && <><header><h4>Об этой еде</h4><button type="button" aria-label="Свернуть пояснение" onClick={() => { trigger.current?.focus({ preventScroll:true }); setExpanded(false); }}>×</button></header>
        <p>{assessment.reason}</p><div className="nutrition-next"><strong>Что можно попробовать</strong><p>{assessment.next}</p></div><details className="nutrition-quality-details"><summary>Состав и детали</summary><p>{assessment.qualities.join(' · ') || 'Состав пока неизвестен'}</p><p>Порция: {['небольшая','обычная','большая'][meal.portion] ?? 'обычная'}.</p>{meal.notes && <p>Твои детали: {meal.notes}</p>}<p>Количество соли и свободных сахаров по снимку не установлено.</p></details>
        <AssessmentMethod mealView />
      </>}
    </section>
    {!illustrated && assessment.tone === 'unknown' && <p className="nutrition-uncertainty-note" role="status">{assessment.reason} {!assessment.supplies?.fats && 'Вид масла пока не установлен. '}Состав можно дополнить через «Уточнить».</p>}
    {!illustrated && contributions}
  </section>;
}
