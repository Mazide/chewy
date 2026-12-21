import { useContext } from 'react';
import { ArtPreview } from './ArtPreview';
import { artUrl, stageUrl } from './chewy-style';
import { camps, JourneyBackdrop } from './JourneyBackdrop';
import { HeroAppearance } from './Headwear';
import { pets, petPath } from './style-catalog';
import { recordObjects } from './meal-record.js';
import './meal-record.css';

export function useRecordObjects(inventory) {
  const art = useContext(ArtPreview);
  return recordObjects(inventory, art?.looks);
}

export function Mark({ name }) {
  return <img className="record-mark" src={artUrl('icons/' + name)} alt="" draggable={false} />;
}

function Landscape({ objects, stages, step, phase, preview }) {
  const camp = camps[Math.min(step, camps.length - 1)];
  const looks = Object.fromEntries(objects.map(item => ['data-' + item.slot, item.id]));
  return <div className="record-landscape scene-trial hearth art-v1" {...looks} data-variant={camp.variant} aria-hidden="true" inert="">
    {preview?.background ? preview.background(preview.phase ?? phase) : <JourneyBackdrop camp={camp} phase={phase} motion={false} />}
    <div className={`sandbox-time-${preview?.phase ?? phase}`}>
      {objects.map(item => <div className="sandbox-world-object" key={item.metric} data-scene-object={item.zone} data-daily-stage={stages[item.metric]}>
        <img src={stageUrl(item, stages[item.metric])} alt="" />
      </div>)}
    </div>
  </div>;
}

// Frame the characters in the space left below short entries. A long sheet
// can cover the whole scene without cutting across a face.
function Clearing({ inventory, heroState }) {
  const pet = inventory.applied.pet;
  return <div className="record-clearing" aria-hidden="true">
    <HeroAppearance expression={heroState} headwearId={inventory.applied.headwear} />
    <img src={artUrl(petPath(pets[pet] ? pet : 'pet'))} alt="" />
  </div>;
}

export function RecordPage({ inventory, landscape, tools, actions, className = '', children }) {
  const objects = useRecordObjects(inventory);
  return <div className={`meal-record ${className}`}>
    <Landscape {...landscape} objects={objects} />
    {tools && <header className="record-tools">{tools}</header>}
    {children}
    <Clearing inventory={inventory} heroState={landscape.heroState} />
    {actions && <footer className="record-actions">{actions}</footer>}
  </div>;
}

export function BackChip({ label, onBack, buttonRef }) {
  return <button type="button" ref={buttonRef} className="record-button record-chip" aria-label={label} onClick={onBack}>
    <Mark name="back" />
  </button>;
}
