// All poses keep a common viewBox. Reuse the approved studies verbatim at full progress.
import {readFileSync} from 'node:fs';
const study = id => readFileSync(new URL('art-review/in-progress/style-four/'+id+'.svg',import.meta.url),'utf8');
const part = (svg,id) => svg.match(new RegExp('<g id="'+id+'"[^]*?</g>'))[0];
const insert = (svg,body) => svg.replace('</svg>',body+'</svg>');
const pine='#647655',wood='#976b49',bark='#76523c',cut='#c7915a',iron='#55574b',gold='#ddb84f',cream='#efeacf',green='#77864c';
const path=(d,fill='none',w=2.7)=>`<path d="${d}" fill="${fill}" stroke-width="${w}"/>`;
const line=d=>path(d,'none',1.85);
const group=(id,body,t='')=>`<g id="${id}" transform="${t}">\n${body}</g>\n`;
const oval=(x,y,a,b,c)=>`<ellipse cx="${x}" cy="${y}" rx="${a}" ry="${b}" fill="${c}"/>`;
const art=(box,body)=>`<svg xmlns="http://www.w3.org/2000/svg" width="${box.split(' ')[2]}" height="${box.split(' ')[3]}" viewBox="${box}" stroke="#24241b" stroke-width="2.6" stroke-linejoin="round" stroke-linecap="round">\n${body}</svg>\n`;
const kettle=study('kettle-fire');
const flame=part(kettle,'flame');
const embers=group('coals',path('M143 328Q176 309 186 293M219 316L245 322','none',4).replace('<path','<path stroke="#ec8832"'));
function potFire(s){
  if(s===2) return kettle;
  return kettle.replace(part(kettle,'steam'),'').replace(flame,s?group('kindling',flame,'translate(93 149) scale(.54 .51)'):embers);
}
function hut(s){
  const full=study('branch-hut');
  if(s===2)return full;
  const frame=path('M28 280Q66 204 119 112L128 118L40 284ZM119 108L209 278L198 280L111 114ZM83 290L164 113L174 116L94 294ZM167 120L175 114L256 274L244 276ZM143 301L219 111L229 115L154 304ZM214 116L224 114L301 268L290 269Z',wood)+
    path('M242 225Q286 222 344 230L345 238L239 234ZM43 240Q139 249 246 254L245 264L41 249Z',cut)+line('M78 195L94 162M162 276L181 230M268 213L282 242M98 249L126 251');
  return full.replace(part(full,'inside'),group('ribs',frame)).replace(/<g id="tile-\d-(\d)"[^]*?<\/g>/g,(all,i)=>s&&i<3?all:'');
}
function tomatoes(s){
  const full=study('tomato-bed');
  if(s===2)return full;
  if(!s) {
    const shoots=[124,309].map((x,i)=>group('shoot-'+i,
      path('M-2 0Q-2 -24 2 -31C-8 -48 -33 -59 -39 -54C-43 -36 -19 -28 -3 -30Q12 -70 31 -65Q44 -47 5 -29L4 0Z',i?'#9baa70':green)+line('M-25 -47L-2 -31M3 -30L21 -52'), 'translate('+x+' 362) scale('+(i?1.12:.9)+')')).join('');
    return art('10 32 378 358',part(full,'earth')+part(full,'stake')+shoots);
  }
  return full.replace(/(<g id="fruit-\d"[^>]*>)[^]*?<\/g>/g,(_,start)=>start+
    path('M0 -24Q8 -29 11 -10Q34 -15 25 -4L13 4Q31 29 10 20L2 12Q-19 36 -16 15L-11 5Q-40 0 -24 -12L-9 -10Z','#ffcf5c')+oval(0,0,6,6,'#df8c42')+'</g>');
}
function paper(s){
  const color=['#bcb69c','#dfae72','#ffcf5c'][s];
  return art('0 0 250 338',
    group('stand',path('M115 304Q144 298 208 300L220 316L219 326Q151 330 112 327L110 316Z',wood)+line('M111 316Q166 318 219 315')+
    path('M168 309Q174 170 170 101Q168 54 145 46L32 31Q23 29 31 11Q74 23 153 29L148 14Q149 9 157 12L179 60L187 43Q193 39 194 48L185 81L184 308Q177 313 168 309Z',wood)+
    path('M31 11Q42 12 34 31Q23 32 31 11Z',cut)+line('M44 25L71 28M175 252L177 169M174 72L166 52M158 38L143 37'))+
    group('shade',path('M52 69L64 32L82 33L95 72')+
    path('M52 80L55 63Q72 60 94 66L97 84ZM51 152L94 152L89 168Q69 171 56 166Z',bark)+
    path('M55 72C12 84 9 148 58 160Q72 165 91 159C136 149 137 84 93 73Q76 69 55 72Z',color)+
    path('M54 75Q20 111 58 159M92 75Q122 120 88 160M73 75Q67 121 73 157','none',1.65)+
    path('M30 90Q61 95 115 90L118 96Q69 101 27 96ZM21 115Q67 120 123 114L123 121Q65 127 21 121ZM29 141Q73 148 116 140L112 147Q71 154 34 148Z',cut,2)));
}
function fuelBed(s,type){
  const lit=s===2;
  const charcoal=s?'#76523c':'#554536';
  if(type==='tripod'){
    const ends=[[134,409,-17],[161,421,-4],[184,415,12],[217,422,-8],[248,412,17],[272,402,31]];
    return group('bundle',path('M117 399L138 376Q201 350 266 376L288 397L278 422Q206 445 119 416Z',charcoal)+
      ends.map(([x,y,a],i)=>group('log-'+i,path('M-14 2L-10 -24Q1 -35 15 -24L16 1Z',charcoal)+
        path('M-14 1Q-13 -14 1 -14Q18 -12 16 3Q15 18 -4 15Q-13 14 -14 1Z',i%2?bark:wood)+line('M-6 8L-4 -1L3 -6M4 9L10 4'),'translate('+x+' '+y+') rotate('+a+')')).join(''))+
      (s?group('tongues',flame,lit?'translate(10 34) scale(.92 1.14)':'translate(90 175) scale(.56 .69)'):group('coals',path('M163 387L186 383M210 392L238 384','none',5).replace('<path','<path stroke="#df8c42"')));
  }
  if(type==='spit') {
    return group('woodpile',path('M127 249L191 223L280 248L282 272L192 309L125 280Z',charcoal)+
      path('M132 251L196 278L281 251M196 278L192 309M130 268L193 293L281 263M159 245L215 268M194 232L247 257')+
      path('M141 259L183 275M206 286L225 279M159 286L180 293','none',3).replace('<path','<path stroke="#df8c42"'))+
      (s?group('tongues',flame,lit?'translate(-10 -62) scale(1.05 1.02)':'translate(101 89) scale(.5 .54)'):'');
  }
  return group('firewood',path('M129 178L161 152L335 186L341 214L308 232L150 202Z',charcoal)+
    path('M146 168L183 153L254 237L218 263L167 217Z',bark)+
    path('M218 262L204 241L239 222L254 237ZM309 231L304 204L334 188L341 214Z',wood)+
    line('M214 249L229 241M318 218L315 209L327 200M176 187L206 221M271 191L302 198')+
    path('M221 231L191 199M259 196L297 205','none',3).replace('<path','<path stroke="#ec8832"'))+
    (s?group('tongues',flame,lit?'translate(34 -112) scale(1 .98)':'translate(127 8) scale(.52 .59)'):'');
}
function tripod(s){
  const sticks=path('M197 19L209 17L221 373L207 375Z',bark)+
    path('M49 437Q102 309 128 263L126 232Q127 226 134 232L137 244Q195 114 231 17Q246 16 245 27L181 182Q144 289 63 441Q56 444 49 437Z',wood)+
    path('M171 26Q175 19 185 21L281 244L285 226Q292 224 292 233L290 261L370 438Q365 445 355 442Q238 193 171 26Z',wood)+
    path('M188 66L222 74L221 84L186 76ZM189 80L221 86L218 95L186 90ZM185 76L220 65L223 71L187 83Z',cut,2)+line('M70 413L98 354M159 216L176 177M326 398L314 368M196 43L201 56');
  const bowl=path('M143 244Q149 188 203 185Q254 186 261 246','none',7)+
    path('M137 240Q141 324 202 326Q261 327 269 240Z','#535553')+
    path('M144 251Q150 316 206 316Q167 311 160 253Z','#73766c',0)+
    oval(203,240,67,16,'#383831')+
    (s?oval(203,244,58,10,s===1?'#c98140':'#efa541')+path('M166 244L177 239L182 245ZM220 244L228 237L235 244Z','#ffdf8b',1.6)+oval(201,244,5,3,green):'')+
    line('M154 228Q148 248 162 246M247 229Q254 245 244 247');
  return art('18 4 374 453',group('tripod',sticks)+group('pot',bowl)+fuelBed(s,'tripod')+
    (s===2?group('vapour',path('M181 223Q171 214 180 204T179 179M223 221Q234 207 224 192T227 164','none',5).replace('<path','<path stroke="#efeacf"')):''));
}
function spit(s){
  const stones=Array.from({length:11},(_,i)=>{
    const a=i*2*Math.PI/11;
    return group('stone-'+i,path('M-28 6Q-34 -11 -13 -21L10 -21Q31 -15 29 8L16 18Q-16 24 -28 6Z',['#92897b','#726c61','#827868'][i%3])+line('M-21 -6L-13 -14L3 -15'),'translate('+(205+95*Math.cos(a))+' '+(274+41*Math.sin(a))+') rotate('+(i*38%29-14)+')');
  });
  const food=group('pepper',path('M125 25Q101 3 88 25Q72 37 82 62Q69 88 96 97Q116 109 138 86L143 40Z','#bd553b')+path('M125 41Q100 14 97 56Q81 92 126 81Z','#863f25')+line('M86 52Q102 45 117 54'))+
    group('corn',path('M136 18Q112 29 117 84Q123 104 187 98L198 22Z','#e99b35')+
    Array.from({length:5},(_,i)=>[0,1,2,3].map(j=>group('kernel-'+i+'-'+j,path('M0 0Q5 -3 12 0L13 14Q9 18 0 15Q-3 10 0 0Z',(i+j)%3?'#ffcf5c':'#efb141',1.45),'translate('+(127+14*j+(i-2)**2*2)+' '+(20+i*16)+')')).join('')).join(''))+
    group('squash',path('M202 15Q172 16 182 90Q184 104 236 102L241 21Z',pine)+path('M188 35L225 40M186 78L224 81','none',6).replace('<path','<path stroke="#9baa70"')+oval(234,60,23,42,'#cfcb7f')+line('M231 29Q222 38 221 48M243 73L237 87'));
  return art('0 0 416 343',
    group('ring-back',stones.slice(6).join(''))+fuelBed(s,'spit')+group('ring-front',stones.slice(0,6).join(''))+
    group('supports',path('M50 258Q51 178 34 158L25 140Q26 132 33 136L46 150L30 60L22 35Q22 26 32 27L46 54L55 22Q65 20 64 30L56 69Q70 189 66 257Q61 264 50 258ZM308 315Q307 213 307 147L291 102Q292 94 301 97L315 127L327 80Q338 77 336 88L325 150L324 212L338 192Q347 190 345 201L324 237L325 315Z',wood)+line('M59 240L55 176M316 242L317 294'))+
    group('rod',path('M5 54L349 119C376 80 414 137 378 149Q354 154 349 130L19 66Z','#887c69')+oval(370,131,11,11,'#efeacf')+
      (s?group('vegetables',food+(s===2?line('M102 72L108 80M152 47L161 56M161 78L170 88M203 53L212 65'):''),'rotate(11 53 60)')+path('M72 69L113 77L111 84L71 77Z','#887c69')+path('M232 98L261 103L259 113L230 107Z','#887c69'):'')));
}
function hearth(s){
  const rocks=path('M16 229L11 198L34 158L42 118L128 115L148 179L137 241L91 263Q33 252 16 229ZM229 93L359 74L388 157L381 191L335 214L242 184Z','#928b80')+
    path('M92 261L111 186L123 138L142 187L137 239ZM340 211L353 175L370 140L386 158L380 190Z','#756f64',0)+
    line('M36 149L71 184L107 191M21 190L57 206L75 233M107 191L92 245M336 201L353 173L355 158');
  const plate=path('M26 97Q21 91 31 88L258 30Q272 26 284 31L372 61Q384 65 377 78L152 145Q139 151 126 144L29 110Z',iron)+path('M29 89L260 30Q272 26 284 31L374 62Q383 65 373 71L145 133Q137 136 124 130L29 99Q20 95 29 89Z','#747671');
  const loaf=path('M111 80C107 39 205 7 254 21C297 28 311 69 256 85Q144 120 111 80Z',s===2?'#de9941':'#dfbe85')+
    path('M114 71C111 35 218 4 260 24C331 64 145 110 114 71Z',s===2?'#f3bd58':cream)+
    (s===2?path('M142 61Q154 40 189 32Q178 51 142 61ZM178 66Q196 40 230 31Q216 53 178 66ZM222 60Q232 43 261 38Q252 55 222 60Z','#a25f32',2):line('M153 61L169 58M218 44L238 40'));
  return art('0 0 400 269',group('stones',rocks)+fuelBed(s,'hearth')+group('plate',plate)+(s?group('loaf',loaf):''));
}
export const series={'branch-hut':hut,'tomato-bed':tomatoes,'kettle-fire':potFire,'paper-lantern':paper,'tripod-pot':tripod,'vegetable-spit':spit,'flatbread-hearth':hearth};
export const rabbit=study('rabbit');
