import {buildLandscapes} from './style-landscapes.mjs';
import './build-style-four.mjs';
import { series as drawingsById,rabbit } from './camp-series.mjs';
import { companions } from './companions.mjs';
import { icons } from './camp-icons.mjs';
import { fromLayers } from './camp-paint.mjs';
// Run with node content-pipeline/build-chewy-style.mjs. Paths are in game pixels.
import { readFileSync, mkdirSync, writeFileSync } from 'node:fs';
import { CAMP_ART } from '../prototype/src/core/camp-art.js';
const root = new URL('art-review/chewy-style-v1/', import.meta.url);
const wood = '#976b49', bark = '#76523c', straw = '#d7a56e', gold = '#ddb84f';
const green = '#77864c', sage = '#9baa70', pine = '#647655', linen = '#efeacf';
const ink = '#24241b', iron = '#55574b', orange = '#ec8832', red = '#cc6042';
const path = (d, fill='none', extra='') => '<path d="'+d+'" fill="'+fill+'" '+extra+'/>\n';
const line = d => path(d,'none','stroke-width=".65"');
const oval = (x,y,w,h,c) => '<ellipse cx="'+x+'" cy="'+y+'" rx="'+w+'" ry="'+h+'" fill="'+c+'"/>\n';
const group = (id, art, transform='') => '<g id="'+id+'"'+(transform?' transform="'+transform+'"':'')+'>\n'+art+'</g>\n';
const svg = (w,h,art) => '<svg xmlns="http://www.w3.org/2000/svg" width="'+w+'" height="'+h+'" viewBox="0 0 '+w+' '+h+'" stroke="'+ink+'" stroke-width=".88" stroke-linejoin="round" stroke-linecap="round">\n'+art+'</svg>\n';
const cutColor='#c7915a';
function basket(s) {
  const nuts=path('M17 31C12 25 17 14 24 15Q28 10 34 16Q41 19 38 30Z',straw)+
    line('M18 25Q21 19 25 19Q28 15 31 17M20 28Q23 22 29 22L34 18M24 32Q28 27 33 26Q36 24 36 21')+
    path('M6 36Q4 27 14 24Q22 23 23 35Z','#ab6035')+path('M9 27Q14 21 19 26L16 29Q14 27 12 29Z',straw,'stroke="none"')+
    path('M14 38Q16 30 21 30Q23 25 30 28Q36 29 35 38Z',straw)+line('M18 36Q20 32 25 32L29 29M24 37Q26 34 30 34')+
    path('M29 39Q24 30 33 26Q42 24 43 39Z','#a65e36')+path('M30 29Q34 23 39 28L36 31Q34 29 33 31Z',straw)+line('M39 32L40 36');
  const oil=path('M65 21C78 13 82 28 71 33L68 30C76 24 74 19 66 25Z',linen)+
    path('M52 15L56 7Q60 6 67 11L64 19Z',cutColor)+
    path('M41 38C36 29 44 22 52 20L54 15Q50 13 53 11L66 15Q69 18 65 19L63 23Q75 27 71 38Z',linen)+
    path('M42 37Q39 30 46 25L67 27Q72 30 70 36Z',gold,'stroke="none"')+
    line('M54 15L65 19M52 20L59 22')+path('M44 32Q45 26 49 26','none','stroke="#fff4c5" stroke-width="1.8"')+
    path('M63 20Q59 18 54 23Q60 24 63 20Q57 25 61 31Q66 26 63 20Z',green);
  const handle=path('M10 34C8 -10 65 -7 66 33L61 33C60 0 14 -2 15 34Z',cutColor);
  return svg(80,68,group('handle',handle)+oval(40,35,36,7,bark)+
    (s===2?group('oil',oil):'')+(s?group('nuts',nuts):'')+
    group('willow',path('M6 38Q38 43 74 37L68 58Q60 66 13 60Z',cutColor)+
      path('M9 41Q29 44 46 43L45 51L12 50ZM53 51L68 49L66 57L54 60Z',straw,'stroke="none"')+
      line('M10 49Q40 56 71 48M17 41L18 50M29 42L30 51M46 42L45 51M60 40L59 50M23 51L24 60M37 52L38 61M53 51L53 60')+
      path('M4 34Q31 41 75 33Q81 37 74 40Q43 47 6 41Q0 40 4 34ZM13 58Q37 64 68 57Q71 60 66 62Q42 67 13 61Q10 60 13 58Z',straw)));
}
const series={...drawingsById,'provisions-basket':basket};
for (const {id, poses} of [...CAMP_ART, {id:'provisions-basket',poses:['01-empty','02-nuts','03-full']}]) {
  mkdirSync(new URL(id+'/',root),{recursive:true});
  poses.forEach((pose,s) => writeFileSync(new URL(id+'/'+pose+'.svg',root),series[id] ? series[id](s) : fromLayers(id,s)));
}
writeFileSync(new URL('pet.svg',root),readFileSync(new URL('../in-progress/style-detail/pet.svg',root)));

for (const [category,drawings] of Object.entries({companions:{...companions,rabbit},icons})) {
  mkdirSync(new URL(category+'/',root),{recursive:true});
  for(const [id,drawing] of Object.entries(drawings)) writeFileSync(new URL(category+'/'+id+'.svg',root),drawing);
}

buildLandscapes(root);
