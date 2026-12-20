import assert from 'node:assert/strict';
import {chromium} from 'playwright';

const browser=await chromium.launch();
try{
  const page=await browser.newPage({viewport:{width:320,height:720}});
  const errors=[];
  page.on('pageerror',error=>errors.push(error.message));
  await page.goto((process.argv[2]||'http://localhost:6006')+'/iframe.html?id=chewy-poses--wardrobe&viewMode=story');
  await page.waitForSelector('.fitting-row');
  const choices=page.locator('.fitting fieldset');
  const hero=page.locator('.fitting-row figure:nth-child(2) svg');
  const variants=new Set();
  for(const kit of await choices.first().getByRole('button').all()){
    await kit.click();
    for(const [index,hat] of (await choices.last().getByRole('button').all()).entries()){
      await hat.click();
      assert.equal(await hero.locator('[data-layer=shoe]').count(),2);
      assert.equal(await hero.locator('[data-layer=hat]').count(),Number(index>0));
      assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth),320);
      variants.add(await hero.innerHTML());
    }
  }
  assert.equal(variants.size,20);
  await page.getByRole('link',{name:'Посмотреть поворот'}).click();
  await page.waitForSelector('.pivot-stage');
  const turn=page.locator('.pivot-tools button').first();
  const at=(min,max=min)=>page.waitForFunction(([a,b])=>{
    const p=Number(document.querySelector('.pivot-stage').dataset.progress);
    return p>=a&&p<=b;
  },[min,max],{timeout:4000});
  await choices.last().getByRole('button',{name:'Кепка'}).click();
  await page.getByRole('button',{name:'Замедлить'}).click();
  await turn.click();
  await at(.28,.55);
  await turn.click();
  await at(0);
  await page.evaluate(()=>{
    window.samples=[];
    const stage=document.querySelector('.pivot-stage');
    const observer=new MutationObserver(()=>{
      const p=Number(stage.dataset.progress);
      window.samples.push({
        p,eye:stage.querySelector('ellipse').getAttribute('cx'),
        arm:stage.querySelector('[data-layer=top] path').getAttribute('d'),
        foot:stage.querySelector('[data-layer=shoe]').getAttribute('transform'),
      });
      if(p===1)observer.disconnect();
    });
    observer.observe(stage,{attributes:true,attributeFilter:['data-progress']});
  });
  await turn.click();
  await at(1);
  const samples=await page.evaluate(()=>window.samples);
  for(const key of ['eye','arm','foot']){
    assert.ok(new Set(samples.map(item=>item[key])).size>12,key);
  }
  console.log('Distinct rendered positions:',samples.length);
  await page.getByRole('button',{name:'Повтор'}).click();
  await at(.3,.85);
  await page.getByRole('button',{name:'Повтор'}).click();
  await at(0);
  await page.getByRole('button',{name:'Замедлить'}).click();
  await turn.click();
  await at(1);
  assert.equal(await page.locator('[data-layer=hat]').count(),1);
  await page.emulateMedia({reducedMotion:'reduce'});
  await turn.click();
  await at(0);
  assert.equal(await page.locator('.pivot-tools button').last().isDisabled(),true);
  assert.deepEqual(errors,[]);
  console.log('All 20 quarter-view outfits rendered at 320px.');
}finally{await browser.close();}
