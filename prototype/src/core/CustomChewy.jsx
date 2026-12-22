import {ExpressiveHead} from './ChewyFace.jsx';
import { useId } from 'react';
import masterSvg from '../../../content-pipeline/art-review/camp-svg-v1/chewy/chewy.svg?raw';
import { HatArtwork } from './HatArtwork.jsx';
import { BunnySlipper, CargoTrousers, FrogRaincoat, FrogWellie, LavaHighTop, LavaJacket, LavaJoggers } from './ChewyOutfits.jsx';
import { MirrorEyewear } from './MirrorEyewear.jsx';
import { HERO_OPTIONS, normalizeHeroAppearance } from './hero-appearance.js';
import './custom-chewy.css';
import {legContour} from './camp-stride';

const ink = '#24241b';
const gold = '#ddb84f';
const linen = '#efeacf';
let masterPaths;

// Read the rest pose from the layered camp master. The alternate outfits share
// its face, hands, sleeves and anchors even when the original drawing changes.
function MasterPath({ layer, ...paint }) {
  if (!masterPaths) {
    const doc = new DOMParser().parseFromString(masterSvg, 'image/svg+xml');
    masterPaths = new Map(Array.from(doc.querySelectorAll('g[id] > path'), path => {
      const group = path.parentElement;
      return [group.id, {
        d: path.getAttribute('d'), transform: group.getAttribute('transform') ?? undefined,
        fill: path.getAttribute('fill'), stroke: path.getAttribute('stroke'),
        strokeWidth: path.getAttribute('stroke-width'),
      }];
    }));
  }
  const path = masterPaths.get(layer);
  return <path {...path} {...paint} />;
}

function Hair({ style, back }) {
  if (style === 'short') return <MasterPath layer={back ? 'back-hair' : 'front-golden-hair'} />;
  if (style === 'bob') return back
    ? <path fill={gold} d="M103 157Q101 83 193 69Q297 37 374 91Q424 122 426 208Q425 285 439 348Q417 370 374 360Q339 380 290 364Q241 385 195 364Q149 377 91 351Q106 285 98 242Z" />
    : <g fill={gold}>
      <path d="M87 267Q75 196 96 144Q124 69 208 65Q269 44 319 65Q381 71 408 124Q426 157 422 218L418 281Q419 312 424 337Q393 332 374 310Q356 273 357 206Q326 186 301 140Q248 181 156 191Q143 243 141 286Q140 314 120 334Q95 321 87 267Z" />
      <path fill="none" stroke="#a48438" strokeWidth="2.8" d="M301 140Q292 122 286 108M159 185Q209 158 230 130M113 218Q102 270 116 301M383 211Q378 252 386 281" />
    </g>;
  return back
    ? <path fill={gold} d="M93 186Q86 119 170 91Q250 49 355 91Q430 125 426 198Q458 235 425 267Q443 311 400 323Q385 360 350 340Q319 365 285 346Q245 371 210 344Q177 363 151 337Q110 346 101 309Q73 297 88 264Q61 224 93 186Z" />
    : <g fill={gold}>
      <path d="M108 268Q75 281 82 248Q51 256 63 222Q42 206 65 180Q52 149 82 137Q71 105 106 100Q103 67 143 70Q150 42 186 53Q214 25 244 45Q276 22 302 50Q342 32 359 63Q395 56 402 91Q435 92 429 124Q461 138 443 167Q472 192 446 214Q452 244 427 245Q431 274 402 269Q391 294 374 275Q352 259 359 226Q341 213 352 187Q318 191 307 161Q282 177 265 153Q246 187 220 176Q196 204 167 187Q152 213 132 206Q142 232 120 242Q132 267 108 268Z" />
      <path fill="none" stroke="#a48438" strokeWidth="3" d="M101 143Q102 125 121 124M159 95Q171 74 190 85M218 129Q236 134 241 115M302 77Q324 72 332 91M356 135Q375 131 383 146M91 214Q84 200 98 192" />
    </g>;
}

