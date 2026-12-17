import assert from 'node:assert/strict';
import { chromium } from 'playwright';

const url = (process.argv[2] || 'http://localhost:6006') + '/iframe.html?id=chewy--style-camp-v-1&viewMode=story';
const browser = await chromium.launch();
try {
  const page = await browser.newPage({viewport:{width:390,height:844}});
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  page.setDefaultTimeout(8000);
  async function open(args) {
    console.log(args);
    await page.goto(url + '&args=' + args);
    await page.waitForSelector('.art-v1 [alt="Ёжик"]').catch(async e => { console.log((await page.locator("body").innerText()).slice(0,800),errors); throw e; });
    await page.locator('.art-v1 .sandbox-world-object > img').evaluateAll(async images => {
      if (images.length !== 5) throw Error('Missing art');
      await Promise.all(images.map(image => image.decode()));
    });
  }
  const fire = page.locator('.art-v1 [data-scene-object="fuel"] > img');
  const moving = async () => fire.evaluate(img => decodeURIComponent(img.src).includes('<animate '));
  await open('stage:2');
  assert.equal(await moving(), true);
  const a = await fire.screenshot();
  await page.waitForTimeout(280);
  assert.ok(!a.equals(await fire.screenshot()), 'Flame stays frozen');
  await page.emulateMedia({reducedMotion:'reduce'});
  await page.waitForFunction(() => !decodeURIComponent(document.querySelector('.art-v1 [data-scene-object="fuel"] > img').src).includes('<animate '));
  await page.emulateMedia({reducedMotion:'no-preference'});
  await open('stage:2;motion:false');
  assert.equal(await moving(), false);
  for (const args of ['stage:0','stage:1','shelter:wagon;fire:tripod-pot;garden:tomato-bed;light:firefly-jar',
    'shelter:branch-hut;fire:kettle-fire;garden:lettuce-bed;light:paper-lantern','fire:vegetable-spit;light:lantern','fire:flatbread-hearth']) {
    await open(args);
    assert.equal(await moving(), true, args);
  }
  assert.deepEqual(errors, []);
  console.log('Camp SVG motion checks passed');
} finally {
  await browser.close();
}
