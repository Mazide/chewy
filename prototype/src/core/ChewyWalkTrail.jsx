import { useId } from 'react';

export const TRAIL_REPEAT = 320;

// All distances are in the hero's 506 × 1060 artboard units.
export function ChewyWalkTrail({ patternRef }) {
  const tile = useId();
  return <svg className="chewy-walk-trail" viewBox="0 0 960 1075" aria-hidden="true">
    <defs><pattern id={tile} ref={patternRef} patternUnits="userSpaceOnUse" viewBox={`0 0 ${TRAIL_REPEAT} 180`}
      width={TRAIL_REPEAT} height="180" x="0" y="900">
      <path fill="#d4d9b9" d="M0 46C38 45 73 52 119 49S219 39 257 44Q290 49 320 46V180H0Z"/>
      <path fill="#ddcfac" d="M0 79C43 80 78 67 133 69S209 84 258 79Q294 75 320 79V180H0Z"/>
      <path fill="#c7b890" d="M0 151C48 143 84 150 117 154S208 160 250 150Q284 141 320 151V180H0Z"/>
      <g fill="none" stroke="#8c986f" strokeWidth="3.5" strokeLinecap="round" strokeLinejoin="round">
        <path d="M51 61q-2-8-7-11m8 11q1-12 6-17m-3 17q4-6 9-7M245 56q-2-8-6-11m7 11q2-7 6-12"/>
      </g>
      <g stroke="#8b8065" strokeWidth="2.5" strokeLinejoin="round">
        <path fill="#b5ae95" d="M80 112q3-9 12-12l14 2 7 8q-14 7-33 2Z"/>
        <path fill="#efe1be" d="M202 136l10-7 12 2 5 6q-12 4-27-1Z"/>
        <path fill="#b4a88c" d="M270 92l7-5 8 2 3 4q-9 3-18-1Z"/>
      </g>
      <g fill="none" stroke="#a59878" strokeWidth="3" strokeLinecap="round">
        <path d="M22 131l12-1m85-14 7-1m24-30 14-1m72 63 8 1m47-22 15-1"/>
      </g>
    </pattern></defs>
    <rect y="932" width="960" height="143" fill={`url(#${tile})`}/>
    <ellipse cx="480" cy="1017" rx="109" ry="9" fill="#716c50" opacity=".15"/>
  </svg>;
}
