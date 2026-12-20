import {useId} from 'react';
import {HERO_OPTIONS,normalizeHeroAppearance} from './hero-appearance';
import {HatArtwork} from './HatArtwork';

// Anchors follow the approved 866 × 1816 three-quarter drawing.
const color=(field,id)=>HERO_OPTIONS[field].find(([key])=>key===id)[2];
const gold='#ddb84f';
const ink='#24241b';

// Matching control points keep the silhouette continuous, including at the
// instant when the toe passes in front of the heel.
const mix=(a,b,t)=>a+(b-a)*t;
const number=/-?\d+(?:\.\d+)?/g;
function contour(t,front,side){
  if(t===1)return side;
  const start=front.match(number);
  let i=0;
  return side.replace(number,n=>mix(+start[i++],+n,t).toFixed(2));
}

function Head({skin,hat,t,gaze}){
  const clip=useId();
  const draw=(front,side)=>contour(t,front,side);
  const tilt=-19*t;
  return <g data-layer="head">
    <defs><clipPath id={clip}>
      <path d={draw('M0 210L730 210V650H0Z','M0 342L730 85V650H0Z')}/>
    </clipPath></defs>
    <path fill={gold} d={draw(
      'M98 303Q72 393 146 455Q173 515 234 541Q265 566 262 533Q322 577 364 552Q377 562 391 546L481 546Q555 573 617 490Q649 539 705 373Q752 419 724 311L640 187L400 130Z',
      'M128 332Q104 422 172 481Q203 544 257 557Q272 563 271 539Q298 585 335 563Q376 585 389 553L482 556Q537 552 597 486Q617 515 632 373Q667 390 654 349L624 235L406 130Z')}/>
    <path fill={skin} d={draw(
      'M193 232L531 143Q639 216 613 377Q587 519 451 548Q447 571 451 604L490 610L411 727L330 608L365 589L366 548Q139 508 196 301Z',
      'M357 218L523 155Q632 229 625 397Q625 497 471 543Q450 579 452 604L487 616L449 710L342 596L380 585L397 549Q310 532 276 467Z')}/>
    <g clipPath={hat?'url(#'+clip+')':undefined} fill={gold}>
      <path d={draw(
        'M430 189C415 238 346 316 323 297Q310 290 342 237C315 273 231 321 198 316Q177 306 225 249Q186 286 190 307Q192 313 209 314C210 411 165 482 167 368C147 434 114 433 140 350Q76 454 105 325Q66 391 93 306Q108 282 129 266C56 315 40 282 95 248C165 184 170 116 331 114C233 73 308 21 402 106C356 14 454 53 454 110C512 42 562 84 480 117Q599 126 678 222C766 278 726 304 674 274Q751 420 662 369Q641 480 604 311Q501 321 430 189Z',
        'M498 190C541 263 456 345 441 310Q435 297 447 247C432 307 357 366 327 362Q301 358 349 285Q316 325 319 353Q322 375 364 353C385 484 305 552 306 433C267 504 243 487 267 436Q198 511 218 413Q186 493 151 470Q88 434 151 356C79 365 80 335 125 310C178 274 171 127 337 119C245 94 309 24 441 113C367 15 463 39 470 124C512 46 551 80 487 130Q532 117 596 185C687 240 645 244 588 210Q633 263 612 267Q593 267 561 244Q533 226 498 190Z')}/>
      <path fill="none" d={draw('M157 437Q198 512 254 536','M306 494Q326 544 371 552')}/>
    </g>
    <g fill={ink} stroke="none" transform={`translate(${(gaze-t)*42} 0) rotate(${-16*t} ${mix(406,535,t)} 350)`}>
      <ellipse cx={mix(312,476,t)} cy={mix(351,347,t)} rx={11-t} ry="18"/>
      <ellipse cx={mix(502,595,t)} cy={mix(351,339,t)} rx={11-3*t} ry="17"/>
    </g>
    <path fill="none" d={draw('M354 408Q407 435 460 408','M521 407Q566 413 586 377')}/>
    {hat&&<g data-layer="hat" transform={`rotate(${tilt} 381 261) translate(29 ${-12-26*t}) scale(${5.45-.35*t} 4.2)`}>
      <HatArtwork id={hat}/>
    </g>}
  </g>;
}

