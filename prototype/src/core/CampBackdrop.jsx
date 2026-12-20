import { useCallback, useId, useRef } from 'react';
import { RiveCampObject } from './RiveCampObject';
import './camp-backdrop.css';

export const CAMP_WEATHER = { clear: 'Ясно', cloudy: 'Облачно', rain: 'Дождь' };
export const backgroundUrl = id => '/camp-svg/backgrounds/' + id + '.svg';
const terrainUrl = id => backgroundUrl(id) + (id === '01-lake' ? '' : '#terrain');

function plateCanvas(image, mask) {
  const canvas = document.createElement('canvas');
  canvas.width = image.naturalWidth;
  canvas.height = image.naturalHeight;
  const ctx = canvas.getContext('2d');
  ctx.drawImage(image, 0, 0, canvas.width, canvas.height);
  if (mask) {
    ctx.globalCompositeOperation = 'destination-out';
    ctx.drawImage(mask, 0, 0, canvas.width, canvas.height);
  }
  return canvas;
}

async function decodedImage(src) {
  const image = new Image();
  image.crossOrigin = 'anonymous';
  image.src = src;
  await image.decode();
  return image;
}

export async function prepareBackdrop(id) {
  const sources = [terrainUrl(id), backgroundUrl('sky-masks/' + id), backgroundUrl('ground-masks/' + id)];
  if (id !== '01-lake') sources.push(backgroundUrl('details/' + id));
  const [terrain, sky, ground, details] = await Promise.all(sources.map(decodedImage));
  // Use these same decoded pixels on the first visible frame. Assigning the SVG
  // URLs to fresh DOM and CSS layers would initiate independent image requests.
  const groundMask = await decodedImage(plateCanvas(ground).toDataURL());
  return { terrain: plateCanvas(terrain, sky), details, groundMask };
}

function PreparedPlate({ image }) {
  const attach = useCallback(node => {
    if (node) node.replaceChildren(image);
  }, [image]);
  return <div ref={attach} className="camp-prepared-plate" aria-hidden="true"/>;
}

const cloud = 'M0 32 Q7 22 24 22 Q31 11 49 15 C59 -4 91 -4 107 11 Q124 7 135 19 Q158 16 170 31 Q189 30 197 38 C147 41 91 37 56 39 Q12 42 0 36 Z';
const cloudBanks = [[-77,51,1.45],[218,22,1.08],[426,86,1.2],[52,156,.98],[287,203,1.34]];
const rain = Array.from({length:100},(_,i)=>({
  x:(i%8)*80+((i*37)%83)-18, y:Math.floor(i/8)*107+(i*29)%89-30,
  delay:-(i*43%137)/100, duration:.68+(i%5)*.1, length:10+(i%4)*3,
}));
const stars = [[96,80],[166,149],[233,55],[307,206],[370,66],[429,105],[349,284],[107,232],[252,129],[485,257]];
// Height of the eastern skyline at the sunrise position in each composition.
const horizons = {
  '01-lake': 403, '02-grove': 361, '03-meadow': 362, '04-coast': 377,
  '05-alpine': 164, '06-desert': 295, '07-beach': 347, '08-conifers': 365,
};
// Visible depth of water below the horizon in the reflected sun's path.
const waterDepth = { '01-lake': 44, '04-coast': 66, '07-beach': 95 };
const sunriseX = 195;
const skyColors = {
  morning: { clear: ['#a4b9d1', '#e4caca', '#f4c295'], cloudy: ['#a6b3c3', '#d5c7c6', '#edccb0'], rain: ['#8998a7', '#b5b4b7', '#cfc2ae'] },
  day:     { clear: ['#83b9d9', '#b5d9e7', '#d4e8e7'], cloudy: ['#a1b9c7', '#c3d1d4', '#dbe1d9'], rain: ['#7d929e', '#a5b4bc', '#bfc9c7'] },
  evening: { clear: ['#9198ba', '#d9adae', '#f3b37e'], cloudy: ['#999bad', '#c4aab0', '#dcbaa0'], rain: ['#768495', '#9e9ca7', '#bda8a1'] },
  night:   { clear: ['#263752', '#415978', '#657d8b'], cloudy: ['#323f56', '#4c5c6f', '#6c7880'], rain: ['#293749', '#415062', '#586772'] },
};

