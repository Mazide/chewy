import { useLayoutEffect, useRef, useState } from 'react';
import { CampStageDrawing } from './CampStageDrawing.jsx';
import { CAMP_DAILY_OBJECTS } from './camp-daily-states.js';
import { CAMP_SUPPLY_METAPHORS } from './camp-supply-metaphors.js';

const EXPLANATIONS = {
  protein: 'Белок из нута помогает Чуви ставить палатку.',
  carbs: 'Углеводы с клетчаткой, например из овсянки, поддерживают огонь.',
  plants: 'Овощи, фрукты и ягоды помогают ромашкам расти.',
  fats: 'Ненасыщенные жиры, например из оливкового масла, дают масло для лампы.',
};

export function FirstDayCampGuide() {
  return <details className="journal-first-day-guide">
    <summary>Как еда меняет лагерь</summary>
    <p>Лагерь меняется от блюд в сегодняшнем дневнике. Одно блюдо может поддержать сразу несколько предметов.</p>
    <ul>{CAMP_DAILY_OBJECTS.map(({ metric, board, poses }) => <li key={metric}>
      <CampStageDrawing board={board} pose={poses[1]} />
      <div><strong>{CAMP_SUPPLY_METAPHORS[metric].label}</strong><p>{EXPLANATIONS[metric]}</p></div>
    </li>)}</ul>
  </details>;
}

export function FirstDayReminders({ value, onChange }) {
  const [step, setStep] = useState('summary');
  const [time, setTime] = useState(value.time);
  const [failed, setFailed] = useState(false);
  const section = useRef(null);
  const moveFocus = useRef(false);
  const enabled = value.status === 'on';
  useLayoutEffect(() => {
    if (!moveFocus.current) return;
    section.current.querySelector('input, button')?.focus({ preventScroll: true });
    moveFocus.current = false;
  }, [step, value.status]);
  const showStep = next => { moveFocus.current = true; setFailed(false); setStep(next); };
  const edit = () => { setTime(value.time); showStep('time'); };
  const save = (status, selectedTime = value.time) => {
    if (onChange({ status, time: selectedTime }) === false) { setFailed(true); return; }
    showStep('summary');
  };
  const chooseTime = event => {
    event.preventDefault();
    if (enabled || value.status === 'off') save('on', time);
    else showStep('permission');
  };
  return <section ref={section} className="journal-first-day-reminders" aria-label="Напоминания о фото">
    {step === 'time' ? <form onSubmit={chooseTime}>
      <label>Когда напомнить о фото?<input type="time" required value={time} onChange={event => setTime(event.target.value)} /></label>
      <div className="journal-reminder-actions"><button type="submit">{enabled || value.status === 'off' ? 'Сохранить' : 'Дальше'}</button>
        <button type="button" onClick={() => showStep('summary')}>Отмена</button></div>
    </form> : step === 'permission' ? <>
      <h3>Разрешить уведомления?</h3>
      <p>Проба разрешения. Напоминание о фото в {time} останется настройкой этого прототипа.</p>
      <div className="journal-reminder-actions"><button type="button" onClick={() => save('on', time)}>Разрешить</button>
        <button type="button" onClick={() => save('denied', time)}>Не разрешать</button></div>
    </> : value.status === 'new' ? <>
      <h3>Напомнить о фото?</h3>
      <p>Выбери удобное время для следующей встречи.</p>
      <div className="journal-reminder-actions"><button type="button" onClick={edit}>Настроить</button>
        <button type="button" onClick={() => save('later')}>Позже</button></div>
    </> : value.status === 'later' ? <button className="journal-remind-later" type="button" onClick={edit}>Настроить напоминание о фото</button> : <>
      <h3>Напоминание о фото</h3>
      <p>{enabled ? `Время в прототипе — ${value.time}.` : value.status === 'denied' ? 'Доступ в прототипе закрыт.' : 'Выключено'}</p>
      <div className="journal-reminder-actions"><button type="button" onClick={edit}>{enabled ? 'Изменить время' : 'Настроить'}</button>
        {enabled && <button type="button" onClick={() => save('off')}>Выключить</button>}</div>
    </>}
    {failed && <p role="alert">Не удалось сохранить настройку. Попробуй ещё раз.</p>}
  </section>;
}