function Shoe({style,far,t}){
  const boots=style==='boots';
  const toe=far?1:2*t-1;
  const lift=far?0:Math.sin(Math.PI*t)*23;
  const transform=far
    ? `translate(${mix(593,548,t)} ${mix(1530,1505,t)}) rotate(${-16*t}) scale(${1-.06*t} ${1-.09*t})`
    : `translate(${mix(225,258,t)} ${1530-lift}) rotate(${-lift*.18})`;
  const draw=(left,right)=>contour((toe+1)/2,left,right);
  return <g data-layer="shoe" transform={transform}>
    {style==='sneakers'?<>
      <path fill="#f6efd6" d="M-44 34Q0 46 48 32L43 121H-42Z"/>
      <path fill="#ab6952" d={draw('M-50 95Q-14 116 43 88L55 144Q56 172 55 206Q-156 241 -120 168Z','M-50 95Q-14 116 43 88L69 136Q127 152 123 194Q84 219 -55 206Z')}/>
      <path fill="#f6efd6" d={draw('M-76 140Q-121 151 -122 187L-61 190Q-56 163 -76 140Z','M76 140Q56 163 61 190L122 187Q121 151 76 140Z')}/>
      <path fill="#dfd8bc" d={draw('M-124 181Q-49 199 55 184L55 209Q-58 226 -124 205Z','M-55 184Q49 199 124 181L124 205Q58 226 -55 209Z')}/>
      <path fill="none" stroke="#f6efd6" d={draw('M-51 112L-16 126M-60 131L-28 143M-67 149L-37 160','M16 126L51 112M28 143L60 131M37 160L67 149')}/>
    </>:<>
      <path fill={boots?'#805b41':'#c3c1a0'} d={draw('M-57 33L53 28Q39 96 50 165C65 219 32 231 -90 229Q-161 223 -68 155Q-39 107 -57 33Z','M-57 33L53 28Q38 96 68 155C121 174 141 231 90 229Q-61 231 -50 183Q-39 107 -57 33Z')}/>
      <path fill={boots?'#ae855c':'#c3c1a0'} d="M-31 -21L-33 0Q5 6 39 0L38 -23Q86 -33 69 24Q63 62 -34 47Q-67 42 -66 3Q-68 -16 -31 -21Z"/>
      {boots?<><path fill="none" stroke="#e1bd88" d="M-22 68L26 84L-17 100L33 119"/>
        <path fill="none" d={draw('M-116 204Q-13 215 47 196','M-47 196Q13 215 117 204')}/></>:
        <path fill="none" d={draw('M-48 84Q4 78 48 56M-49 70Q-18 103 42 100M-66 156Q-9 135 42 111','M-48 56Q4 78 48 84M-42 100Q18 103 49 70M-42 111Q9 135 66 156')}/>}
    </>}
  </g>;
}

function Lower({look,skin,t}){
  const shorts=look.bottomStyle==='shorts', cargo=look.bottomStyle==='cargo';
  const pants=color('trousers',look.trousers);
  const low=look.shoes==='sneakers';
  const draw=(front,side)=>contour(t,front,side);
  return <g data-layer="bottom" fill={shorts?skin:pants}>
    {shorts?<g>
      <path d={low?draw('M442 1060L552 1042Q604 1330 630 1590L558 1590Q510 1246 442 1060Z','M321 1060L470 1042Q522 1330 597 1552L523 1572Q391 1246 321 1060Z'):'M321 1060L470 1042Q518 1338 583 1501L515 1521Q391 1246 321 1060Z'}/>
      <path d={low?draw('M267 1074L335 1109Q275 1335 260 1590L186 1590Q215 1301 267 1074Z','M261 1074L355 1109Q303 1335 296 1590L220 1590Q227 1301 261 1074Z'):'M261 1074L355 1109Q303 1335 296 1533L224 1531Q227 1301 261 1074Z'}/>
    </g>:<path d={draw('M247 978Q226 1061 264 1100Q211 1335 190 1531L260 1531Q282 1346 330 1124L490 1124Q537 1335 558 1531L628 1531Q603 1338 558 1100Q589 1065 569 978Z','M240 977Q216 1062 259 1098Q227 1301 224 1531L296 1533Q303 1335 353 1124L399 1125Q431 1234 515 1521L583 1501Q518 1338 473 1089Q510 1065 502 985Z')}/>}
    <Shoe far style={look.shoes} t={t}/>
    {shorts?<g fill={pants} transform={`translate(${-16*(1-t)} 0) scale(${1+.15*(1-t)} 1)`}>
      <path d="M239 980L502 987L492 1086L525 1201Q473 1230 402 1226L363 1129L340 1233Q277 1240 222 1218L251 1094Q221 1054 239 980Z"/>
      <path fill="none" d="M227 1200Q276 1220 343 1215M397 1208Q478 1212 519 1185"/>
    </g>:<g fill={pants}>
      <path fill="none" d={draw('M330 1124Q414 1131 490 1124','M350 1124Q419 1131 436 1117')}/>
      {cargo&&<g transform="rotate(7 288 1210)">
        <rect x="220" y="1151" width="108" height="118" rx="13"/>
        <path d="M217 1150H331V1183L274 1204L217 1183Z"/><circle cx="274" cy="1180" r="5" fill="#d7c69d"/>
      </g>}
    </g>}
    <Shoe style={look.shoes} t={t}/>
  </g>;
}

