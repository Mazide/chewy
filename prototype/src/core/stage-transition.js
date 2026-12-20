// One-shot SMIL tracks wrap the drawing's own idle tracks. Each wrapper ends
// at identity so the new pose can keep playing without a reload.
export const transitionDuration = 1.6;
function element(parent,tag,attrs={}){
  const child=parent.ownerDocument.createElementNS(parent.namespaceURI,tag);
  for(const [key,value] of Object.entries(attrs)) child.setAttribute(key,value);
  return parent.appendChild(child);
}
function wrap(node,attrs){
  const parent=node.parentElement;
  const layer=element(parent,'g',attrs);
  parent.insertBefore(layer,node);
  layer.appendChild(node);
  return layer;
}
function track(node,attr,values,start,dur,type){
  // A held first keyframe makes seeking backwards before the delay reliable.
  const keys=values.map((_,i)=>((start+dur*i/(values.length-1))/(start+dur)).toFixed(5));
  if(start){keys.unshift('0');values=[values[0],...values];}
  element(node,type?'animateTransform':'animate',{
    attributeName:attr,...(type?{type}:{}),values:values.join(';'),keyTimes:keys.join(';'),
    dur:(start+dur).toFixed(3)+'s',fill:'freeze',repeatCount:1,
  });
}
function fade(node,start,dur,out=false){
  track(wrap(node),'opacity',out?[1,.72,0]:[0,.72,1],start,dur);
}
function grow(node,x,y,start,dur,from=.05,axis='both',overshoot=1.04){
  const frame=wrap(node,{transform:'translate('+(-x)+' '+(-y)+')'});
  const scale=wrap(frame);
  wrap(scale,{transform:'translate('+x+' '+y+')'});
  const values=[from,from+(1-from)*.32,from+(1-from)*.82,overshoot,1].map(v=>
    [axis==='y'?1:v,axis==='x'?1:v].join(' '));
  track(scale,'transform',values,start,dur,'scale');
}
function drop(node,height,start,dur,dx=0){
  const layer=wrap(node);
  track(layer,'transform',[dx+' '+(-height),dx*.6+' '+(-height*.8),dx*.2+' '+(-height*.35),
    '0 '+height*.055,'0 '+(-height*.04),'0 0'],start,dur,'translate');
  fade(layer,start,dur*.32);
}
function pin(node){
  return node.getAttribute('transform').match(/translate\(([-.\d]+)[ ,]+([-.\d]+)/).slice(1).map(Number);
}

export function stageTransition(previous,next,id,to){
  const first=to===1;
  const one=s=>next.querySelector(s);
  const all=s=>[...next.querySelectorAll(s)];
  const old=s=>previous.querySelector(s);
  // Insert only the outgoing parts at their original depth, never the floor
  // or a second copy of the complete sprite.
  function leave(selector,before,start=.08,dur=.36){
    const source=old(selector);
    if(!source)return;
    const node=next.importNode(source,true);
    for(const part of [node,...node.querySelectorAll('[id]')]){
      if(part.id)part.id='prior-'+part.id;
    }
    const anchor=one(before);
    anchor.parentNode.insertBefore(node,anchor);
    fade(node,start,dur,true);
  }
  function appear(node,x,y,start,dur,from,axis){
    grow(node,x,y,start,dur,from,axis);
    fade(node,start,Math.min(.24,dur*.42));
  }
  if(id==='tipi'){
    if(first) appear(one('#canvas'),80,26,.08,1,.05,'y');
    else {
      appear(one('#flaps'),80,26,.04,.78,.05,'x');
      fade(one('#paint'),.68,.66);
    }
  }
  if(id==='hammock'){
    if(first){
      appear(one('#sling'),100,45,.04,.85,.06,'y');
      appear(one('#edge'),100,45,.04,.85,.06,'y');
    }else{
      leave('#ribbons','#awning');
      appear(one('#awning'),102,20,.08,.71,.06,'y');
      drop(one('#pillow'),13,.48,.61);
      appear(one('#blanket'),84,66,.72,.69,.08,'y');
    }
  }
  if(id==='strawberries'){
    all('[id^="fruit-"]').forEach((node,i)=>{
      const start=.08+i*.18;
      if(!first) leave('#'+node.id,'#'+node.id,start,.28);
      appear(node,...pin(node),start,.7);
    });
  }
  if(id==='sunflowers'){
    all('[id^="stem-"]').forEach((stem,i)=>{
      if(first){
        grow(stem.querySelector('path'),0,0,.06+i*.14,.84,.26,'y',1);
        appear(one('#top-'+i),0,-12,.06+i*.14,.84,.05);
      }else{
        leave('#head-'+i,'#head-'+i,.1+i*.2,.35);
        appear(one('#head-'+i),0,0,.12+i*.2,.94);
      }
    });
  }
  if(id==='provisions-basket'){
    drop(one(first?'#nuts':'#oil'),first?12:6,.12,.83,first?-5:3);
  }
  if(id==='provisions-shelf' || id==='provisions-crate'){
    const shelf=id==='provisions-shelf';
    const order=first?(shelf?['seeds','kernels']:['half','walnut','hazelnut']):
      (shelf?['flask','wedge','hazelnut']:['flask','wedge']);
    order.forEach((key,i)=>drop(one('#'+key),first?17:10,.09+i*.24,.74,i%2?5:-5));
  }
  if(id==='provisions-sack'){
    leave('#sack','#sack',.13,.42);
    leave('#ribbon','#ribbon',.04,.24);
    appear(one('#sack'),65,134,.11,.86,first?.35:.76,'y');
    const tie=one('#ribbon');
    const [x,y]=pin(tie);
    appear(tie,x,y,.68,.55,.05);
  }
  if(id==='provisions-picnic'){
    if(first){
      leave('#linen','#linen',.04,.31);
      leave('#corner','#corner',.04,.31);
      appear(one('#linen'),99,95,.05,.62,.46);
      fade(one('#corner'),.47,.23);
      drop(one('#board'),33,.62,.68);
    }else{
      drop(one('#flask'),15,.04,.74,6);
      drop(one('#walnut'),29,.46,.6,-6);
      drop(one('#hazelnut'),22,.68,.56,4);
    }
  }
  if(id==='branch-hut'){
    if(!first){
      leave('#ribs','#inside',.58,.4);
      fade(one('#inside'),.18,.86);
    }
    all('[id^="tile-"]').forEach(tile=>{
      const [,row,col]=tile.id.split('-').map(Number);
      if(!first && col<3)return;
      const [x,y]=pin(tile);
      const delay=.05+row*.28+(col%3)*.11;
      appear(tile,x,y,delay,.57,.2,'y');
      drop(tile,16,delay,.48,6);
    });
  }
  if(id==='tent'){
    const changing=first?['guy-lines','tent-interior','right-fly','lower-canvas','side-fly','canvas-loops','front-flap','turned-lining','resting-poles']:
      ['guy-lines','lower-canvas','side-fly','canvas-loops','resting-poles'];
    for(const part of changing)leave('#'+part,'#guy-lines',.18,.36);
    const cloth=first?'#guy-lines,#tent-interior,#right-fly,#right-flap-lining,#lower-canvas,#side-fly,#canvas-loops,#front-flap,#front-flap-lining':
      '#guy-lines,#lower-canvas,#side-fly,#canvas-loops';
    // Bend the top of each panel, leaving the hem and the guy-line
    // anchors on the ground. A second d track yields to the idle at 1.12 s.
    const pole=first?'#front-pole':'#rear-pole';
    for(const node of all(cloth+','+pole)){
      for(const path of node.querySelectorAll('path')){
        const d=path.getAttribute('d');
        const frames=[1,.89,.57,.18,-.015,0].map(k=>d.replace(/(-?[\d.]+)\s+(-?[\d.]+)/g,(pair,x,y)=>{
          if(y<100 || y>=399) return pair;
          const weight=first?Math.min(1,Math.max(0,(x-134)/260)):Math.min(1,Math.max(0,(480-x)/248));
          const lift=first?Math.max(0,370-y)*.97:Math.max(0,399-y)*.62;
          return x+' '+(+y+weight*lift*k).toFixed(2);
        }));
        track(path,'d',frames,.06,1.06);
        path.lastElementChild.setAttribute('fill','remove');
      }
      fade(node,.13,.32);
    }
    if(first)fade(one('#resting-poles'),.14,.26);
  }
  if(id==='wagon'){
    leave(first?'#folded-canvas':'#canopy','#canopy',first?.1:.33,.35);
    const cover=one('#canopy');
    if(first)appear(cover,74,141,.12,1,.08,'y');
    else {
      const clip=element(element(next.documentElement,'defs'),'clipPath',{id:'unfold'});
      const edge=element(clip,'rect',{x:0,y:0,width:250,height:240});
      track(edge,'width',[93,107,164,214,250],.05,1.15);
      wrap(cover,{'clip-path':'url(#unfold)'});
      fade(cover,.08,.3);
    }
  }
  if(id==='daisies'){
    all('[id$="-stem"]').forEach((stem,i)=>{
      const delay=.08+i*.15;
      if(first)appear(stem,[135,154,181][i],243,delay,.96,.06);
      else {
        leave('#'+stem.id,'#'+stem.id,delay,.33);
        fade(stem,delay,.29);
        const flower=stem.querySelector('[id$="-flower"]');
        grow(flower,[83,168,223][i],[149,81,170][i],delay,.85,.2);
      }
    });
  }
  if(id==='tomato-bed'){
    if(first){
      leave('#shoot-0','#vine',.12,.3);
      leave('#shoot-1','#vine',.12,.3);
      const vine=one('#vine');
      const plant=wrap(vine);
      for(const leaf of all('[id^="leaf-"],[id^="fruit-"]'))plant.appendChild(leaf);
      appear(plant,200,362,.04,.95,.18,'y');
      all('[id^="leaf-"]').forEach(leaf=>{
        const [x,y]=pin(leaf);
        appear(leaf,x,y,.24+.38*(1-y/365),.48);
      });
    }
    all('[id^="fruit-"]').forEach((fruit,i)=>{
      const delay=(first?.72:.09)+i*(first?.055:.123);
      if(!first)leave('#'+fruit.id,'#'+fruit.id,delay,.28);
      const [x,y]=pin(fruit);
      appear(fruit,x,y-19,delay,first?.48:.69,.09);
    });
  }
  if(id==='lettuce-bed'){
    if(first){
      leave('#left-sprout','#right-rosette',.16,.29);
      leave('#right-sprout','#right-rosette',.16,.29);
    }else leave('#left-tall-leaf','#left-rosette',.22,.4);
    all('[id$="-rosette"] > g').forEach((leaf,i)=>{
      if(!first && old('#'+leaf.id))return;
      const x=leaf.parentNode.id==='left-rosette'?142:293;
      appear(leaf,x,347,.04+i*.045,.84,.14);
    });
  }
  if(id==='paper-lantern'){
    const paper='#shade > path:nth-child(3)';
    const body=one(paper);
    track(body,'fill',[old(paper).getAttribute('fill'),body.getAttribute('fill')],.03,.76);
    body.lastElementChild.setAttribute('fill','remove');
  }
  if(id==='lantern'){
    const glass=one('#glass');
    leave('#glass','#glass',.19,.49);
    fade(glass,.04,.48);
    if(!first)leave('#flame','#flame',.2,.34);
    appear(one('#flame'),150,203,.08,.81,first?.05:.52);
  }
  if(id==='firefly-jar'){
    for(const key of ['#jar-aura','#glass-warmth']){
      const layer=one(key);
      track(layer,'opacity',[Number(old(key)?.getAttribute('opacity')||0),Number(layer.getAttribute('opacity'))],.02,1.13);
    }
    const halos=all('#light-halos > g');
    all('[id^="firefly-"]').forEach((fly,i)=>{
      if(!first && i===0)return;
      const [x,y]=pin(fly);
      for(const node of [fly,halos[i]])appear(node,x,y,.12+i*.22,.57,.05);
    });
  }
  if(['campfire','tripod-pot','kettle-fire','vegetable-spit','flatbread-hearth'].includes(id)){
    const fire=one('#flame');
    const branch=fire.parentNode===next.documentElement?fire:fire.parentNode;
    if(first){
      if(id==='campfire')leave('#smoke','#flame',.04,.54);
      if(old('#coals'))leave('#coals','#'+branch.id,.06,.48);
    }else{
      const prev=old('#flame');
      const layer=prev.parentNode===previous.documentElement?prev:prev.parentNode;
      leave('#'+layer.id,'#'+branch.id,.12,.41);
    }
    const camp=id==='campfire';
    appear(fire,camp?166:203,camp?(first?176:201):313,.07,1.06,first?.05:.46);
    for(const vapor of all('#steam,#vapour'))fade(vapor,.51,.69);
    if(id==='tripod-pot'){
      if(first){
        for(const el of all('#pot > :nth-child(n+5):nth-child(-n+7)'))appear(el,203,244,.28,.8,.02,'x');
      }else{
        const broth=one('#pot > :nth-child(5)');
        track(broth,'fill',[old('#pot > :nth-child(5)').getAttribute('fill'),broth.getAttribute('fill')],.08,.84);
      }
      for(const bubble of all('#pot circle'))fade(bubble,.64,.42);
    }
    if(id==='flatbread-hearth'){
      const bread=one('#loaf');
      if(first)drop(bread,63,.15,.81,12);
      else{
        for(const layer of [...bread.children].slice(0,2)){
          const from=old('#loaf').children[[...bread.children].indexOf(layer)];
          track(layer,'fill',[from.getAttribute('fill'),layer.getAttribute('fill')],.14,.9);
        }
        fade(bread.lastElementChild,.55,.57);
      }
    }
    if(id==='vegetable-spit'){
      if(first){
        for(const [i,sel] of ['#pepper','#corn','#squash'].entries()){
          const food=one(sel);
          const slide=wrap(food);
          const dx=i===0?-49:87;
          track(slide,'transform',[dx+' 0',dx*.63+' 0',dx*.16+' 0','0 0'],.1+i*.24,.62,'translate');
          fade(food,.1+i*.24,.32);
        }
        for(const el of all('#rod > path:not(:first-child)'))fade(el,.19,.48);
      }else{
        const veg=one('#vegetables');
        const marks=veg.lastElementChild;
        fade(marks,.4,.64);
        const turn=wrap(veg,{transform:'translate(-165 -82)'});
        const scale=wrap(turn);
        wrap(scale,{transform:'translate(165 82)'});
        track(scale,'transform',['1 1','1 .87','1 .72','1 .91','1 1'],.12,.84,'scale');
      }
    }
  }
}
