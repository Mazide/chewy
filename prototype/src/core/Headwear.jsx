import { createContext, useContext } from 'react';
import { StudyContentContext } from './StudyMedia.jsx';
import { CustomChewy } from './CustomChewy.jsx';
import { HatArtwork } from './HatArtwork.jsx';
import { heroHeadwearLabel } from './hero-appearance.js';
import './headwear.css';

export const HeroAppearanceContext = createContext(undefined);

export function Headwear({ id, className = '' }) {
  const label = heroHeadwearLabel(id);
  if (!id || !label) return null;
  return <svg className={`headwear ${className}`} viewBox="0 0 140 90" role="img" aria-label={label} data-headwear={id}>
    <HatArtwork id={id} />
  </svg>;
}

export function HeroAppearance({ expression, appearance, stick, headwearId = null, className = '', viewBox, animated = false }) {
  const content = useContext(StudyContentContext);
  const savedAppearance = useContext(HeroAppearanceContext);
  const hat = headwearId && heroHeadwearLabel(headwearId);
  const label = hat ? `Чуви · ${hat}` : 'Чуви';
  // The mirror always previews the artwork, including in the layout workbench.
  const showArt = content || appearance !== undefined;
  return <div className={`study-media study-media-hero hero-appearance${showArt ? ' study-media-content' : ''} ${className}`} role="img" aria-label={label} data-headwear={hat ? headwearId : 'none'}>
    {showArt ? <CustomChewy stick={stick} expression={expression} appearance={appearance ?? savedAppearance} headwearId={headwearId} animated={animated}
      {...(viewBox ? { viewBox } : {})} aria-hidden="true" /> : <span>{label}</span>}
  </div>;
}