function FaceDetails({ freckles, moustache, darkSkin }) {
  return <>
    {freckles && <g fill={darkSkin ? '#e2ad7c' : '#a16544'} stroke="none">
      <circle cx="167" cy="246" r="3.5"/><circle cx="178" cy="239" r="3"/><circle cx="188" cy="250" r="4"/>
      <circle cx="175" cy="258" r="2.7"/><circle cx="200" cy="244" r="2.4"/>
      <circle cx="310" cy="246" r="3"/><circle cx="322" cy="239" r="3.5"/><circle cx="334" cy="249" r="4"/>
      <circle cx="318" cy="257" r="2.8"/><circle cx="344" cy="241" r="2.3"/>
    </g>}
    {moustache && <path fill="#b38a48" stroke="#523e2d" strokeWidth="2.8"
      d="M254 238Q247 228 237 234Q222 244 210 232Q210 247 225 250Q241 254 254 244Q266 252 279 247Q294 242 296 229Q283 241 270 233Q260 228 254 238Z" />}
  </>;
}

function SweaterCollar({ fabric }) {
  return <g>
    <path fill={fabric} stroke="none" d="M212 373Q257 393 304 372L312 397L279 452H238L205 396Z" />
    <path fill={fabric} d="M215 373Q258 388 303 372L303 385Q258 404 216 387Z" />
    <path fill="none" strokeWidth="2" d="M225 379L225 387M237 382L237 391M250 384V393M264 384V393M277 382V391M290 379V387" />
  </g>;
}

function Head({ look, skin, fabric, headwearId, expression, animated, gesture }) {
  const clipId = useId();
  const clip = headwearId ? `url(#${clipId})` : undefined;
  const drawing=features=><g className="chewy-head">
    {headwearId && <defs><clipPath id={clipId}>
      <path d="M12 155Q76 164 118 132Q255 74 392 132Q437 160 500 159V394H12Z" />
    </clipPath></defs>}
    <g clipPath={clip}><Hair style={look.hair} back /></g>
    <MasterPath layer="face-and-neck" fill={skin} />
    {look.topStyle === 'sweater' && <SweaterCollar fabric={fabric} />}
    <g clipPath={clip}><g className="chewy-fringe"><Hair style={look.hair} /></g></g>
    <g className="chewy-gaze">
    {features??<>
    <g fill={look.skin === 'deep' ? '#16110c' : '#20241b'} stroke="none" className="custom-chewy-eyes">
      <ellipse cx="196" cy="218" rx="6.5" ry="11.5" /><ellipse cx="310" cy="218" rx="6.5" ry="11.5" />
    </g>
    <MasterPath layer="easy-smile" stroke={look.skin === 'deep' ? '#16110c' : ink} />
    </>}
    <FaceDetails freckles={look.freckles} moustache={look.moustache} darkSkin={['deep', 'brown'].includes(look.skin)} />
    <MirrorEyewear style={look.eyewear} />
    </g>
    {headwearId && <g transform={headwearId === 'hat-cap' ? 'translate(7 4) scale(3.29 2.42)' : 'translate(25 -2) scale(3.24 2.42)'}>
      <HatArtwork id={headwearId} />
    </g>}
  </g>;
  if(!expression)return drawing(null);
  return <ExpressiveHead frame={gesture} name={expression} animated={animated} ink={look.skin==='deep'?'#16110c':ink}
    moustache={look.moustache}>{drawing}</ExpressiveHead>;
}

const fittedTorso = 'M217 373Q251 368 303 372Q330 377 347 392Q354 407 350 423C342 452 319 476 330 506Q346 546 382 587Q350 612 317 605Q263 624 205 607Q163 616 139 590Q168 553 186 506Q201 478 178 446L174 423Q168 403 183 389Q199 375 217 373Z';
const fittedHem = 'M174 423L178 446Q201 478 186 506Q168 553 139 590Q163 616 205 607Q263 624 317 605Q350 612 382 587Q346 546 330 506C319 476 342 452 350 423';

