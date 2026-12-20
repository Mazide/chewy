// Writes the ground of the 27 stops of the journey for the iOS app: the drawing of
// JourneyBackdrop.jsx under its sky (`.camp-backdrop-base`), one file a stop
// (`journey-stop-<n>`). The grass, the ripples and the mill move in the story by the
// CSS of journey-camp.css; here the same keyframes become SMIL, sampled where they ease,
// so that chewy/chewy/VectorArt.swift plays them. The sky, the birds and what flies in
// the air the app draws itself (JourneyBackdrop.swift).
//
//   node scripts/export-journey-backdrops.mjs [origin] [folder]
//
// Needs the Storybook dev server (`npm run dev`).
import {chromium} from 'playwright';
import assert from 'node:assert/strict';
import {mkdirSync,readdirSync,rmSync,writeFileSync} from 'node:fs';
import {dirname,join,resolve} from 'node:path';
import {fileURLToPath} from 'node:url';

const origin=process.argv[2]||'http://localhost:6006';
const folder=resolve(process.argv[3]||join(dirname(fileURLToPath(import.meta.url)),'../../chewy/chewy/StoryArt/Journey'));
const moving=['journey-grass','journey-ripple','journey-mill'];

const browser=await chromium.launch();
try {
  const page=await browser.newPage();
  const errors=[];
  page.on('pageerror',e=>errors.push(e.message));
  await page.goto(origin+'/iframe.html?id=journey-atlas--stops&viewMode=story');
  await page.waitForSelector('.journey-atlas .camp-backdrop-base');
  const files=await page.evaluate(moving=>{
    const flat=rules=>rules.flatMap(rule=>rule instanceof CSSStyleRule||rule instanceof CSSKeyframesRule||!rule.cssRules?[rule]:flat([...rule.cssRules]));
    const all=flat([...document.styleSheets].flatMap(sheet=>{try{return [...sheet.cssRules];}catch{return [];}}));
    const round=n=>+n.toFixed(4);
    // `cubic-bezier(a, b, c, d)` by bisection on its x.
    const bezier=([a,b,c,d])=>x=>{
      const at=(u,p,q)=>3*(1-u)*(1-u)*u*p+3*(1-u)*u*u*q+u*u*u;
      let low=0,high=1;
      for(let i=0;i<40;i++){const u=(low+high)/2;if(at(u,a,c)<x)low=u;else high=u;}
      return at((low+high)/2,b,d);
    };
    const easing=name=>name==='linear'?{steps:1,f:x=>x}:{steps:12,f:bezier(
      {ease:[.25,.1,.25,1],'ease-in':[.42,0,1,1],'ease-out':[0,0,.58,1],'ease-in-out':[.42,0,.58,1]}[name]??
      name.match(/cubic-bezier\(([^)]+)\)/)[1].split(',').map(Number))};
    const transformOf=text=>{
      if(!text||text==='none')return null;
      const found=/^(translate|rotate|skewX|skewY|scale)\(([^)]*)\)$/.exec(text.trim());
      if(!found)throw new Error('transform '+text);
      return {type:found[1],values:found[2].split(/[\s,]+/).filter(Boolean).map(parseFloat)};
    };
    const identity={translate:[0,0],rotate:[0],skewX:[0],skewY:[0],scale:[1,1]};
    // The keyframes of an animation as SMIL: one element a property, a whole cycle long.
    function smil(cls,element){
      const style=all.find(rule=>rule instanceof CSSStyleRule&&rule.selectorText===`[data-live="true"] .${cls}`)?.style;
      if(!style)throw new Error('no animation for '+cls);
      const frames=all.find(rule=>rule instanceof CSSKeyframesRule&&rule.name===style.animationName);
      if(!frames)throw new Error('no keyframes '+style.animationName);
      assert(style.animationIterationCount==='infinite'&&style.animationDelay==='0s',cls);
      const duration=parseFloat(style.animationDuration);
      const alternate=style.animationDirection==='alternate';
      const ease=easing(style.animationTimingFunction);
      const keys=[...frames.cssRules].flatMap(rule=>rule.keyText.split(',').map(key=>({
        offset:key.trim()==='from'?0:key.trim()==='to'?1:parseFloat(key)/100,
        transform:transformOf(rule.style.transform),opacity:rule.style.opacity===''?null:+rule.style.opacity,
      }))).sort((a,b)=>a.offset-b.offset);
      const out=[];
      for(const property of ['transform','opacity']){
        const given=keys.filter(key=>key[property]!==null);
        if(!given.length)continue;
        const type=property==='transform'?given[0].transform.type:null;
        assert(given.every(key=>property!=='transform'||key.transform.type===type),cls);
        const underlying=property==='transform'?identity[type]:[+(element.getAttribute('opacity')??1)];
        const value=key=>property==='transform'?key.transform.values:[key.opacity];
        const stops=[...given.map(key=>({offset:key.offset,v:value(key)}))];
        if(stops[0].offset>0)stops.unshift({offset:0,v:underlying});
        if(stops.at(-1).offset<1)stops.push({offset:1,v:underlying});
        const sampled=[];
        for(let i=0;i<stops.length-1;i++){
          const [a,b]=[stops[i],stops[i+1]];
          for(let s=0;s<(i===stops.length-2?ease.steps+1:ease.steps);s++){
            const t=s/ease.steps,k=ease.f(t);
            sampled.push({at:a.offset+(b.offset-a.offset)*t,v:a.v.map((x,j)=>x+((b.v[j]??x)-x)*k)});
          }
        }
        const cycle=alternate?[...sampled.map(p=>({at:p.at/2,v:p.v})),...sampled.slice(0,-1).reverse().map(p=>({at:1-p.at/2,v:p.v}))]:sampled;
        const values=cycle.map(p=>p.v.map(round).join(' ')).join(';');
        const times=cycle.map(p=>round(p.at)).join(';');
        const dur=round(alternate?2*duration:duration)+'s';
        out.push(property==='transform'
          ?`<animateTransform attributeName="transform" type="${type}" values="${values}" keyTimes="${times}" dur="${dur}" repeatCount="indefinite"/>`
          :`<animate attributeName="opacity" values="${values}" keyTimes="${times}" dur="${dur}" repeatCount="indefinite"/>`);
      }
      return out.join('');
    }
    const files={};
    for(const link of document.querySelectorAll('.journey-atlas section a')){
      const id=/scene:(stop-\d+)/.exec(decodeURIComponent(link.href))[1];
      const base=link.querySelector('.camp-backdrop-base').cloneNode(true);
      for(const element of [base,...base.querySelectorAll('*')]){
        const classes=[...element.classList];
        const cls=classes.find(c=>moving.includes(c));
        if(cls)element.insertAdjacentHTML('afterbegin',smil(cls,element));
        for(const c of classes)assert(c==='camp-backdrop-base'||moving.includes(c),c);
        element.removeAttribute('class');
      }
      base.setAttribute('xmlns','http://www.w3.org/2000/svg');
      files['journey-'+id]=base.outerHTML.replaceAll('></animateTransform>','/>').replaceAll('></animate>','/>');
    }
    function assert(ok,what){if(!ok)throw new Error('unexpected '+what);}
    return files;
  },moving);
  assert.deepEqual(errors,[]);
  assert.equal(Object.keys(files).length,27);
  mkdirSync(folder,{recursive:true});
  for(const old of readdirSync(folder))if(/^journey-stop-\d+\.svg$/.test(old))rmSync(join(folder,old));
  for(const [name,source] of Object.entries(files)){
    assert.match(source,/^<svg[\s>]/,name);
    assert.doesNotMatch(source,/NaN|undefined|Infinity|class=/,name);
    writeFileSync(join(folder,name+'.svg'),source+'\n');
  }
  console.log(Object.keys(files).length+' stops written to '+folder);
} finally {
  await browser.close();
}
