import { HERO_WORDS } from './hero-words.js';
import './hero-state.css';

// Placeholder symbols; the full set of reactions is designed in stage 5.
const ICONS = { idle: '♪', happy: '♥', sleeping: '☾', returning: '✦' };

export function HeroState({ state = 'idle', name, compact = false }) {
  const resolvedState = Object.hasOwn(HERO_WORDS, state) ? state : 'idle';
  const content = HERO_WORDS[resolvedState];
  return <div className={`hero-state hero-state-${resolvedState}${compact ? ' hero-state-compact' : ''}`}
    data-hero-state={resolvedState} role="status" aria-live="polite" aria-atomic="true">
    <span className="hero-state-icon" aria-hidden="true">{ICONS[resolvedState]}</span>
    <span className="hero-state-copy"><span className="hero-state-label">{content.label.replace('Чуви', () => name || 'Чуви')}</span>{name && <strong className="hero-state-name" aria-hidden="true">{name}</strong>}{content.text}</span>
  </div>;
}
