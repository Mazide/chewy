import { useMemo, useSyncExternalStore, useState } from 'react';
import { artUrl } from './chewy-style';
import { stageTransition } from './stage-transition';

// Each SVG runs on its own document timeline. Keep the original SVG as the still.
const sources = import.meta.glob(['../../../content-pipeline/art-review/chewy-style-v1/**/*.svg',
  '!../../../content-pipeline/art-review/chewy-style-v1/backgrounds/**/*.svg'],
  { eager: true, query: '?raw', import: 'default' });
const reduced = window.matchMedia('(prefers-reduced-motion: reduce)');
function subscribe(change) {
  reduced.addEventListener('change', change);
  return () => reduced.removeEventListener('change', change);
}

function animate(node, attributeName, values, dur, options = {}) {
  if (!node) return;
  const tag = attributeName === 'transform' ? 'animateTransform' : 'animate';
  const animation = node.ownerDocument.createElementNS(node.namespaceURI, tag);
  const attrs = { attributeName, values: values.join(';'), dur: dur + 's', repeatCount: 'indefinite', ...options };
  for (const [key, value] of Object.entries(attrs)) animation.setAttribute(key, value);
  node.append(animation);
}

// Only the numeric coordinates change. All paths here use absolute M/L/Q/C commands.
function bend(node, seconds, offset, steps = 24) {
  if (!node) return;
  const d = node.getAttribute('d');
  const frames = Array.from({ length: steps }, (_, i) => d.replace(/(-?[\d.]+)\s+(-?[\d.]+)/g, (_, x, y) => {
    const [dx, dy] = offset(+x, +y, 2 * Math.PI * i / steps);
    return [(+x + dx).toFixed(2), (+y + dy).toFixed(2)].join(' ');
  }));
  animate(node, 'd', [...frames, frames[0]], seconds);
}

const { sin, cos } = Math;
// The review scrubber wraps at 12 s. All periods divide that interval.
// Small offsets between neighbouring parts carry a gust across the drawing.
const wind = t => .74*sin(t)+.27*sin(2*t+.7)+.12*sin(4*t-.4);
const samples = (fn,n=32) => {
  const frames = Array.from({length:n},(_,i)=>fn(i*2*Math.PI/n));
  return [...frames,frames[0]];
};
function sway(node,x,y,angle,phase=0,period=6){
  animate(node,'transform',samples(t=>(angle*wind(t-phase)).toFixed(2)+' '+x+' '+y),period,
    {type:'rotate',additive:'sum'});
}
function add(parent,name,attrs){
  const el=parent.ownerDocument.createElementNS(parent.namespaceURI,name);
  for(const [key,v] of Object.entries(attrs)) el.setAttribute(key,v);
  parent.append(el);
  return el;
}
function glow(node,attr,peak,period=3){
  const base=node.getAttribute(attr);
  animate(node,attr,[base,peak,base,peak,base],period,{keyTimes:'0;.32;.48;.57;1'});
}

