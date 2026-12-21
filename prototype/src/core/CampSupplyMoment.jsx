import { useEffect, useState } from 'react';
import { CampSupplyIcon } from './CampSupplyIcon.jsx';
import { stageUrl } from './chewy-style';
import { Mark } from './RecordPage.jsx';
import {useCampIllustrations} from './useCampIllustrations';
import './camp-supply-moment.css';

export function CampSupplyMoment({ pieces, moment, objects, device, appLayout = false, showCaption = true, stages }) {
  const [visible, setVisible] = useState(false);
  useEffect(() => {
    if (moment?.requested) { setVisible(true); return; }
    const remaining = (moment?.createdAt ?? 0) + 4200 - Date.now();
    setVisible(remaining > 0);
    if (remaining <= 0) return;
    const timer = window.setTimeout(() => setVisible(false), remaining);
    return () => window.clearTimeout(timer);
  }, [moment]);
  const {metaphors}=useCampIllustrations();
  const metaphor = metaphors[moment?.metric];
  const target = objects.find(object => object.id === metaphor?.zone);
  const hero = objects.find(object => object.id === 'hero');
  if (!visible || !target || !hero) return null;
  const [x,y,w,h] = target.frame;
  if (appLayout) {
    const object = pieces.find(item => item.metric === moment.metric);
    const current = moment.stage != null && stages?.[moment.metric] === moment.stage;
    const changed = current && moment.changed && object.stages[moment.beforeStage] != null;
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
        <span className="moment-art" aria-hidden="true">
          {changed && <><img src={stageUrl(object, moment.beforeStage)} alt="" /><Mark name="arrow" /></>}
          <img src={stageUrl(object, stages[moment.metric])} alt="" />
        </span>
        <div><strong>{object.name} · {moment.dish}</strong>
          <small>{changed ? object.stages[moment.beforeStage][1] + ' → ' + object.stages[moment.stage][1]
            : current ? object.stages[moment.stage][1] : 'Вклад блюда'}</small>
        </div>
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
