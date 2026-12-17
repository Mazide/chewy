import {chromium} from 'playwright';
import assert from 'node:assert/strict';
import {mkdirSync,writeFileSync} from 'node:fs';
import {join,dirname} from 'node:path';
import {poses} from '../review/items.js';
import {transitionDuration} from '../src/core/stage-transition.js';

const browser=await chromium.launch();
try {
  const page=await browser.newPage({reducedMotion:'reduce'});
  const errors=[];
  page.on('pageerror',e=>errors.push(e.message));
  page.on('console',m=>{if(m.type()==='error')errors.push(m.text().slice(0,180))});
  const expected=poses.filter(p=>p.stage>0).map(p=>p.path);
  await page.goto((process.argv[2]||'http://localhost:6006')+'/iframe.html?id=style-references--transitions&viewMode=story');
  await page.waitForFunction(n=>{
    const objects=[...document.querySelectorAll('[data-transition] object')];
    return objects.length===n && objects.every(el=>el.contentDocument?.documentElement?.animationsPaused?.());
  },expected.length);
  const slider=page.getByRole('slider');
  await slider.fill('0.68');
  const drawings=await page.evaluate(()=>Promise.all([...document.querySelectorAll('[data-transition] object')].map(async el=>{
    const svg=el.contentDocument.documentElement;
    const tracks=[...svg.querySelectorAll('[repeatCount="1"]')];
    const time=svg.getCurrentTime();
    function sample(t){
      svg.setCurrentTime(t);
      return tracks.map(track=>{
        const node=track.parentElement;
        const attr=track.getAttribute('attributeName');
        return attr==='d'?node.getTotalLength():getComputedStyle(node).getPropertyValue(attr);
      }).join('|');
    }
    const active=sample(0)!==sample(time);
    return {path:el.closest('article').dataset.transition,source:await(await fetch(el.data)).text(),
      time,durations:tracks.map(node=>node.getSimpleDuration()),
      ids:[...svg.querySelectorAll('[id]')].map(node=>node.id),
      active};
  })));
  assert.deepEqual(drawings.map(d=>d.path).sort(),expected.sort());
  for(const {path,source,time,durations,ids,active} of drawings){
    assert.ok(Math.abs(time-.68)<.01,path);
    assert.equal(ids.length,new Set(ids).size,path);
    assert.ok(active && Math.max(...durations)<=transitionDuration,path);
    assert.doesNotMatch(source,/NaN|undefined|Infinity/,path);
    if(process.env.CHEWY_TRANSITIONS_OUT){
      const file=join(process.env.CHEWY_TRANSITIONS_OUT,path+'.svg');
      mkdirSync(dirname(file),{recursive:true});
      writeFileSync(file,source);
    }
  }
  await slider.fill('2');
  await page.getByText('Замедлить',{exact:true}).click();
  await page.getByText('Сначала',{exact:true}).click();
  await page.waitForFunction(()=>Number(document.querySelector('input').value)<1);
  await page.getByText('Пауза',{exact:true}).click();
  assert.deepEqual(errors,[]);
  console.log(expected.length+' stage transitions passed');
}finally{await browser.close();}
