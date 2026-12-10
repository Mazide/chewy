import shapes from './camp-shadow-shapes.json';
import { SANDBOX_DEVICES } from './sandbox-scene-layout';

// Percentages of each cropped artboard. The broad ellipse sits under the mass;
// the smaller ellipses touch the actual wheels, shoes, stakes or fuel.
const footprints = {
  hero: { base: 98, ambient: [50, 98, 45, 2.6], contacts: [[21, 98, 12, 1.05], [76, 98, 12, 1.05]] },
  wagon: { base: 88, ambient: [49, 89, 49, 9], contacts: [[15, 89.8, 6.2, 1.9], [51.5, 95.4, 7.2, 2.1], [83, 90, 5.8, 1.6]] },
  tent: { base: 84, ambient: [51, 82, 46, 8], contacts: [[23, 79.5, 15, 2.3], [52, 85, 16, 2.6], [80, 81, 10, 2]] },
  'branch-hut': { base: 80, ambient: [50, 82, 46, 11], contacts: [[9, 81, 5, 1.8], [40, 90, 5, 2], [55, 95, 5, 2], [92, 81, 4, 1.6]] },
  lantern: { base: 96, ambient: [51, 96, 49, 4.7], contacts: [[51, 96.5, 35, 1.8]] },
  'firefly-jar': { base: 84, ambient: [50, 84, 36, 6], contacts: [[50, 84.8, 21, 2.3]] },
  'paper-lantern': { base: 95, ambient: [77, 95, 24, 4], contacts: [[77, 95.8, 18, 1.6]] },
  daisies: { base: 95, ambient: [50, 95, 36, 5], contacts: [[51, 96, 18, 2.5]] },
  'tomato-bed': { base: 95, ambient: [50, 95, 51, 5], contacts: [[47, 97, 42, 2]] },
  'lettuce-bed': { base: 95, ambient: [52, 95, 47, 5], contacts: [[53, 96, 40, 2.2]] },
  campfire: { base: 81, ambient: [50, 85, 45, 10], contacts: [[23, 92, 11, 2.7], [66, 83, 18, 2.7]] },
  'kettle-fire': { base: 91, supportBase: 75, ambient: [47, 87, 42, 7.5], contacts: [[26, 95, 10, 2], [61, 89, 12, 1.8], [74, 74.8, 4.5, 1.6]] },
  'tripod-pot': { base: 89, ambient: [50, 91, 48, 7], contacts: [[8, 89, 4, 1.6], [50, 95, 24, 2.3], [93, 90.5, 4, 1.6]] },
  'vegetable-spit': { base: 92, supportBase: 69, supportSlope: .25, ambient: [48, 89, 45, 8], contacts: [[17, 72, 4, 1.7], [47, 95, 19, 2.8], [80, 89, 4, 2]] },
  'flatbread-hearth': { base: 86, ambient: [48, 87, 48, 10], contacts: [[22, 92, 16, 2.9], [59, 94, 7, 2.1], [83, 75, 10, 2.6]] },
};

export function groundContact(id) {
  const [x, y] = footprints[id].ambient;
  return [x / 100, y / 100];
}

const sunlight = {
  morning: { side: .46, forward: .24, opacity: .32 },
  day: { side: -.105, forward: .145, opacity: .29 },
  evening: { side: -.51, forward: .26, opacity: .34 },
  night: { side: -.10, forward: .085, opacity: .08 },
};

export function shadowShape(piece, stages) {
  const poses = shapes[piece.id];
  return poses[stages[piece.key]] ?? poses[0];
}

function SoftPatch({ ellipse: [cx, cy, rx, ry], ink, opacity }) {
  return <ellipse cx={cx} cy={cy} rx={rx} ry={ry} fill={ink} opacity={opacity}/>;
}

export function CampGroundShadows({ pieces, stages, prefix, background, phase, weather }) {
  const light = sunlight[phase];
  const diffusion = { clear: 1, cloudy: .42, rain: .2 }[weather];
  const stain = 'url(#' + prefix + '-contact)';
  return <svg className="camp-fitting-shadows" aria-hidden="true" focusable="false"
    viewBox={`0 0 ${SANDBOX_DEVICES.standard.width} ${SANDBOX_DEVICES.standard.height}`} preserveAspectRatio="none"
    style={{maskImage: 'var(--camp-ground-mask, url(/camp-svg/backgrounds/ground-masks/' + background + '.svg))'}}>
    <defs>
      <radialGradient id={prefix + '-contact'}>
        <stop offset="0" stopColor="#343329" stopOpacity=".97"/>
        <stop offset=".46" stopColor="#414032" stopOpacity=".77"/>
        <stop offset="1" stopColor="#484734" stopOpacity="0"/>
      </radialGradient>
      <linearGradient id={prefix + '-cast'} x1="0" y1="0" x2="0" y2="1" gradientUnits="objectBoundingBox">
        <stop offset="0" stopColor="#474638" stopOpacity=".62"/>
        <stop offset="1" stopColor="#38382e"/>
      </linearGradient>
      <filter id={prefix + '-soften'} x="-30%" y="-100%" width="160%" height="300%" colorInterpolationFilters="sRGB">
        <feGaussianBlur stdDeviation={weather === 'clear' ? '1.1 0.85' : '2 1.4'}/>
      </filter>
      {pieces.map(piece => {
        const {floor} = shadowShape(piece, stages);
        return floor && <clipPath key={piece.id} id={prefix + '-floor-' + piece.id} clipPathUnits="objectBoundingBox">
          <path transform="scale(.01)" clipRule="evenodd" d={'M0 0H100V100H0Z' + floor}/>
        </clipPath>;
      })}
    </defs>
    {pieces.map(piece => {
      const [x, y, width, height] = piece.frame;
      const {base, supportBase, supportSlope, ambient, contacts} = footprints[piece.id];
      const {cast, support} = shadowShape(piece, stages);
      const side = light.side * height / width * diffusion;
      const forward = light.forward * diffusion;
      // Project height above each contact line onto the ground. An oblique
      // support (the spit) has one foot farther from the viewer than the other.
      const projection = (foot, slope = 0) =>
        `matrix(${1 + side*slope} ${(1 + forward)*slope} ${-side} ${-forward} ${side*foot} ${(1 + forward)*foot})`;
      return <g key={piece.id} data-shadow-for={piece.id} transform={`translate(${x} ${y}) scale(${width/100} ${height/100})`}>
        <g filter={'url(#' + prefix + '-soften)'} opacity={light.opacity * diffusion}
          fillRule="evenodd" fill={'url(#' + prefix + '-cast)'}>
          <path d={cast} transform={projection(base)}/>
          {support && <path d={support} transform={projection(supportBase, supportSlope)}/>}
        </g>
        <SoftPatch ellipse={ambient} ink={stain} opacity={phase === 'night' ? .30 : .37}/>
        {contacts.map((point, i) => <SoftPatch key={i} ellipse={point} ink={stain} opacity={.55}/>)}
      </g>;
    })}
  </svg>;
}
