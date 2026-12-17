import {chromium} from 'playwright';
import {spawn} from 'node:child_process';
import {mkdtempSync,readFileSync,readdirSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import assert from 'node:assert/strict';

const dir=mkdtempSync(join(tmpdir(),'chewy-review-'));
const server=spawn(process.execPath,['scripts/motion-review.mjs','--test'],{
  env:{...process.env,CHEWY_TEST_DIR:dir},stdio:['ignore','pipe','inherit']
});
let browser;
try{
  await new Promise((resolve,reject)=>{
    server.stdout.on('data',buf=>{if(buf.toString().includes('16010'))resolve()});
    server.once('exit',()=>reject(Error('Review server failed to start')));
  });
  browser=await chromium.launch();
  const page=await browser.newPage({viewport:{width:1360,height:875}});
  page.setDefaultTimeout(5000);
  const click=text=>page.getByText(text,{exact:true}).first().click();
  await page.goto('http://127.0.0.1:16010');
  await click('Ⅱ Пауза');
  await page.locator('input').fill('2.5');
  await click('+ Отметить момент');
  await page.locator('textarea').first().fill('Тест дыма');
  await page.locator('.actions .approve').nth(1).click();
  await click('Корзинка');
  await page.locator('textarea').last().fill('Проверка масла');
  await page.reload();
  await click('Партия · 3');
  await click('Сохранить партию в проект');
  await page.getByText('Партия сохранена в проекте.').waitFor();
  const files=readdirSync(dir);
  assert.equal(files.length,1);
  const {cards}=JSON.parse(readFileSync(join(dir,files[0]),'utf8'));
  assert.deepEqual(cards.map(c=>[c.path,c.decision,c.time]),[
    ['campfire/01-embers','revise',2.5],['campfire/02-kindling','approve',null],['provisions-basket/03-full','revise',null]
  ]);
  await page.reload();
  await click('История');
  await click('Костёр · Тлеющие угли');
  await page.getByText('2.5 с',{exact:true}).first().waitFor();
  await page.setViewportSize({width:375,height:800});
  assert.ok(await page.evaluate(()=>document.body.scrollWidth<=375));
  await click('Правки');
  await click('Проверить партию →');
  assert.ok(await page.getByText('Сохранить партию в проект').isDisabled());
  console.log('Review draft, submit, history, timestamp and validation passed');
}finally{
  await browser?.close();
  server.kill();
  rmSync(dir,{recursive:true,force:true});
}
