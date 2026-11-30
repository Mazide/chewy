import { useEffect, useState } from 'react';
import { CampSupplyIcon } from './CampSupplyIcon.jsx';
import { CampStageDrawing } from './CampStageDrawing.jsx';
import { CAMP_SUPPLY_METAPHORS } from './camp-supply-metaphors.js';
import { CAMP_DAILY_OBJECTS } from './camp-daily-states.js';
import './camp-supply-moment.css';

export function CampSupplyMoment({ moment, objects, device, appLayout = false, showCaption = true, stages }) {
  const [visible, setVisible] = useState(false);
  useEffect(() => {
    if (moment?.requested) { setVisible(true); return; }
    const remaining = (moment?.createdAt ?? 0) + 4200 - Date.now();
    setVisible(remaining > 0);
    if (remaining <= 0) return;
    const timer = window.setTimeout(() => setVisible(false), remaining);
    return () => window.clearTimeout(timer);
  }, [moment]);
  const metaphor = CAMP_SUPPLY_METAPHORS[moment?.metric];
  const target = objects.find(object => object.id === metaphor?.zone);
  const hero = objects.find(object => object.id === 'hero');
  if (!visible || !target || !hero) return null;
  const [x,y,w,h] = target.frame;
  if (appLayout) {
    const object = CAMP_DAILY_OBJECTS.find(item => item.metric === moment.metric);
    const current = moment.stage != null && stages?.[moment.metric] === moment.stage;
    const changed = current && moment.changed && object.states[moment.beforeStage] != null;
    const leftEdge = Math.max(3, x), rightEdge = Math.min(device.width - 3, x + w);
    const ringWidth = Math.min(75, .8 * (rightEdge - leftEdge));
    const center = Math.max(leftEdge + ringWidth / 2, Math.min(x + w / 2, rightEdge - ringWidth / 2));
    const ground = y + h * .93;
    // Scene order follows the objects' feet. A ring drawn over a foreground
    // object can label that object instead. The outline follows the chosen art.
    const covered = objects.slice(objects.indexOf(target) + 1).some(({ frame: [left, top, width, height] }) =>
      left < center + ringWidth / 2 && left + width > center - ringWidth / 2 && top < ground + 6 && top + height > ground - 6);
    return <div className="camp-meal-highlight">
      {ringWidth > 0 && !covered && <span className="camp-object-ring" aria-hidden="true" style={{ left: `${center / device.width * 100}%`, top: `${ground / device.height * 100}%`, width: `${ringWidth / device.width * 100}%` }} />}
      {showCaption && !moment.requested && <div className="camp-meal-change" role="status">
        <span className="camp-change-drawing" aria-hidden="true">{current ? <CampStageDrawing board={object.board} pose={object.poses[moment.stage]} /> : <CampSupplyIcon metric={moment.metric} />}</span>
        <div className="camp-change-context"><strong>{object.name}</strong><span>· {moment.dish}</span></div>
        <div className="camp-change-stages">{changed ? <>
          <span><span className="capture-sr-only">Было · </span>{object.states[moment.beforeStage]}</span>
          <span aria-hidden="true">→</span><b><span className="capture-sr-only">Стало · </span>{object.states[moment.stage]}</b>
        </> : current ? <><span>Та же стадия</span><span aria-hidden="true">·</span><b>{object.states[moment.stage]}</b></> : <span>Вклад блюда</span>}</div>
      </div>}
    </div>;
  }
  const [hx,hy,hw,hh] = hero.frame;
  // Anchor to the actual layout, including device scaling and user placements.
  const left = (x + w / 2) / device.width * 100;
  const top = (y + h * .25) / device.height * 100;
  return <div key={moment.createdAt} className={`camp-supply-moment camp-supply-moment-${moment.metric}`} role="status" aria-label={`${metaphor.label} — в лагерь Чуви`} style={{ left:`${left}%`, top:`${top}%`, '--supply-travel-x':`${(hx + hw / 2 - x - w / 2) / device.width * 100}cqw`, '--supply-travel-y':`${(hy + hh * .55 - y - h * .25) / device.width * 100}cqw` }}>
    <span className="camp-supply-halo" aria-hidden="true" />
    <CampSupplyIcon metric={moment.metric} className="camp-supply-arrival" />
  </div>;
}