function Sweater({ fitted, fabric, customArms }) {
  return <g>
    <path fill={fabric} d={fitted
      ? 'M144 583Q260 608 377 580L383 593Q276 632 138 598Z'
      : 'M150 581Q256 604 373 580L374 606Q263 637 149 607Z'} />
    <g fill="none" stroke="#716755" strokeWidth="2.5">
      {Array.from({ length: 15 }, (_, i) => {
        const x = 160 + i * 14, hem = (fitted ? 588 : 591) + 11 * Math.sin((i + .5) * Math.PI / 15);
        return <path key={x} d={`M${x} ${hem}v${fitted ? 9 : 15}`} />;
      })}
    </g>
    {!customArms && <><path fill={fabric} d="M98 517Q112 528 129 535L113 568Q89 558 81 549Z M394 535Q409 530 426 517L442 546Q428 559 410 569Z" />
    <g fill="none" strokeWidth="2.2" stroke="#716755">
      <path d="M101 526L90 548M109 530L98 553M117 534L106 558M403 537L414 557M411 531L424 552M421 526L433 546" />
    </g></>}
    <g fill="none" strokeWidth="2.2" stroke="#716755">
      <path d="M202 464l12 9 12-9 13 9 13-9 13 9 13-9 13 9 13-9 13 9M202 478l12 9 12-9 13 9 13-9 13 9 13-9 13 9 13-9 13 9" />
    </g>
  </g>;
}

function Vest({ fitted, fabric }) {
  return <g>
    <path fill={fabric} d={fitted
      ? 'M211 374Q225 410 249 445L248 587L227 606Q168 612 141 590Q168 550 186 506Q197 483 184 459Q203 430 180 399Q192 380 211 374Z M308 374Q295 411 266 445L267 587L288 606Q350 613 380 587Q345 536 330 506Q322 482 338 456Q319 430 343 395Q329 382 308 374Z'
      : 'M211 374Q225 410 249 445L248 589L227 609Q177 621 150 600L164 508Q173 478 173 455Q200 425 180 399Q192 380 211 374Z M308 374Q295 411 266 445L267 589L288 609Q345 621 371 600L359 513Q348 476 349 455Q319 425 343 395Q329 382 308 374Z'} />
    <path fill="none" stroke="#8b734f" strokeWidth="3" d="M212 385Q226 420 241 447V583M305 385Q289 421 274 448V584" />
    <path fill="#a49063" d="M178 514L226 520L222 531L175 525Z M289 520L339 513L342 524L291 531Z" />
    <g fill="#c49d5a" strokeWidth="2"><circle cx="279" cy="462" r="4"/><circle cx="279" cy="486" r="4"/></g>
  </g>;
}

function UpperBody({ look, fabric, skin, customArms, stick }) {
  const fitted = look.base === 'girl';
  const underlayer = look.topStyle === 'vest' ? linen : fabric;
  return <g transform={fitted ? 'translate(19.5 0) scale(.925 1)' : undefined}>
    {!customArms && <><MasterPath layer="left-sleeve" fill={underlayer} />
    <MasterPath layer="right-sleeve" fill={underlayer} /></>}
    {look.topStyle === 'frog' ? <FrogRaincoat fitted={fitted} fabric={fabric} customArms={customArms} /> : fitted ? <><path d={fittedTorso} fill={underlayer} stroke="none" />
      <path d={fittedHem} fill="none" />
      {look.topStyle === 'shirt' && <path fill="none" strokeWidth="2.7"
        d="M189 577Q207 554 213 527M329 575Q312 554 307 529" />}</> : <>
      <MasterPath layer="linen-shirt" fill={underlayer} />
      <MasterPath layer="shirt-side-and-hem" />
      {look.topStyle === 'shirt' && <><MasterPath layer="shirt-hem-left" /><MasterPath layer="shirt-hem-right" /></>}
    </>}
    {look.topStyle === 'sweater' && <Sweater fitted={fitted} fabric={fabric} customArms={customArms} />}
    {look.topStyle === 'vest' && <Vest fitted={fitted} fabric={fabric} />}
    {look.topStyle === 'lava' && <LavaJacket fitted={fitted} fabric={fabric} customArms={customArms} />}
    {customArms && customArms({skin,fabric:underlayer})}
    {/* Existing hero-actions rig, at the same hand socket as export_mirror_art. */}
    {stick && !customArms && <g transform="translate(382 552) rotate(-20.626)" fill="none">
      <path d="M0 0Q2 100 -5 231" stroke="#79583b" strokeWidth="5" />
      <path d="M-19 202Q-17 195 -7 196L8 199Q16 201 14 211L9 233Q7 240 -3 238L-20 234Q-27 232 -24 223Z" fill="#f4e2bb" strokeWidth="2.7" />
      <path d="M-21 231Q-5 233 8 229" stroke="#c49a61" strokeWidth="2.7" />
    </g>}
    {skin && !customArms && ['left', 'right'].map(side => <g key={side}>
      <MasterPath layer={side + '-hand'} fill={skin} />
      <MasterPath layer={side + '-fingers'} /><MasterPath layer={side + '-knuckles'} />
    </g>)}
  </g>;
}

