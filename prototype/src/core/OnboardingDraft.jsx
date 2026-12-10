import { useEffect, useRef } from 'react';
import { CAMP_DAILY_OBJECTS } from './camp-daily-states.js';
import { CampStageDrawing } from './CampStageDrawing.jsx';
import { HeroAppearance } from './Headwear.jsx';
import { samplePhoto } from './study-content.js';
import './onboarding-intro.css';
import './onboarding-draft.css';

const INGREDIENTS = [
  { id: 'protein', food: 'Нут', title: 'Нут и палатка', explanation: 'В нуте есть белок. Он помогает мне ставить палатку.' },
  { id: 'carbs', food: 'Гарнир', title: 'Гарнир и костёр', explanation: 'Зёрна в гарнире поддержали мой костёр. Видишь первое пламя?' },
  { id: 'plants', food: 'Овощи', title: 'Овощи и ромашки', explanation: 'От овощей и фруктов в лагере растут ромашки. Сегодня появились бутоны.' },
];

function WelcomeScene() {
  const tent = CAMP_DAILY_OBJECTS.find(object => object.metric === 'protein');
  return <div className="intro-forest" role="img" aria-label="Чуви встречает тебя на поляне возле палатки">
    <span className="intro-forest-tent" aria-hidden="true">
      <CampStageDrawing board={tent.board} pose={tent.poses[1]} />
    </span>
    <HeroAppearance className="intro-forest-hero" />
  </div>;
}

function ExamplePhoto({ ingredient, onIngredientChange }) {
  return <div className="intro-photo" role="group" aria-label="Выбери продукт на учебном фото">
    <img src={samplePhoto('meal').src} alt="Тарелка с нутом, зерновым гарниром и запечёнными овощами" />
    <span className="intro-photo-label">Пример</span>
    {INGREDIENTS.map(item => <button type="button" key={item.id}
      className={`intro-photo-pin intro-pin-${item.id}`}
      aria-pressed={ingredient === item.id}
      onClick={() => onIngredientChange(item.id)}>
      {item.food}
    </button>)}
  </div>;
}

function CampComparison({ selected }) {
  const object = CAMP_DAILY_OBJECTS.find(item => item.metric === selected.id);
  return <div className="intro-comparison">
    <div className="intro-comparison-stages" role="group" aria-label={object.name}>
      {[0, 1].map(stage => <figure key={stage} className="intro-comparison-stage">
        <CampStageDrawing board={object.board} pose={object.poses[stage]} />
        <figcaption><span>{stage === 0 ? 'Было' : 'Стало'}</span> {object.states[stage]}</figcaption>
      </figure>)}
      <span className="intro-comparison-arrow" aria-hidden="true">→</span>
    </div>
    <p>{selected.explanation}</p>
  </div>;
}

export function OnboardingDraft({ step = 'welcome', onStepChange, ingredient = '', onIngredientChange, onFinish }) {
  const heading = useRef(null);
  const scroll = useRef(null);
  const example = step === 'example';
  const selected = INGREDIENTS.find(item => item.id === ingredient);

  useEffect(() => {
    scroll.current?.scrollTo({ top: 0 });
    heading.current?.focus({ preventScroll: true });
  }, [step]);

  return <section className={`onboarding-intro onboarding-story intro-${example ? 'example' : 'welcome'}`}>
    <div className="intro-story-scroll" ref={scroll}>
      {example ? <>
        <header className="intro-example-nav">
          <button type="button" className="intro-back" aria-label="Назад" onClick={() => onStepChange('welcome')}>←</button>
        </header>
        <div className="intro-example-content">
          <h1 tabIndex={-1} ref={heading}>{selected?.title || 'Коснись нута'}</h1>
          <ExamplePhoto ingredient={ingredient} onIngredientChange={onIngredientChange} />
          <div className="intro-photo-response" role="status" aria-atomic="true">
            {selected ? <CampComparison selected={selected} /> : <p>Выбери продукт и посмотри, что изменится в лагере.</p>}
          </div>
        </div>
      </> : <>
        <WelcomeScene />
        <div className="intro-welcome-copy">
          <h1 tabIndex={-1} ref={heading}>Привет, я Чуви!</h1>
          <p>Заходи! Я как раз ставлю палатку. Тут даже нут пригодится.</p>
        </div>
      </>}
    </div>
    <footer className="intro-story-footer">
      {example
        ? <button type="button" className="study-primary" onClick={onFinish}>В свой лагерь <span aria-hidden="true">→</span></button>
        : <>
          <button type="button" className="study-primary" onClick={() => onStepChange('example')}>Попробовать на примере <span aria-hidden="true">→</span></button>
          <button type="button" className="intro-skip" onClick={onFinish}>Сразу в лагерь</button>
        </>}
    </footer>
  </section>;
}
