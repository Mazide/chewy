import assert from 'node:assert/strict';
import { chromium } from 'playwright';
import { JOURNEY_STOPS } from '../src/core/journey-world.js';

const browser=await chromium.launch();
try{
  const page=await browser.newPage({viewport:{width:390,height:844}});
  const errors=[];
  page.on('pageerror',err=>errors.push(err.message));
  const base=process.argv[2]||'http://localhost:6006';
  await page.goto(base+'/iframe.html?id=journey-atlas--stops&viewMode=story');
  await page.waitForSelector('.journey-atlas section a');
  assert.deepEqual(await page.locator('.journey-view').evaluateAll(nodes=>nodes.map(n=>n.getAttribute('aria-label'))), JOURNEY_STOPS.map(s=>s.name));
  await page.getByText('Ночь',{exact:true}).click();
  assert.equal(await page.locator('.journey-view[data-phase=night]').count(),27);
  await page.getByText('Пауза',{exact:true}).click();
  assert.equal(await page.locator('.journey-view[data-live=false]').count(),27);
  const links=await page.locator('.journey-atlas nav a').evaluateAll(nodes=>nodes.map(n=>n.href));
  assert.equal(links.length,8);
  for(const [index,link] of links.entries()){
    const args=new URL(link).searchParams.get('args').replace('motion:false','motion:true');
    const {action,scene}=Object.fromEntries(args.split(';').map(x=>x.split(':')));
    await page.setViewportSize(index%2?{width:320,height:640}:{width:390,height:844});
    await page.goto(base+'/iframe.html?id=chewy--journey-camp&viewMode=story&args='+args);
    await page.waitForSelector(`[data-action="${action}"][data-stop="${scene}"] .journey-view`);
    await page.locator('.sandbox-world-object img').evaluateAll(nodes=>Promise.all(nodes.map(img=>img.decode())));
    // He sleeps out of sight behind the door of the shelter, and takes a while to look out of it.
    const chewy=page.locator('.sandbox-phone .custom-chewy:visible');
    if(action==='sleep')assert.equal(await page.locator('[data-scene-object=workshop] [role=img]').count(),1,action);
    else await chewy.first().waitFor({timeout:5000});
    assert.equal(await chewy.count(),action==='sleep'?0:1,action);
    await page.emulateMedia({reducedMotion:'reduce'});
    assert.equal(await page.locator('.journey-view').evaluate(el=>el.getAnimations({subtree:true}).length),0);
    await page.emulateMedia({reducedMotion:'no-preference'});
  }
  // Exercise live Storybook args, including a change of direction mid-stride.
  await page.setViewportSize({width:390,height:844});
  const open=async args=>{
    await page.goto(base+'/iframe.html?id=chewy--journey-camp&viewMode=story&args='+args);
    await page.waitForSelector('.journey-view');
  };
  const tap=zone=>page.locator('[data-scene-object="'+zone+'"] .journey-hit').click({timeout:3000});
  const arrived=pose=>page.waitForSelector(`[data-action="${pose}"][data-walking=false]`,{timeout:3500});
  const footprint=()=>page.locator('[data-scene-object=fuel],[data-scene-object=garden],[data-scene-object=provisions]')
    .evaluateAll(nodes=>nodes.map(node=>[node.offsetLeft,node.offsetTop,node.offsetWidth]));
  await open('scene:stop-3;phase:day');
  const anchors=await footprint();
  for(const [zone,pose] of [['fuel','warm'],['garden','water'],['provisions','stock'],['pet','pet'],['workshop','peek'],['workshop','idle']]){
    await tap(zone);
    await page.waitForSelector('[data-walking=true] [data-stride]',{timeout:1800});
    await arrived(pose);
    assert.deepEqual(await footprint(),anchors);
  }
  await tap('workshop');
  await page.waitForSelector('[data-walking=true]');
  await tap('garden');
  await arrived('water');
  assert.equal(await page.locator('.custom-chewy:visible').count(),1);
  await page.emulateMedia({reducedMotion:'reduce'});
  await tap('fuel');
  await arrived('warm');
  assert.equal(await page.locator('[data-stride]').count(),0);
  await page.emulateMedia({reducedMotion:'no-preference'});
  await page.setViewportSize({width:320,height:640});
  await open('scene:stop-18;shelter:hammock;phase:day');
  await tap('workshop');
  await arrived('rest');
  await tap('workshop');
  await arrived('idle');
  await open('scene:stop-25;phase:night;motion:false');
  await tap('workshop');
  await arrived('sleep');
  assert.equal(await page.locator('.custom-chewy:visible').count(),0);
  assert.equal(await page.locator('[data-scene-object=workshop] [role=img]').count(),1);
  assert.deepEqual(errors,[]);
  console.log('Journey atlas, eight camp examples, tap transitions, interruption and reduced motion passed');
}finally{await browser.close()}