function Upper({look,skin,t}){
  const draw=(front,side)=>contour(t,front,side);
  const vest=look.topStyle==='vest', wool=look.topStyle==='sweater';
  const fabric=color('shirt',look.shirt);
  const sleeve=vest?color('shirt','cream'):fabric;
  return <g data-layer="top" fill={sleeve}>
    <path d={draw('M455 610Q663 638 768 774Q817 862 646 953L607 888Q748 813 662 779Q600 728 474 708Z','M472 615Q633 680 680 781Q712 849 583 956L540 902Q646 806 600 778Q553 731 488 714Z')}/>
    <g transform={`translate(${63*(1-t)} 0)`}>
    <path fill={skin} d="M542 899Q578 899 586 936Q577 973 529 973L524 911Z"/>
    <path fill="none" d="M534 944L550 936M534 958L548 951"/>
    </g>
    <path d={draw('M341 604Q369 625 389 627L410 709L430 627Q461 625 474 608L560 645Q540 728 593 900Q610 950 584 981Q575 1027 502 1017Q416 1051 330 1016Q275 1037 242 998Q200 980 238 899L268 704L190 666Q272 617 341 604Z','M351 595Q382 625 428 641L448 705L461 641Q476 628 478 613L514 630Q489 654 535 895Q538 937 510 970Q537 1027 455 1029Q396 1048 347 1017Q287 1046 240 1007Q161 993 248 899L291 707L216 676Q267 625 351 595Z')}/>
    <path fill="none" d={draw('M241 998L227 981M330 1016L302 996M502 1017L529 993','M238 1006L223 983M348 1017L330 1001M454 1029L478 1003')}/>
    {vest&&<g fill={fabric}>
      <path d={draw('M340 603L410 747L410 977Q336 1000 224 967Q280 775 221 652Q288 618 340 603ZM474 609L410 744L412 979L598 968Q552 830 560 714L593 649Z','M346 596L449 747L467 977Q336 1000 224 967Q288 775 252 661Q301 619 346 596ZM480 613L448 744L468 979L544 955Q544 830 499 714L518 630Z')}/>
      <path fill="none" d={draw('M304 618L307 700L349 696L330 720L404 752M290 810L383 810L383 902L290 902ZM290 835L383 835','M308 617L313 698L363 696L337 724L442 752M330 809L430 814L419 904L319 899ZM327 831L425 838')}/>
      <circle cx={mix(395,443,t)} cy="790" r="8" fill="#dfba6e"/><circle cx={mix(395,451,t)} cy="919" r="8" fill="#dfba6e"/>
    </g>}
    {wool&&<>
      <path fill={fabric} stroke="none" d="M355 622L404 740L460 726L485 620Z"/>
      <path d={draw('M343 579Q409 597 476 579L479 641Q409 668 343 641ZM220 961Q404 1018 595 961L590 1021Q409 1075 227 1021Z','M352 574Q413 607 478 592L491 643Q452 682 346 620ZM207 968Q333 1018 517 969L524 1020Q388 1072 213 1018Z')}/>
      <path fill="none" stroke="#965a4b" strokeWidth="4" d="M341 765l22 14 21 -15 22 14 21 -15 22 14 21 -15 22 14M343 795l22 14 21 -15 22 14 21 -15 22 14 21 -15 22 14"/>
      <path fill="none" strokeWidth="4" d="M371 596L370 627M397 602L394 640M425 609L425 649M457 608L460 644M260 996L264 1028M304 1004L306 1036M350 1007V1038M393 1006V1040M437 1001L440 1032M481 994L489 1021"/>
    </>}
    <g transform={`translate(${-33*(1-t)} ${26*(1-t)})`}>
    <path fill={skin} d="M205 890Q223 944 285 952Q317 953 312 926Q333 913 308 881Q306 850 247 856Z"/>
    <path fill="none" d="M309 881L290 874M312 926L298 912"/>
    </g>
    <path d={draw('M327 608C162 651 4 743 55 839Q85 904 177 937Q180 899 211 867L147 817Q122 776 279 698','M339 602C239 648 69 741 140 839Q169 884 207 905Q253 899 260 855L218 797Q214 781 330 671')}/>
    <path fill="none" d={draw('M152 821L136 806','M219 801L211 764')}/>
    {wool&&<path d={draw('M138 918Q144 862 179 839L214 865Q184 900 177 938Z M639 868Q668 881 679 934L645 955Q635 910 605 888Z','M173 880Q218 873 234 825L262 855Q253 900 207 908Z M566 879Q602 890 610 930L584 956Q581 921 540 902Z')}/>}
  </g>;
}

// The journey presets use the same appearance fields as CustomChewy.
function ease(t,start,end){
  const p=Math.max(0,Math.min(1,(t-start)/(end-start)));
  return p*p*(3-2*p);
}

export function QuarterChewy({appearance,headwearId,progress=1}){
  const look=normalizeHeroAppearance(appearance);
  const skin=color('skin',look.skin);
  const gaze=ease(progress,0,.42);
  const head=ease(progress,.06,.73);
  const shoulders=ease(progress,.15,.9);
  const feet=ease(progress,.28,.98);
  const bend=Math.sin(Math.PI*progress)**2;
  return <svg role="img" aria-label="Чуви" viewBox="0 0 866 1816" overflow="visible"
    stroke={ink} strokeWidth="7" strokeLinecap="round" strokeLinejoin="round">
    <Lower look={look} skin={skin} t={feet}/>
    <g transform={`translate(${22*bend} ${32*bend})`}>
      <Head skin={skin} hat={headwearId} t={head} gaze={gaze}/>
      <Upper look={look} skin={skin} t={shoulders}/>
    </g>
  </svg>;
}