function LowerBody({ look, color, skin }) {
  const lowShoe = look.shoes === 'sneakers' || look.shoes === 'slippers';
  if (look.bottomStyle === 'cargo') return <CargoTrousers color={color} lowShoe={lowShoe} />;
  if (look.bottomStyle === 'lava') return <LavaJoggers color={color} lowShoe={lowShoe} />;
  if (look.bottomStyle === 'shorts') return <>
    {skin && <path fill={skin} d="M169 692L211 699Q192 825 170 963L127 968Q144 821 169 692Z M299 699L342 694Q371 815 391 965L346 962Q317 823 299 699Z" />}
    <path fill={color} d="M165 584Q253 604 355 583Q371 618 355 653L360 732Q331 747 297 741L282 684Q258 691 228 684L214 742Q183 746 151 733L168 652Q157 624 165 584Z" />
    <path fill="none" strokeWidth="2.8" d="M155 723Q184 736 215 730M295 730Q328 738 357 723M254 626L253 655Q258 663 268 662" />
  </>;
  if (lowShoe) return <path fill={color}
    d="M163 582Q259 609 357 582Q365 630 344 658L393 965Q371 975 340 967L296 687Q259 693 210 687L169 967Q140 976 117 965L174 657Q155 631 163 582Z" />;
  return <MasterPath layer="blue-trousers" fill={color} />;
}

function Sneakers() {
  return <g>
    <path fill="#ede9cf" d="M126 943Q147 954 174 941L171 976L124 986Z" />
    <path fill="none" stroke="#939786" strokeWidth="2.8" d="M127 951Q148 962 173 949" />
    <path fill="#ab6952" d="M121 963Q133 962 143 971Q158 978 174 955Q185 958 183 975L180 996Q138 1016 89 1017Q72 1016 72 1006Q74 993 99 983Z" />
    <path fill="#f1e5c6" d="M99 983Q124 982 130 999L82 1010L73 1006Q75 995 99 983Z" />
    <path fill="#dfd8bc" d="M72 1003Q83 1011 121 1000Q160 991 182 982L181 995Q134 1016 90 1020Q70 1020 72 1003Z" />
    <path fill="none" stroke="#f3e5c8" strokeWidth="4.5" d="M112 982l13 5M120 977l13 6M129 973l13 5" />
  </g>;
}

function Footwear({ shoes }) {
  const Shoe = { sneakers: Sneakers, lava: LavaHighTop, frog: FrogWellie, slippers: BunnySlipper }[shoes];
  if (Shoe) return <><Shoe /><g transform="translate(519 0) scale(-1 1)"><Shoe /></g></>;
  return <>
    {['left', 'right'].map(side => <g key={side}>
      <MasterPath layer={side + '-boot'} fill={shoes === 'boots' ? '#805b41' : '#c3c1a0'} />
      {shoes === 'wraps' && <><MasterPath layer={side + '-cuff'} />
        <MasterPath layer={side + '-wrap-upper'} /><MasterPath layer={side + '-wrap-lower'} /></>}
    </g>)}
    {shoes === 'boots' && <g>
      <path fill="#a68056" d="M112 900Q147 915 193 900L183 925Q151 935 122 924Z M321 901Q362 918 407 900L399 924Q367 935 330 925Z" />
      <path fill="none" stroke="#d7b785" strokeWidth="4" d="M141 936l23 9-26 5 24 8M355 943l22-9-1 13-22 9" />
      <path fill="none" strokeWidth="4" d="M75 1004Q117 1008 178 980M339 982Q388 1008 441 1006" />
    </g>}
  </>;
}

