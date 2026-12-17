import { readFileSync } from 'node:fs';
import { CAMP_ART } from '../prototype/src/core/camp-art.js';
import { tentPaint } from './tent-paint.mjs';
const crops = JSON.parse(readFileSync(new URL('rive/camp-svg-idles/artboard-crops.json',import.meta.url)));
const paint = {
  '52341d':'534030','624026':'634530','714b2b':'76523c','875824':'80583b','87591e':'80583b',
  'ca9242':'c89357','d19b45':'d7a56e','d39a43':'d7a56e','e4ae58':'f0c58a','d8a04b':'df8c42',
  '734c2e':'76523c','9e7048':'bd8851','a07249':'d7a56e','372e27':'865c40','46443c':'654933',
  'f47b24':'ec8832','f58427':'ec8832','ffc64f':'ffcf5c','ffd05a':'ffcf5c','ff671d':'ec8832',
  'efaa31':'efc15b','657447':'647655','74814d':'77864c','474c31':'55574b','29271a':'24241b',
  'fbe9c5':'efeacf','e3ad3c':'ddb84f','7f8646':'77864c','88934e':'77864c','92a574':'9baa70',
  '728936':'647655','74863a':'647655','758839':'748349','778a3a':'77864c','7d943c':'809151',
  '819742':'899952','8a9c41':'8d9d58','8c9e47':'91a062','91a346':'9baa70','91a347':'9baa70',
  '92a648':'9baa70','94a648':'a2b06b','95a849':'a2b06b','a1845a':'ab8054',
  '393124':'24241b','83864e':'77864c','666b40':'647655','ffda74':'ffcf5c','80a7a1':'9bb5a7',
};
export function fromLayers(id,stage) {
  const pose=CAMP_ART.find(item=>item.id===id).poses[stage];
  const [x,y,w,h]=crops[id];
  const svg=readFileSync(new URL('art-review/camp-svg-v1/'+id+'/'+pose+'.svg',import.meta.url),'utf8')
    .replace(/viewBox="[^"]+"/,'viewBox="'+[x,y,w,h].join(' ')+'"')
    .replace(/width="[\d.]+" height="[\d.]+"/,'width="'+w+'" height="'+h+'"');
  if(id==='tent') return finish(tentPaint(svg),id,stage);
  const scale={wagon:1.12,lantern:2.1,'firefly-jar':1.9,daisies:1.8,'lettuce-bed':1.6,campfire:1.05}[id];
  if (!scale) throw new Error("Missing style for "+id);
  return finish(svg
    .replace(/stroke="#(?!766f5f|a77846|d29858)[\da-f]+"/gi,'stroke="#24241b"')
    .replace(/fill="#([\da-f]+)"/gi,(all,key)=>paint[key]?'fill="#'+paint[key]+'"':all)
    .replace(/stroke-width="([.\d]+)"/g,(_,n)=>'stroke-width="'+(+n>3?n:(+n*scale).toFixed(2))+'"'),id,stage);
}

// Keep the drawn layers. Give foliage a softer tip and vary the inner
// contour weight separately from the silhouette at camp scale.
function finish(svg,id,stage) {
  const stroke=(d,w,ink='#24241b')=>'<path d="'+d+'" fill="none" stroke="'+ink+'" stroke-width="'+w+'" stroke-linecap="round"/>';
  const detail=(layer,d,w,c)=>svg.replace(new RegExp('(<g id="'+layer+'">[^]*?)(</g>)'),(_,body,end)=>body+stroke(d,w,c)+end);
  switch(id){
    case 'tent':
      return stage===2 ? detail('front-flap','M365 418Q398 403 407 378M425 314Q432 301 436 284',2.1) : svg;
    case 'wagon':
      return stage===2 ? detail('canopy','M96 135Q92 127 94 119M125 51Q113 61 115 78M147 130Q159 118 158 99',.85) : svg;
    case 'campfire':
      return detail('split-log','M127 238Q145 218 159 210M168 202L181 189',1.9,'#c18b52');
    case 'lantern':
      return detail('glass','M129 158Q124 171 126 183',5,'#efeacf');
    case 'firefly-jar':
      return detail('glass','M77 153Q77 134 86 119M76 164L76 179',5,'#efeacf');
    case 'daisies':
      return svg.replace('Q93 250 78 202 Q119 208','Q108 253 82 219 C73 202 78 198 92 205 Q119 213')
        .replace('Q174 215 224 207 Q211 251','Q173 220 213 209 Q228 204 219 222 Q210 251')
        .replace(/#(?:939348|949447|829157|85975a|9f994c)/gi,c=>({'#939348':'#77864c','#949447':'#87985a','#829157':'#647655','#85975a':'#77864c','#9f994c':'#a8ad64'}[c.toLowerCase()]));
    case 'lettuce-bed':
      return svg.replace(/<g id="soil">[^]*?<\/g>/, '<g id="soil"><path d="M38 352C58 330 124 335 190 335Q369 329 358 349Q350 366 192 363Q43 367 38 352Z" fill="#bd905e"/>'+stroke('M75 349L102 347M192 355Q210 351 234 352M319 346L333 348',1.9)+'</g>');
  }
}