function hearth({id,stage,one,many,root}){
  const camp=id==='campfire';
  const base=camp?(stage===1?176:205):314;
  const height=camp?(stage===1?48:128):100;
  const amplitude=stage===1 && camp?5:11;
  many('#flame > path').forEach((node,i)=>{
    bend(node,2.4,(x,y,t)=>{
      const u=Math.max(0,(base-y)/height);
      const p=4*t-5*u+x*.044;
      return [u*amplitude*(sin(p)+.36*sin(7*t-3*u)),u*amplitude*(.8*sin(p+1)+.44*cos(9*t+i*.38))];
    },48);
  });
  const seam=one('#ember-seam path,#coals path,#woodpile path:last-child,#firewood path:last-child');
  if(seam) {
    const attr=camp?'fill':'stroke';
    glow(seam,attr,'#ffd161',3);
    animate(seam,'opacity',[.52,1,.77,.95,.52],2);
  }
  const smoke=one('#smoke path');
  bend(smoke,4,(x,y,t)=>{
    const u=Math.max(0,(159-y)/100);
    return [u*(17*sin(t*2-u*6)+9*sin(t)),u*5*sin(t*3-u*5)];
  },36);
  animate(smoke,'opacity',[.18,.67,.37,.52,.18],4);
  const steam=one('#steam,#vapour');
  if(steam){
    animate(steam,'transform',samples(t=>[4*sin(t*2),-12*(1-cos(t))].join(' ')),3,{type:'translate'});
    animate(steam,'opacity',[0,.85,.54,0,0],3,{keyTimes:'0;.14;.33;.5;1'});
  }
  if(id==='tripod-pot' && stage){
    // Soup bubbles stay inside the rim. Stagger bursts as the pot heats.
    [175,209,224,191].slice(0,stage===1?1:4).forEach((cx,i)=>{
      const bubble=add(one('#pot'),'circle',{cx,cy:244,r:0,fill:'#ffdf8b',stroke:'#976b49','stroke-width':1.4});
      const opts={begin:-i*.47+'s'};
      const period=stage===1?4:2;
      animate(bubble,'r',[0,0,3,5,0,0],period,opts);
      animate(bubble,'cy',[244,244,241,236,232,232],period,opts);
    });
  }
  if(id==='flatbread-hearth' && stage){
    for(const el of many('#loaf path')) bend(el,6,(x,y,t)=>[0,-Math.max(0,80-y)*.055*(1-cos(t))]);
  }
  if(id==='vegetable-spit' && stage===2){
    for(const el of many('[id^="kernel-"] path').filter((_,i)=>i%5===0)) glow(el,'fill','#ffe399',4);
  }
  // Float occasional sparks up from a log, stopping below the cookware.
  const place={
    campfire:[163,177,85], 'kettle-fire':[161,301,53], 'tripod-pot':[156,391,61],
    'flatbread-hearth':[206,184,45], 'vegetable-spit':[193,242,74],
  }[id];
  const [x,y,rise]=place;
  for(let i=0;i<(stage===2?3:1);i++){
    const dot=add(root,'ellipse',{cx:x+i*11,cy:y,rx:2.6,ry:4,fill:'#ffcc55',stroke:'none'});
    const opt={begin:[0,-1.7,-3.8][i]+'s',keyTimes:'0;.1;.2;.31;.45;1'};
    animate(dot,'opacity',[0,1,.96,.65,0,0],stage===0?6:3,opt);
    animate(dot,'transform',[0,.24,.48,.76,1,1].map(k=>[(i===1?1:-1)*k*24+6*sin(k*8),-rise*k].join(' ')),
      stage===0?6:3,{...opt,type:'translate'});
  }
}

function shelter({id,stage,one,many}){
  if(id==='tent'){
    for(const el of many('#front-flap path,#front-flap-lining path,#turned-lining path')){
      bend(el,6,(x,y,t)=>{
        const loose=Math.max(0,1-Math.abs(x-420)/108)*Math.max(0,(y-180)/260);
        const gust=wind(t-y/115);
        return stage===0?[0,-loose*9*(1+gust)]:[loose*13*gust,loose*6*wind(t-x/95)];
      });
    }
    for(const el of many('#side-fly path')) bend(el,6,(x,y,t)=>{
      const free=Math.max(0,1-Math.abs(x-312)/103);
      return [0,free*8*wind(t-x/85)*Math.max(0,Math.min(1,(351-y)/65))];
    });
  }
  if(id==='wagon'){
    for(const el of many('#folded-canvas path,#canopy path')){
      bend(el,6,(x,y,t)=>{
        if(!stage) return [0,Math.max(0,139-y)*.16*wind(t-x/44)];
        const loose=Math.max(0,1-Math.abs(x-106)/82);
        return [stage===1?loose*2*wind(t-y/95):0, loose*4*wind(t-x/45)*Math.max(0,1-y/142)];
      });
    }
  }
  if(id==='branch-hut'){
    // Two free ends of the existing binding. The frame itself stays rigid.
    const tie=add(one('#front'),'path',{d:'M289 123Q282 131 282 143L278 140Q279 131 286 122M289 123Q298 129 294 138L291 137Q293 131 286 124',fill:'#e5bd79','stroke-width':2});
    bend(tie,4,(x,y,t)=>[(y-123)*.32*wind(t-y/18),0]);
    for(const tile of many('[id^="tile-"]')){
      const [,row,col]=tile.id.split('-').map(Number);
      sway(tile,0,0,stage===1?5:3.5,col*.38-row*.45);
    }
  }
}