export function Sky({id, phase, weather, horizon = horizons[id], children}) {
  const paintId = useId();
  const ramp = paintId + '-sky';
  const glow = paintId + '-glow';
  const morning = phase === 'morning';
  const evening = phase === 'evening';
  const night = phase === 'night';
  const clear = weather === 'clear';
  const lowSun = morning || evening;
  const colors = skyColors[phase][weather];
  const sunX = morning ? sunriseX : evening ? 414 : 338;
  const sunY = lowSun ? horizon - (morning ? 16 : 10) : Math.round(horizon * .29);
  const radius = lowSun ? 32 : 23;
  const sunColor = morning ? '#fff1cb' : evening ? '#ffd398' : '#fff5d3';

  return <svg className="camp-backdrop-sky" viewBox="0 0 600 1297" preserveAspectRatio="none" aria-hidden="true">
    <defs>
      <linearGradient id={ramp} gradientUnits="userSpaceOnUse" x1="0" y1="0" x2="0" y2={horizon}>
        <stop stopColor={colors[0]}/>
        <stop offset={morning ? '.60' : '.66'} stopColor={colors[1]}/>
        <stop offset="1" stopColor={colors[2]}/>
      </linearGradient>
      <radialGradient id={glow}>
        <stop stopColor={sunColor} stopOpacity=".88"/>
        <stop offset=".4" stopColor={sunColor} stopOpacity=".46"/>
        <stop offset="1" stopColor={sunColor} stopOpacity="0"/>
      </radialGradient>
    </defs>
    <rect width="600" height="1297" fill={`url(#${ramp})`}/>
    {lowSun && weather !== 'rain' &&
      <ellipse cx={sunX} cy={sunY} rx="236" ry={horizon * .41} fill={`url(#${glow})`} opacity={clear ? 1 : .45}/>}
    {clear && (night ? <g fill="#f4e3ae">
      {stars.map(([x,y],i)=><circle key={x} cx={x} cy={y} r={i%3===0?2.5:1.7}/>)}
      <path d="M354 90 C340 109 352 133 377 132 C366 148 339 145 329 128 C318 109 333 91 354 90Z"/>
    </g> : <circle cx={sunX} cy={sunY} r={radius} fill={sunColor}/>)}
    {morning && clear && <g transform={`translate(0 ${sunY})`} fill="#ffead2">
      <path opacity=".56" d="M53 5 Q105 0 144 3 T224 3 Q249 1 283 3 Q245 6 210 7 T140 7 Q102 5 53 5Z"/>
      <path opacity=".38" d="M292 -30 Q327 -35 359 -33 Q393 -30 427 -33 Q403 -26 359 -29 Q328 -31 292 -30Z"/>
    </g>}
    {phase === 'day' && clear && <g transform={`translate(0 ${horizon * .28})`} fill="#eef5ef" opacity=".48">
      <path d="M72 -12 C111 -14 114 -21 139 -23 Q158 -25 175 -23 Q145 -22 132 -17 Q112 -11 72 -12Z"/>
      <path d="M130 -8 Q154 -12 165 -14 Q182 -17 201 -15 Q183 -14 170 -11 Q150 -7 130 -8Z"/>
    </g>}
    {!clear && cloudBanks.map(([x,y,scale],i)=><g key={x} transform={`translate(${x} ${y}) scale(${scale})`}>
      <g className="camp-cloud" style={{animationDelay:(-8*i)+'s',animationDuration:(28+4*i)+'s'}}>
        <path d={cloud} fill="var(--cloud)" stroke="var(--cloud-line)" strokeWidth="1.3"/>
        <path d="M13 34 Q39 31 60 33 Q88 34 111 32 Q142 29 175 35 Q138 35 107 36 Q56 38 13 34Z" fill="var(--cloud-line)" opacity=".25"/>
      </g>
    </g>)}
    {children}
  </svg>;
}

