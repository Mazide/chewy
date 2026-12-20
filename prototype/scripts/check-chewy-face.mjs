import {chromium} from 'playwright';
import assert from 'node:assert/strict';

const browser=await chromium.launch();
try{
  const page=await browser.newPage({viewport:{width:1110,height:580}});
  const errors=[];
  page.on('pageerror',err=>errors.push(err.message));
  page.setDefaultTimeout(5000);
  await page.goto('http://localhost:6006/iframe.html?id=chewy-face--expressions&viewMode=story');
  const buttons=page.locator('.face-sheet button');
  const head=page.locator('.face-portrait [data-expression]');
  await buttons.first().waitFor();
  assert.equal(await buttons.count(),8);
  await buttons.nth(3).click();
  await page.waitForTimeout(550);
  await page.screenshot({path:'/tmp/chewy-emotions.png',fullPage:true});
  const pose=()=>head.evaluate(el=>el.parentElement.closest('[transform]').getAttribute('transform'));
  const start=await pose();
  await buttons.nth(7).click();
  await page.waitForTimeout(240);
  const mid=await pose();
  await page.waitForTimeout(650);
  assert.notEqual(start,mid);
  assert.notEqual(mid,await pose());
  await page.emulateMedia({reducedMotion:'reduce'});
  for(let i=0;i<4;i++){
    await page.selectOption('select[aria-label="Образ"]',String(i));
    for(let j=0;j<8;j++){
      await buttons.nth(j).click();
      assert.equal(await head.getAttribute('data-expression'),await buttons.nth(j).locator('[data-expression]').getAttribute('data-expression'));
    }
    await page.locator('.face-sheet').screenshot({path:'/tmp/chewy-face-'+i+'.png'});
  }
  await page.setViewportSize({width:390,height:844});
  await page.screenshot({path:'/tmp/chewy-face-phone.png',fullPage:true});
  assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth),390);
  assert.deepEqual(errors,[]);
}finally{await browser.close()}
