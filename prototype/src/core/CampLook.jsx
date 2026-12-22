import { camps, JourneyBackdrop } from './JourneyBackdrop.jsx';
import { CampBackdrop } from './CampBackdrop.jsx';
import { artUrl, stylePlate, collection, stageUrl } from './chewy-style.js';
import { GardenAppearance } from './GardenAppearance.jsx';
import { gardenAppearance } from './demo-inventory.js';
import { StyleMotion } from './StyleMotion.jsx';
import { scenes } from './style-catalog.js';

export function campAt(step, background) {
  return camps.find(camp => 'world-' + camp.biome === background) ?? camps[Math.min(step, camps.length - 1)];
}

export function CampView({ camp, background, phase, motion = false }) {
  return scenes[background]
    ? <div className="camp-look-plate"><CampBackdrop plateUrl={stylePlate} id={background} label={scenes[background]} phase={phase} paused={!motion} /></div>
    : <JourneyBackdrop {...{camp, phase, motion}} />;
}

export function CampLight({ id }) {
  const light = collection.find(item => item.slot === 'light' && item.id === id);
  return light && <div className="camp-decor" data-light={id}><img src={stageUrl(light, 2)} alt={light.name} /></div>;
}

// The original garden purchases are decorative pictures. The other looks
// use their daily stages, both behind the paper and in the live camp.
export function GardenPicture({ id }) {
  if (id === 'garden-lush' || id === 'garden-base') return <GardenAppearance appearance={id} />;
  const flowers = <img src={artUrl('daisies/03-flowers')} alt="" />;
  return <span className="camp-flowers" data-garden-appearance={id}>{flowers}{id === 'garden-bloom' && flowers}</span>;
}

export function CampPiece({ item, inventory, stage, label, motion = false }) {
  const garden = gardenAppearance(inventory);
  if (item.slot === 'garden' && ['flowers','garden-bloom','garden-lush'].includes(garden)) {
    return <GardenPicture id={garden} />;
  }
  return motion ? <StyleMotion path={item.id + '/' + item.poses[stage]} label={label} enabled />
    : <img src={stageUrl(item, stage)} alt="" />;
}
