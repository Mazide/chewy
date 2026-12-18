// Writes the drawings of Chewy Art Style v1 for the iOS app: each stage of a camp
// piece with its idle loops, the transition into the stage from the one before,
// the pets and the menu icons. The app plays these files as they are.
//
//   node scripts/export-style-art.mjs [origin] [folder]
//
// Needs the Storybook dev server (`npm run dev`): the drawings are built by the
// same module that animates them in the stories.
import {chromium} from 'playwright';
import assert from 'node:assert/strict';
import {mkdirSync,readdirSync,rmSync,writeFileSync} from 'node:fs';
import {dirname,join,resolve} from 'node:path';
import {fileURLToPath} from 'node:url';

const origin=process.argv[2]||'http://localhost:6006';
const folder=resolve(process.argv[3]||join(dirname(fileURLToPath(import.meta.url)),'../../chewy/chewy/StoryArt/StyleV1'));

const browser=await chromium.launch();
try {
  const page=await browser.newPage();
  const errors=[];
  page.on('pageerror',e=>errors.push(e.message));
  await page.goto(origin+'/iframe.html?id=style-references--motion&viewMode=story');
  await page.waitForSelector('[data-motion]');
  const files=await page.evaluate(async()=>{
    const {motionSource}=await import('/src/core/StyleMotion.jsx');
    const {collection,artUrl}=await import('/src/core/chewy-style.js');
    const {pets,petPath,controls}=await import('/src/core/style-catalog.js');
    const text=url=>decodeURIComponent(url.slice(url.indexOf(',')+1));
    const out={};
    for(const item of collection){
      item.stages.forEach(([pose],stage)=>{
        const path=item.id+'/'+pose;
        out['v1-'+item.id+'-'+stage]=text(motionSource(path));
        if(stage)out['v1-'+item.id+'-'+stage+'-arrive']=text(motionSource(path,item.id+'/'+item.stages[stage-1][0]));
      });
    }
    for(const id of Object.keys(pets))out['v1-pet-'+id]=text(motionSource(petPath(id)));
    for(const id of Object.keys(controls))out['v1-icon-'+id]=await (await fetch(artUrl('icons/'+id))).text();
    return out;
  });
  assert.deepEqual(errors,[]);
  mkdirSync(folder,{recursive:true});
  for(const old of readdirSync(folder))if(/^v1-.*\.svg$/.test(old))rmSync(join(folder,old));
  for(const [name,source] of Object.entries(files)){
    assert.match(source,/<svg[\s>]/,name);
    assert.doesNotMatch(source,/NaN|undefined|Infinity/,name);
    writeFileSync(join(folder,name+'.svg'),source.endsWith('\n')?source:source+'\n');
  }
  console.log(Object.keys(files).length+' drawings written to '+folder);
} finally {
  await browser.close();
}
