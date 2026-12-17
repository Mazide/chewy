import {readFileSync,writeFileSync,mkdirSync} from 'node:fs';
import {scenes} from '../prototype/src/core/style-catalog.js';

// Tie local colours to the same material swatches as the props. Keep distant
// planes lighter, preserving each landscape's own contrast and time-of-day masks.
const ground = {
  '01-lake':'98a965','02-grove':'b6a958','03-meadow':'abb96b','04-coast':'c7b58b',
  '05-alpine':'91a05c','06-desert':'e6ae72','07-beach':'edc78a','08-conifers':'899b5d',
};
function mix(hex,target,k){
  return hex.match(/../g).map((v,i)=>Math.round(parseInt(v,16)*(1-k)+
    parseInt(target.slice(2*i,2*i+2),16)*k).toString(16).padStart(2,'0')).join('');
}
function swatch(c) {
  const [r,g,b]=c.match(/../g).map(v=>parseInt(v,16));
  if(Math.max(r,g,b)<75) return mix(c,'24241b',.65);
  if(Math.min(r,g,b)>193) return mix(c,'efeacf',.23);
  if(g>r && b>r) return mix(c,b>g?'83b7cf':'83aba3',.19);
  if(g>=r*.91 && g>b*1.12) return mix(c,g>150?'9baa70':g>108?'77864c':'647655',.32);
  if(r>g*1.1 && r>b*1.2) return mix(c,r<153?'76523c':g<145?'df8c42':'ddb84f',.22);
  return c;
}
export function buildLandscapes(root){
  mkdirSync(new URL('backgrounds/details/',root),{recursive:true});
  for(const id of Object.keys(scenes)) for(const suffix of id==='01-lake'?['']:['','details/']){
    const file='backgrounds/'+suffix+id+'.svg';
    const original=readFileSync(new URL('../camp-svg-v1/'+file,root),'utf8');
    const paint=original.replace(/(fill|stroke)="#([\da-f]{6})"/gi,(_,attr,c)=>attr+'="#'+swatch(c)+'"')
      .replace(/<linearGradient id="ground"[^]*?<\/linearGradient>/g,gradient=>
        gradient.replace(/stop-color="#([\da-f]{6})"/gi,(_,c)=>'stop-color="#'+mix(c,ground[id],.66)+'"'));
    writeFileSync(new URL(file,root),paint);
  }
}