function garden({id,stage,many}){
  if(id==='daisies'){
    // Rotate the flower and its stem together. The petals use local paths.
    many('[id$="-stem"]').forEach((stem,i)=>sway(stem,[135,154,181][i],243,stage===1?5:3.5,i*.46));
    for(const el of many('#leaf-rosette path')) bend(el,6,(x,y,t)=>[Math.max(0,257-y)*.083*wind(t-x/160),0]);
  }
  if(id==='lettuce-bed'){
    many('[id$="-sprout"] > g').forEach((el,i)=>sway(el,0,0,6,i*.43));
    many('[id$="-rosette"] > g').forEach((el,i)=>{
      const x=el.parentElement.id==='left-rosette'?142:293;
      sway(el,x,346,stage===1?3:2.1,i*.27+x*.009);
    });
  }
  if(id==='tomato-bed'){
    many('[id^="shoot-"]').forEach((el,i)=>sway(el,0,0,7,i*.65));
    many('[id^="leaf-"]').forEach((el,i)=>sway(el,0,0,5.7,i*.39));
    many('[id^="fruit-"]').forEach((el,i)=>sway(el,0,-22,stage===1?8:4,i*.39+.6));
  }
}

function light({id,stage,one,many}){
  if(id==='paper-lantern'){
    sway(one('#shade'),73,33,4,.8,4);
    if(stage) glow(one('#shade path:nth-child(3)'),'fill',stage===1?'#efbe75':'#ffe392',3);
    return;
  }
  const reflection=one('#glass path:last-child');
  animate(reflection,'opacity',[.35,.95,.55,.35],6);
  animate(reflection,'transform',['0 0','1 -6','-1 4','0 0'],6,{type:'translate'});
  if(id==='lantern'){
    many('#flame path').forEach((el,i)=>bend(el,2,(x,y,t)=>{
      const u=Math.max(0,202-y);
      return [.13*u*sin(3*t-u/24),.08*u*sin(5*t+i*.4)];
    },36));
    if(stage) glow(one('#glass path'),'fill',stage===1?'#ad9980':'#ffdb80',2);
  }
  if(id==='firefly-jar'){
    const halos=many('#light-halos > g');
    many('[id^="firefly-"]').forEach((fly,i)=>{
      const dx=stage===1?42:22;
      const dy=stage===1?31:24;
      const route=samples(t=>{
        const q=t+i*1.7;
        return [(dx*sin(2*q)+5*sin(5*q)).toFixed(2),(dy*sin(q)+6*cos(4*q)).toFixed(2)].join(' ');
      },64);
      for(const el of [fly,halos[i]]){
        animate(el,'opacity',[.92,.37,1,.7,.92],[2,3,2.4,4][i],{begin:-i*.37+'s'});
        animate(el,'transform',route,[12,6,12,6][i],{type:'translate',additive:'sum'});
      }
    });
  }
}
function supplies({id,stage,one}){
  if(id!=='provisions-basket'){
    sway(one('#twine'),21,72,12,.4,4);
    sway(one('#tag'),40,58,8,.2,6);
    sway(one('#olive-sprig'),-2,-36,10,.5,4);
    // The ribbon and the napkin corner already have translated local origins.
    sway(one('#ribbon'),0,0,stage===2?7:4,.3,4);
    sway(one('#corner'),0,0,10,.4,4);
    for(const sel of ['#seeds','#kernels','#flask']){
      animate(one(sel+' > path[fill="#fffae1"],'+sel+' > path[fill="#fff7d9"]'),'opacity',[.36,1,.65,.36],3);
    }
    return;
  }
  // Keep both handle ends in the rim. A loose handle rocks less when loaded.
  bend(one('#handle path'),6,(x,y,t)=>{
    const free=Math.max(0,30-y)/40;
    return [free*wind(t)*(3-stage),free*(1-cos(t))*(2-stage*.8)];
  });
  if(stage===1) glow(one('#nuts path:nth-child(4)'),'fill','#f4c277',6);
  if(stage===2){
    sway(one('#oil path:last-child'),63,20,9,.3,4);
    animate(one('#oil path:nth-last-child(2)'),'opacity',[.5,1,.65,.5],3);
  }
}
function companion({id,one,many}){
  const pet=id==='pet';
  for(const eye of many('.eye,#head ellipse,#eyes ellipse')){
    const r=eye.getAttribute('ry');
    animate(eye,'ry',[r,r,.08,r,r,r,.08,r,r,r,.08,r,r],12,
      {keyTimes:'0;.15;.158;.166;.38;.39;.398;.406;.74;.75;.758;.766;1'});
  }
  if(pet){
    animate(one('#nose'),'transform',['0 0','0 0','1 -4','0 0','1 -3','0 0','0 0'],4,
      {type:'translate',keyTimes:'0;.52;.56;.6;.65;.69;1'});
    for(const el of many('#quills,#tufts')) bend(el,3,(x,y,t)=>[0,Math.max(0,1-y/255)*3.6*(1-cos(t))]);
  }
  const gesture=(el,x,y,a,period=6)=>animate(el,'transform',[0,0,a,-a*.3,a*.5,0,0].map(v=>v+' '+x+' '+y),period,
    {type:'rotate',additive:'sum',keyTimes:'0;.28;.33;.37;.4;.45;1'});
  gesture(one('#far-ear:not(path)'),238,189,-7);
  gesture(one('#ear'),pet?285:45,pet?127:16,pet?3:-4);
  gesture(one('#wing'),23,42,8,4);
  sway(one('#leg'),21,49,2.4,.4,4);
  animate(one('#snout'),'transform',['0 0','0 0','0 -.7','0 0','0 -.5','0 0'],4,
    {type:'translate',keyTimes:'0;.56;.61;.66;.71;1'});
}

