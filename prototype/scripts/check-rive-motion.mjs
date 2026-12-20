import {chromium} from 'playwright';
import assert from 'node:assert/strict';

const browser=await chromium.launch();
try{
  const page=await browser.newPage({viewport:{width:390,height:844}});
  const errors=[];
  page.setDefaultTimeout(6500);
  page.on('pageerror',e=>errors.push(e.message));
  const url='http://localhost:6006/iframe.html?id=chewy-motion--lab&viewMode=story';
  await page.goto(url);
  const canvas=page.locator('canvas[data-live=true]');
  await canvas.waitFor();
  const click=name=>page.getByRole('button',{name,exact:true}).click();
  const capture=()=>canvas.evaluate(c=>c.toDataURL());
  const first=await capture();
  const bounding=r=>{
    const url=new URL(r.url());
    return url.searchParams.get('gait')==='2'&&url.searchParams.get('heading')==='100'&&r.ok();
  };
  await page.waitForResponse(bounding);
  await page.waitForTimeout(650);
  await page.screenshot({path:'/tmp/chewy-default.png',fullPage:true});
  await click('Повернуться ко мне');
  await page.waitForTimeout(850);
  await click('Повернуться вправо');
  await page.waitForTimeout(900);
  assert.notEqual(first,await capture());
  await click('Шагать');
  await click('Лесничий');
  await click('Походная шляпа');
  await page.waitForTimeout(430);
  await page.screenshot({path:'/tmp/chewy-rive-phone.png',fullPage:true});
  const frames=new Set();
  for(let i=0;i<12;i++){
    frames.add(await capture());
    await page.waitForTimeout(50);
  }
  assert.ok(frames.size>6);
  await click('Пауза');
  await page.waitForTimeout(150);
  const still=await capture();
  await page.waitForTimeout(180);
  assert.equal(still===await capture(),true);
  await click('Зимний свитер');
  await page.waitForTimeout(150);
  assert.notEqual(still===await capture(),true);
  await click('Продолжить');
  await click('Остановиться');
  await click('Повернуться ко мне');
  await page.waitForTimeout(850);
  assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth),390);
  await click('Вприпрыжку');
  await page.waitForResponse(bounding);
  await page.waitForTimeout(700);
  await page.screenshot({path:'/tmp/chewy-hop-phone.png',fullPage:true});
  await click('Пройтись');
  await page.waitForSelector('canvas[width="1152"]');
  // Locate the character by the centroid of its light pixels, independent of costume.
  const center=()=>canvas.evaluate(c=>{
    const pixels=c.getContext('2d').getImageData(0,0,c.width,c.height).data;
    let x=0,count=0;
    for(let i=0;i<pixels.length;i+=16){
      if(pixels[i]>110){x+=i/4%c.width;count++;}
    }
    return x/count;
  });
  await page.waitForTimeout(550);
  const start=await center();
  await page.waitForResponse(r=>bounding(r)&&Number(new URL(r.url()).searchParams.get("travelX"))>650);
  const middle=await center();
  await page.screenshot({path:'/tmp/chewy-walk-phone.png',fullPage:true});
  await page.getByText('Повторить проход',{exact:true}).waitFor({timeout:11000});
  const end=await center();
  assert.ok(start<320&&middle>start+110&&end>900,[start,middle,end].join(','));
  await click('Крупный план');
  await page.waitForSelector('canvas[width="338"]');
  await page.route('http://127.0.0.1:6017/**',route=>route.abort());
  await page.reload();
  await page.waitForFunction(()=>document.querySelector('video')?.readyState>=2);
  assert.deepEqual(errors,[]);
  console.log('Live Rive, pause, wardrobe, return and fallback passed.');
}finally{await browser.close();}