function colorOf(field, id) {
  return HERO_OPTIONS[field].find(([key]) => key === id)[2];
}

// A tile uses its own viewport inside the available button area. This keeps
// neighbouring artwork outside a tight crop (one shoe or a patch of freckles).
function ItemArt({ bounds, children }) {
  const [x, y, width, height] = bounds;
  const viewBox = bounds.join(' ');
  return <svg className="hero-mirror-item-art" aria-hidden="true" focusable="false"
    viewBox={viewBox} width="100%" height="100%">
    <svg x={x} y={y} width={width} height={height} viewBox={viewBox} overflow="hidden">
      <g stroke={ink} strokeWidth="3.8" strokeLinecap="round" strokeLinejoin="round">{children}</g>
    </svg>
  </svg>;
}

function TopItem({ look }) {
  const neckline = useId();
  const fabric = colorOf('shirt', look.shirt);
  const height = look.topStyle === 'frog' ? 325 : 294;
  return <ItemArt bounds={[18, 350, 473, height]}>
    <defs><mask id={neckline} maskUnits="userSpaceOnUse" x="18" y="350" width="473" height={height}>
      <rect x="18" y="350" width="473" height={height} fill="white" stroke="none" />
      <MasterPath layer="face-and-neck" fill="black" stroke="none" />
    </mask></defs>
    <g mask={`url(#${neckline})`}><UpperBody look={look} fabric={fabric} /></g>
    {look.topStyle === 'sweater' ? <SweaterCollar fabric={fabric} /> :
      <path fill="none" d="M217 373Q220 389 243 395L257 441Q264 421 271 394Q298 389 303 373" />}
  </ItemArt>;
}

export function MirrorItemArt({ field, option, appearance }) {
  const look = normalizeHeroAppearance(appearance);
  switch (field) {
    case 'base': {
      const skin = colorOf('skin', look.skin);
      return <ItemArt bounds={[124, 327, 271, 344]}>
        <path fill="#b69b6f" d="M252 609H265V645Q278 646 285 651V657H230V651Q237 646 252 645Z" />
        <path fill={skin} d="M235 346Q258 337 283 346L284 371Q297 370 309 376L295 404H222L209 376Q224 369 235 371Z" />
        {option === 'girl' ? <path d={fittedTorso} fill={skin} /> :
          <MasterPath layer="linen-shirt" fill={skin} stroke={ink} />}
        <ellipse cx="259" cy="345" rx="24" ry="5" fill="#b69b6f" />
        <path d="M259 381V612" fill="none" strokeOpacity=".4" strokeWidth="2.6" strokeDasharray="7 8" />
        <path d={option === 'girl' ? 'M188 493Q258 506 330 493' : 'M166 506Q257 517 356 506'}
          fill="none" strokeOpacity=".45" strokeWidth="2.6" />
      </ItemArt>;
    }
    case 'hair':
      return <ItemArt bounds={[35, 19, 436, 339]}><Hair style={option} /></ItemArt>;
    case 'eyewear':
      if (option === 'none') return <ItemArt bounds={[0, 0, 100, 80]}>
        <g fill="none" stroke="#898674" strokeWidth="3.2">
          <circle cx="50" cy="40" r="22" /><path d="M34 56L66 24" />
        </g>
      </ItemArt>;
      return <ItemArt bounds={option === 'monocle' ? [269, 177, 114, 110]
        : option === 'loupe' ? [136, 164, 108, 84] : [132, 169, 241, 90]}>
        <MirrorEyewear style={option} />
      </ItemArt>;
    case 'headwear':
      return <ItemArt bounds={[-4, -4, 152, 96]}>
        {option ? <HatArtwork id={option} /> : <g fill="none" stroke="#898674" strokeWidth="3.6">
          <circle cx="72" cy="44" r="25" /><path d="M54 62L90 26" />
        </g>}
      </ItemArt>;
    case 'face':
      return <ItemArt bounds={option === 'freckles' ? [157, 230, 55, 37] : [199, 215, 109, 53]}>
        <FaceDetails freckles={option === 'freckles'} moustache={option === 'moustache'}
          darkSkin={['deep', 'brown'].includes(look.skin)} />
      </ItemArt>;
    case 'topStyle':
      return <TopItem look={{ ...look, topStyle: option }} />;
    case 'bottomStyle':
      return <ItemArt bounds={option === 'shorts' ? [134, 563, 251, 205] : [99, 545, 319, 448]}>
        <LowerBody look={{ ...look, bottomStyle: option }} color={colorOf('trousers', look.trousers)} />
        {option === 'trousers' && <path fill="none" strokeWidth="2.8"
          d={['sneakers', 'slippers'].includes(look.shoes) ? 'M167 595Q259 620 354 595M257 606V628' : 'M165 593Q261 600 353 593M257 597V620'} />}
      </ItemArt>;
    case 'shoes': {
      const bounds = { sneakers: [58, 929, 142, 102], slippers: [43, 902, 176, 132],
        frog: [42, 849, 166, 186], lava: [52, 871, 150, 165] };
      return <ItemArt bounds={bounds[option] ?? [57, 869, 155, 164]}>
        <Footwear shoes={option} />
      </ItemArt>;
    }
    default:
      return null;
  }
}

