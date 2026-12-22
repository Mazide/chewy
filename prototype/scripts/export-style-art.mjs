// Writes the drawings of Chewy Art Style v1 for the iOS app. For each stage of a
// camp piece: the drawing itself (`v1-<piece>-<stage>`), the drawing with its idle
// loops (`-motion`) and the transition into it from the stage before (`-arrive`).
// The same for the pets (`v1-pet-<pet>`), and the menu icons and marks (`v1-icon-<icon>`).
// Maps are exported as stills (`v1-map-<map>`).
// The app draws these files as they are: chewy/chewy/VectorArt.swift.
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
    const {pets,petPath,controls,marks,maps}=await import('/src/core/style-catalog.js');
    const text=url=>decodeURIComponent(url.slice(url.indexOf(',')+1));
    const still=async path=>(await fetch(artUrl(path))).text();
    const out={};
    for(const item of collection){
      for(const [stage,[pose]] of item.stages.entries()){
        const path=item.id+'/'+pose;
        out['v1-'+item.id+'-'+stage]=await still(path);
        out['v1-'+item.id+'-'+stage+'-motion']=text(motionSource(path));
        if(stage)out['v1-'+item.id+'-'+stage+'-arrive']=text(motionSource(path,item.id+'/'+item.stages[stage-1][0]));
      }
    }
    for(const id of Object.keys(pets)){
      out['v1-pet-'+id]=await still(petPath(id));
      out['v1-pet-'+id+'-motion']=text(motionSource(petPath(id)));
    }
    for(const id of Object.keys({...controls,...marks}))out['v1-icon-'+id]=await still('icons/'+id);
    for(const id of Object.keys(maps))out['v1-map-'+id]=await still('maps/'+id);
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
