import { tentPaint } from './tent-paint.mjs';
import {readFileSync,writeFileSync} from 'node:fs';
import assert from 'node:assert/strict';
const base = new URL('art-review/',import.meta.url);
const ink = '#24241b';
function restyle(name,file,paint) {
  const original = readFileSync(new URL('camp-svg-v1/'+name+'/'+file+'.svg',base),'utf8');
  const next = paint(original);
  // Coordinates, group transforms and layer order must survive restyling.
  const geometry = svg => svg.replace(/ (?:fill|stroke|stroke-width|fill-opacity|stroke-linejoin)="[^"]*"/g,'');
  assert.equal(geometry(original), geometry(next));
  writeFileSync(new URL('in-progress/style-detail/'+name+'.svg',base),next);
}
restyle('tent','03-assembled',tentPaint);

// The traced hut uses filled shapes for ink lines as well as leaf veins.
// Map the original colour families without adding a border around every tiny patch.
function hutPaint(c){
  const [r,g,b]=c.match(/../g).map(pair=>parseInt(pair,16));
  if(b>115) return '#332b20';
  if(g<66) return ink;
  if(g-b>44 && r-g<37){
    if(g>=122) return '#a0a053';
    if(g>=103) return '#8d944e';
    if(g>=89) return '#737d43';
    return '#60683c';
  }
  if(r>153) return '#c39664';
  if(r>=132) return '#a77c53';
  if(b>=47) return '#815c42';
  if(g>=78) return '#705336';
  return '#503c28';
}
restyle('branch-hut','03-covered',svg=>svg
  .replace(/fill="#([a-f0-9]{6})"/gi,(_,c)=>{
    const fill=hutPaint(c);
    if(fill==='#332b20') return 'fill="'+fill+'" fill-opacity=".24"';
    return 'fill="'+fill+'"';
  })
  .replace('<path ', '<path stroke="'+ink+'" stroke-width="2.5" stroke-linejoin="round" '));
