import {chromium} from 'playwright';
import assert from 'node:assert/strict';
import {mkdirSync,writeFileSync} from 'node:fs';
import {join,dirname} from 'node:path';
import {poses} from '../review/items.js';

const browser=await chromium.launch();
try {
  const page=await browser.newPage();
  const errors=[];
  page.on('pageerror',e=>errors.push(e.message));
  page.on('console',m=>{if(m.type()==='error')errors.push(m.text().slice(0,150))});
  const expected=poses.filter(p=>!p.path.startsWith('icons/')).map(p=>p.path);
  await page.goto((process.argv[2]||'http://localhost:6006')+'/iframe.html?id=style-references--motion&viewMode=story');
  await page.waitForFunction(n=>{
    const objects=[...document.querySelectorAll('[data-motion] object')];
    return objects.length===n && objects.every(el=>el.contentDocument?.documentElement?.pauseAnimations);
  },expected.length);
  await page.getByText('Пауза',{exact:true}).click();
  const drawings=await page.evaluate(()=>Promise.all([...document.querySelectorAll('[data-motion] object')].map(async el=>{
    const svg=el.contentDocument.documentElement;
    function state(t){
      svg.setCurrentTime(t);
      const values=[...svg.querySelectorAll('animate,animateTransform')].map(animation=>{
        const node=animation.parentElement;
        const attr=animation.getAttribute('attributeName');
        if(attr==='transform'){
          const list=node.transform.animVal;
          return Array.from({length:list.numberOfItems},(_,i)=>{
            const {a,b,c,d,e,f}=list.getItem(i).matrix;
            return [a,b,c,d,e,f].map(x=>x.toFixed(3));
          });
        }
        if(attr==='d') return node.getTotalLength().toFixed(2);
        return getComputedStyle(node).getPropertyValue(attr);
      });
      return JSON.stringify(values);
    }
    return {path:el.closest('[data-motion]').dataset.motion,paused:svg.animationsPaused(),
      frames:[0,.51,1.73,2.87,6.5,10.2,12].map(state),source:await (await fetch(el.data)).text()};
  })));
  assert.deepEqual(drawings.map(d=>d.path).sort(),expected.sort());
  for(const {path,paused,frames,source} of drawings){
    assert.ok(paused,path);
    assert.doesNotMatch(source,/NaN|undefined|Infinity/,path);
    assert.ok(new Set(frames).size>1,'Frozen '+path);
    assert.equal(frames[0],frames.at(-1),'Loop seam in '+path);
    if(process.env.CHEWY_SVG_OUT){
      const output=join(process.env.CHEWY_SVG_OUT,path+'.svg');
      mkdirSync(dirname(output),{recursive:true});
      writeFileSync(output,source);
    }
  }
  await page.getByText('Оживить',{exact:true}).click();
  await page.waitForFunction(()=>[...document.querySelectorAll('object')].every(el=>!el.contentDocument.documentElement.animationsPaused()));
  assert.deepEqual(errors,[]);
  console.log(drawings.length+' SVG loops passed');
} finally {
  await browser.close();
}