export function CustomChewy({ stick, gesture, stride, happy=false, expression, customArms, appearance, headwearId = null, className = '', animated = false, ...svgProps }) {
  const look = normalizeHeroAppearance(appearance);
  const skin = colorOf('skin', look.skin);
  const fabric = colorOf('shirt', look.shirt);
  const id=useId();
  const pants=colorOf('trousers',look.trousers);
  const cut=look.bottomStyle;
  const hem=cut==='shorts'?747:690;
  const base=<LowerBody look={look} color={pants} skin={skin}/>;
  const shoes=<Footwear shoes={look.shoes}/>;
  const legs=stride?<g data-stride="step">
    <clipPath id={id+'hip'}><rect width="506" height={hem}/></clipPath>
    {stride.legs.map((leg,i)=><path key={i} d={legContour(leg,i,cut)} fill={cut==='shorts'?skin:pants}/>)}
    <g clipPath={'url(#'+id+'hip)'}>{base}</g>
    {stride.legs.map((leg,i)=><g key={i} style={{transform:leg.boot,transformOrigin:(i?361:150)+'px 925px'}}>
      <clipPath id={id+i}><rect x={i*253} width="253" height="1060"/></clipPath>
      <g clipPath={'url(#'+id+i+')'}>{shoes}</g>
    </g>)}
  </g>:<>{base}{shoes}</>;
  return <svg viewBox="0 0 506 1060" preserveAspectRatio="xMidYMax meet" role="img" aria-label="Чуви"
    className={'custom-chewy ' + className} data-animated={animated || undefined} {...svgProps}>
    <g stroke={ink} strokeWidth="3.8" strokeLinecap="round" strokeLinejoin="round">
      {legs}
      <g transform={stride?`translate(${stride.facing*9-1} ${-6.5-stride.rise*stride.turn*12})`:"translate(-1 -6.5)"}><g className="custom-chewy-breath">
        <g transform={gesture && `rotate(${gesture.tilt} 258 600)`}>
        <g className="chewy-shoulders" transform={gesture && `translate(0 600) scale(1 ${1+gesture.lift/210}) translate(0 -600)`}><UpperBody look={look} fabric={fabric} skin={skin} customArms={customArms} stick={stick} /></g>
        <g transform={gesture && `translate(0 ${-gesture.lift})`}>
          <Head gesture={gesture} look={look} skin={skin} fabric={fabric} headwearId={headwearId} expression={expression??(happy?"happy":undefined)} animated={animated} />
        </g></g>
      </g></g>
    </g>
  </svg>;
}
