import { useContext, useEffect, useRef } from 'react';
import { ArtPreview } from './ArtPreview';
import { artUrl } from './chewy-style';
import { campAt, CampLight, CampPiece, CampView } from './CampLook.jsx';
import { HeroAppearance } from './Headwear';
import { pets, petPath } from './style-catalog';
import { recordObjects } from './meal-record.js';
import './meal-record.css';

export function useRecordObjects(inventory, looks) {
  const art = useContext(ArtPreview);
  return recordObjects(inventory, looks ?? art?.looks);
}

export function Mark({ name }) {
  return <img className="record-mark" src={artUrl('icons/' + name)} alt="" draggable={false} />;
}

function Landscape({ objects, stages = {}, step = 0, phase = 'day', preview, inventory, cast, heroState }) {
  const { background, light, pet, headwear, prop } = inventory.applied;
  const camp = campAt(step, background);
  const looks = Object.fromEntries(objects.map(item => ['data-' + item.slot, item.id]));
  return <div className="record-landscape scene-trial hearth art-v1" {...looks} data-variant={camp.variant} aria-hidden="true" inert="">
    {!background && preview?.background ? preview.background(preview.phase ?? phase) : <CampView {...{camp, phase, background}} />}
    <div className={`sandbox-time-${preview?.phase ?? phase}`}>
      {objects.map(item => <div className="sandbox-world-object" key={item.metric} data-scene-object={item.zone} data-daily-stage={stages[item.metric] ?? 0}>
        <CampPiece {...{item, inventory}} stage={stages[item.metric] ?? 0} />
      </div>)}
      <CampLight id={light} />
      {cast && <>
        <div className="sandbox-world-object" data-scene-object="hero"><HeroAppearance expression={heroState} headwearId={headwear} stick={!!prop} /></div>
        <div className="sandbox-world-object" data-scene-object="pet"><img src={artUrl(petPath(pets[pet] ? pet : 'pet'))} alt="" /></div>
      </>}
    </div>
  </div>;
}

// Frame the characters in the space left below short entries. A long sheet
// can cover the whole scene without cutting across a face.
function Clearing({ inventory, heroState }) {
  const pet = inventory.applied.pet;
  return <div className="record-clearing" aria-hidden="true">
    <HeroAppearance expression={heroState} stick={!!inventory.applied.prop} headwearId={inventory.applied.headwear} />
    <img src={artUrl(petPath(pets[pet] ? pet : 'pet'))} alt="" />
  </div>;
}

// The sheet scrolls behind its lower edge. Two things may not stay there unseen: the field
// being typed in, once the keyboard takes its part of the screen, and a failure that was just told.
function useInSight() {
  const page = useRef(null), told = useRef(null);
  useEffect(() => {
    const showField = () => {
      const field = document.activeElement;
      if (field?.matches('input, textarea') && page.current?.contains(field)) field.scrollIntoView({ block: 'nearest' });
    };
    window.addEventListener('resize', showField);
    return () => window.removeEventListener('resize', showField);
  }, []);
  useEffect(() => {
    const alert = page.current.querySelector('.record-page [role="alert"]');
    if (alert && alert !== told.current) alert.scrollIntoView({ block: 'nearest' });
    told.current = alert;
  });
  return page;
}

export function RecordPage({ inventory, landscape = {}, tools, actions, className = '', children, cast = false, clearing = true, looks }) {
  const objects = useRecordObjects(inventory, looks);
  const page = useInSight();
  return <div ref={page} className={`meal-record ${className}`}>
    <Landscape {...landscape} inventory={inventory} cast={cast} objects={objects} />
    {tools && <header className="record-tools">{tools}</header>}
    {children}
    {clearing && (cast ? <div className="record-clearing" /> : <Clearing inventory={inventory} heroState={landscape.heroState} />)}
    {actions && <footer className="record-actions">{actions}</footer>}
  </div>;
}

export function BackChip({ label, onBack, buttonRef }) {
  return <button type="button" ref={buttonRef} className="record-button record-chip" aria-label={label} onClick={onBack}>
    <Mark name="back" />
  </button>;
}
