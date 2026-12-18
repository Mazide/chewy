import { useEffect, useRef } from 'react';
import { CAMP_DAILY_OBJECTS } from './camp-daily-states.js';
import { CampStageDrawing } from './CampStageDrawing.jsx';
import { HeroAppearance } from './Headwear.jsx';
import { INTRO_WORDS } from './onboarding-words.js';
import { samplePhoto } from './study-content.js';
import './onboarding-intro.css';
import './onboarding-draft.css';

const { welcome: WELCOME, example: EXAMPLE, products: INGREDIENTS } = INTRO_WORDS;

function WelcomeScene() {
  const tent = CAMP_DAILY_OBJECTS.find(object => object.metric === 'protein');
  return <div className="intro-forest" role="img" aria-label={WELCOME.scene}>
    <span className="intro-forest-tent" aria-hidden="true">
      <CampStageDrawing board={tent.board} pose={tent.poses[1]} />
    </span>
    <HeroAppearance className="intro-forest-hero" />
  </div>;
}

function ExamplePhoto({ ingredient, onIngredientChange }) {
  return <div className="intro-photo" role="group" aria-label={EXAMPLE.choice}>
    <img src={samplePhoto('meal').src} alt={EXAMPLE.photo} />
    <span className="intro-photo-label">{EXAMPLE.mark}</span>
    {INGREDIENTS.map(item => <button type="button" key={item.metric}
      className={`intro-photo-pin intro-pin-${item.metric}`}
      aria-pressed={ingredient === item.metric}
      onClick={() => onIngredientChange(item.metric)}>
      {item.food}
    </button>)}
  </div>;
}

function CampComparison({ selected }) {
  const object = CAMP_DAILY_OBJECTS.find(item => item.metric === selected.metric);
  return <div className="intro-comparison">
    <div className="intro-comparison-stages" role="group" aria-label={object.name}>
      {[0, 1].map(stage => <figure key={stage} className="intro-comparison-stage">
        <CampStageDrawing board={object.board} pose={object.poses[stage]} />
        <figcaption><span>{stage === 0 ? EXAMPLE.before : EXAMPLE.after}</span> {object.states[stage]}</figcaption>
      </figure>)}
      <span className="intro-comparison-arrow" aria-hidden="true">→</span>
    </div>
    <p>{selected.words}</p>
  </div>;
}

export function OnboardingDraft({ step = 'welcome', onStepChange, ingredient = '', onIngredientChange, onFinish }) {
  const heading = useRef(null);
  const scroll = useRef(null);
  const example = step === 'example';
  const selected = INGREDIENTS.find(item => item.metric === ingredient);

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
          <h1 tabIndex={-1} ref={heading}>{selected?.title || EXAMPLE.title}</h1>
          <ExamplePhoto ingredient={ingredient} onIngredientChange={onIngredientChange} />
          <div className="intro-photo-response" role="status" aria-atomic="true">
            {selected ? <CampComparison selected={selected} /> : <p>{EXAMPLE.text}</p>}
          </div>
        </div>
      </> : <>
        <WelcomeScene />
        <div className="intro-welcome-copy">
          <h1 tabIndex={-1} ref={heading}>{WELCOME.title}</h1>
          <p>{WELCOME.text}</p>
        </div>
      </>}
    </div>
    <footer className="intro-story-footer">
      {example
        ? <button type="button" className="study-primary" onClick={onFinish}>{EXAMPLE.finish} <span aria-hidden="true">→</span></button>
        : <>
          <button type="button" className="study-primary" onClick={() => onStepChange('example')}>{WELCOME.example} <span aria-hidden="true">→</span></button>
          <button type="button" className="intro-skip" onClick={onFinish}>{WELCOME.skip}</button>
        </>}
    </footer>
  </section>;
}