function motionDocument(path){
  const source=sources['../../../content-pipeline/art-review/chewy-style-v1/'+path+'.svg'];
  const svg=new DOMParser().parseFromString(source,'image/svg+xml');
  const [id,file]=path.split('/');
  const scene={id,stage:parseInt(file,10)-1,root:svg.documentElement,
    one:selector=>svg.querySelector(selector),many:selector=>[...svg.querySelectorAll(selector)]};
  if(['campfire','tripod-pot','kettle-fire','vegetable-spit','flatbread-hearth'].includes(id)) hearth(scene);
  if(['tent','wagon','branch-hut'].includes(id)) shelter(scene);
  if(['daisies','lettuce-bed','tomato-bed'].includes(id)) garden(scene);
  if(['lantern','paper-lantern','firefly-jar'].includes(id)) light(scene);
  if(id==='tipi') sway(scene.one('#tie'),83,25,10);
  if(id==='hammock'){
    sway(scene.one('#ribbons'),103,31,3);
    sway(scene.one('#blanket'),84,70,4);
    scene.many('#sling path[fill],#edge path').forEach(node=>{
      // Keep both knots fixed while the centre of the sling settles.
      bend(node,4,(x,y,t)=>[0,1.6*sin(t)*Math.max(0,1-((x-101)/58)**2)]);
    });
    for(const part of ['#pillow','#blanket']){
      animate(scene.one(part),'transform',samples(t=>'0 '+(1.3*sin(t)).toFixed(2)),4,{type:'translate',additive:'sum'});
    }
  }
  if(id==='strawberries'){
    scene.many('[id^="leaf-"]').forEach((node,i)=>sway(node,0,0,5,i*.45));
    scene.many('[id^="fruit-"]').forEach((node,i)=>sway(node,0,-7,8,i*.45));
  }
  if(id==='sunflowers'){
    scene.many('[id^="stem-"]').forEach((node,i)=>sway(node,0,0,3,i*.65));
    scene.many('[id^="head-"]').forEach((node,i)=>sway(node,0,5,6,.4+i*.65));
  }
  if(id.startsWith('provisions-')) supplies(scene);
  if(id==='companions'||id==='pet') companion(scene);
  return svg;
}

export function motionSource(path,previous){
  const svg=motionDocument(path);
  if(previous)stageTransition(motionDocument(previous),svg,path.split('/')[0],parseInt(path.split('/')[1],10)-1);
  return 'data:image/svg+xml;charset=utf-8,'+encodeURIComponent(new XMLSerializer().serializeToString(svg));
}

export function StyleMotion({ path, label, enabled }) {
  const still = useSyncExternalStore(subscribe, () => reduced.matches);
  const active=enabled && !still;
  const [pose,setPose]=useState({path,active});
  if(pose.path!==path || active!==pose.active){
    const [id,file]=path.split('/');
    const [before,prior]=pose.path.split('/');
    const advance=active && pose.active && before===id && parseInt(file,10)===parseInt(prior,10)+1;
    setPose({path,active,previous:advance?pose.path:null});
  }
  const src=useMemo(()=>pose.active?motionSource(pose.path,pose.previous):artUrl(pose.path),[pose]);
  return <img alt={label} src={src} draggable={false} />;
}