function WaterReflection({id}) {
  return <svg className="camp-water-light" viewBox="0 0 600 1297" preserveAspectRatio="none" aria-hidden="true">
    <g transform={`translate(${sunriseX} ${horizons[id]}) scale(1 ${waterDepth[id] / 52})`} fill="#fff0c6">
      <path opacity=".65" d="M-9 3 Q1 2 11 3 Q7 5 -8 5Z"/>
      <path opacity=".57" d="M-17 11 Q-11 9 -3 10 L14 9 Q17 12 5 12 Q-7 11 -17 12Z"/>
      <path opacity=".47" d="M-13 20 Q-5 18 5 19 Q18 17 24 19 Q20 21 9 21 Q-5 20 -13 22Z"/>
      <path opacity=".38" d="M-23 32 Q-14 29 -4 30 L5 30 Q-4 33 -21 34Z M12 30 Q21 28 29 29 L24 31Z"/>
      <path opacity=".24" d="M-14 43 Q-6 41 4 42 L18 41 Q14 44 4 44Z"/>
    </g>
  </svg>;
}

function Rain() {
  return <svg className="camp-rain" viewBox="0 0 600 1297" preserveAspectRatio="none" aria-hidden="true">
    <g fill="none" stroke="var(--rain)" strokeLinecap="round">
      {rain.map(({x,y,length,delay,duration},i)=><path key={i} d={`M${x} ${y} l${-length*.23} ${length}`} strokeWidth={i%4===0?2.1:1.35}
        style={{animationDelay:delay+'s',animationDuration:duration+'s'}}/>)}
    </g>
  </svg>;
}

export function CampBackdrop({id,label,phase='day',weather='clear',paused=false,animation,stage=0,foreground,skyContent,prepared,plateUrl=backgroundUrl}) {
  const captionId = useId();
  const backdrop = useRef(null);
  // The lake Rive artboard carries its own terrain. All other plates have a separate detail overlay.
  const separateDetails = id !== '01-lake';
  const maskUrl = layer => `url(/camp-svg/backgrounds/${layer}-masks/${id}.svg)`;
  const terrain = prepared ? <PreparedPlate image={prepared.terrain}/> : <img className="camp-terrain" crossOrigin="anonymous" src={plateUrl(id)+(separateDetails?'#terrain':'')}
    alt="" style={{'--sky-mask': maskUrl('sky')}}/>;
  const details = prepared?.details ? <PreparedPlate image={prepared.details}/> : <img className="camp-detail-plate" crossOrigin="anonymous" src={plateUrl('details/' + id)} alt=""/>;
  const still = separateDetails ? details : terrain;
  const groundMask = prepared ? `url("${prepared.groundMask.src}")` : maskUrl('ground');
  return <div ref={backdrop} className="camp-backdrop" style={{'--camp-ground-mask': groundMask}} data-phase={phase} data-weather={weather} data-paused={paused} role={foreground ? 'group' : 'img'} aria-labelledby={captionId}>
    <span hidden id={captionId}>{label}</span>
    <Sky id={id} phase={phase} weather={weather}>{skyContent}</Sky>
    <div key={id} className="camp-backdrop-base">
      {separateDetails && terrain}
      {animation ? <RiveCampObject component={animation} label={animation.label} stage={stage} paused={paused} placeholder={still} errorLayer={backdrop}/> : still}
    </div>
    {phase === 'morning' && weather === 'clear' && <>
      <div className="camp-ground-light" style={{maskImage: 'var(--camp-ground-mask)'}} aria-hidden="true"/>
      {waterDepth[id] && <WaterReflection id={id}/>}
    </>}
    {foreground}
    {weather === 'rain' && <Rain/>}
  </div>;
}
