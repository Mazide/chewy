// Rebuild the iOS vector catalogue from the exact Storybook revision, without checking it out.
// Run from the repo with prototype dependencies, Playwright Chromium, Python and rsvg-convert.
import { execFileSync } from 'node:child_process';
import { createRequire } from 'node:module';
import { mkdtempSync, writeFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = dirname(dirname(fileURLToPath(import.meta.url)));
const require = createRequire(join(root, 'prototype/package.json'));
const revision = process.argv[2] || execFileSync('git', ['rev-parse', 'HEAD'], {cwd: root, encoding: 'utf8'}).trim();
const dir = mkdtempSync(join(tmpdir(), 'mirror-vectors-'));
const source = name => execFileSync('git', ['show', revision + ':' + name], {cwd: root, encoding: 'utf8'});
const art = join(root, 'chewy/chewy/StoryArt');
const browser = await require('playwright').chromium.launch();
try {
  for (const name of ['CustomChewy.jsx','ChewyOutfits.jsx','MirrorEyewear.jsx','HatArtwork.jsx','hero-appearance.js','exploration-study.js','ChewyFace.jsx','camp-stride.js']) {
    let code = source('prototype/src/core/' + name);
    if (name === 'CustomChewy.jsx') {
      code = code.replace(/^import masterSvg .*$/m, 'const masterSvg = ' + JSON.stringify(source('content-pipeline/art-review/camp-svg-v1/chewy/chewy.svg')) + ';')
        .replace("import './custom-chewy.css';", '')
        + '\nexport { UpperBody, LowerBody, Footwear, Head, SweaterCollar, FaceDetails };';
    }
    writeFileSync(join(dir, name), code);
  }
  const tabs = source('prototype/src/core/HeroMirror.jsx').match(/const TABS = (\[[\s\S]+?\n\]);/)[1];
  const build = await require('esbuild').build({
    stdin: { contents: `import * as C from './CustomChewy.jsx'; import * as model from './hero-appearance.js';
      import { MirrorEyewear } from './MirrorEyewear.jsx'; import React from 'react';
      import {renderToStaticMarkup} from 'react-dom/server';
      globalThis.art = {...C,...model,MirrorEyewear,tabs:${tabs},
        render: (Component, props) => renderToStaticMarkup(React.createElement(Component, props))};`, resolveDir: dir },
    nodePaths: [join(root,'prototype/node_modules')], bundle: true, jsx: 'automatic', write: false,
    define: {'process.env.NODE_ENV':'"production"'}
  });
  const page = await browser.newPage();
  await page.addScriptTag({content:build.outputFiles[0].text});
  const legacy = JSON.parse(execFileSync('python3',[join(root,'tools/export_mirror_hero.py')]));
  const { pages, options, tabs: categories, defaults } = await page.evaluate(gear => {
    const A = globalThis.art, options = {...A.HERO_OPTIONS};
    options.face = [['freckles','Веснушки'],['moustache','Усы']];
    options.headwear = A.heroHeadwearOptions(['hat-bucket','hat-trail']).map(([id,name])=>[id ?? 'none',name]);
    const defaults = {...A.DEFAULT_HERO_APPEARANCE};
    const pages = {};
    const r = (name,props) => A.render(A[name],props);
    const keys = field => options[field].map(([id]) => id);
    const color = (field,id) => options[field].find(([key])=>key===id)[2];
    const parse = s => new DOMParser().parseFromString(s,'image/svg+xml').documentElement;
    const svg = (body,box='0 0 506 1060') => {
      const [, ,w,h] = box.split(' ');
      return `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="${box}"><g stroke="#24241b" stroke-width="3.8" stroke-linecap="round" stroke-linejoin="round">${body}</g></svg>`;
    };
    const upper = body => svg('<g transform="translate(-1 -6.5)">'+body+'</g>');
    function tile(field,option,look,suffix='') {
      const node = parse(r('MirrorItemArt',{field,option:option==='none' && field==='headwear' ? null : option,appearance:look}));
      pages[['tile',field,option,...(suffix?[suffix]:[])].join('/')] = svg(node.innerHTML,node.getAttribute('viewBox'));
    }
    for (const [id,,icon] of A.tabs) pages['tab/'+id]=svg(`<path d="${icon}" fill="none" stroke="#665c49" stroke-width="1.6"/>`,'0 0 24 24');
    for (const field of ['hair','eyewear','headwear','shoes']) for (const id of keys(field)) tile(field,id,defaults);
    for (const skin of keys('skin')) {
      for (const base of keys('base')) tile('base',base,{...defaults,skin},skin);
      for (const hair of keys('hair')) for (const hatted of [false,true]) {
        const look = {...defaults,skin,hair};
        const head = parse(r('Head',{look,skin:color('skin',skin),headwearId:hatted?'hat-cap':null}));
        const defs = head.querySelector('defs')?.outerHTML ?? '';
        const shapes = [...head.children].filter(n=>n.tagName!=='defs');
        // The collar is between the neck and the front hair. Keep the original hair clip on both sides.
        // The gaze groups the eyes and the smile with the marks and glasses that move with it.
        if (shapes.length !== (hatted ? 5 : 4) || !shapes[3].classList.contains('chewy-gaze')) throw Error('Head layer order changed');
        const key = [hair,skin,hatted?'hat':'bare'].join('/');
        pages['neck/'+key] = upper(defs+shapes.slice(0,2).map(n=>n.outerHTML).join(''));
        const frontHair = shapes[2], [eyes, smile] = [...shapes[3].children];
        if (!eyes.classList.contains('custom-chewy-eyes')) throw Error('Missing independent eye layer');
        pages['fringe/'+key] = upper(defs + frontHair.outerHTML);
        pages['eyes/'+skin] = upper(eyes.outerHTML);
        pages['smile/'+skin] = upper(smile.outerHTML);
      }
    }
    for (const id of keys('headwear').filter(id=>id!=='none')) {
      const node = parse(r('Head',{look:defaults,skin:color('skin','peach'),headwearId:id}));
      pages['hat/'+id] = upper(node.lastElementChild.outerHTML);
    }
    for (const id of keys('eyewear').filter(id=>id!=='none')) pages['glasses/'+id] = upper(r('MirrorEyewear',{style:id}));
    for (const dark of [false,true]) for (const detail of keys('face')) {
      pages['detail/'+detail+'/'+dark] = upper(r('FaceDetails',{[detail]:true,darkSkin:dark}));
      tile('face',detail,{...defaults,skin:dark?'deep':'peach'},String(dark));
    }
    for (const base of keys('base')) for (const topStyle of keys('topStyle')) for (const shirt of keys('shirt')) {
      const look={...defaults,base,topStyle,shirt}, fabric=color('shirt',shirt);
      pages[['upper',topStyle,base,shirt].join('/')] = upper(r('UpperBody',{look,fabric}));
      // Without sleeves and hands, for arms that do something: JourneyLife.jsx draws them.
      pages[['torso',topStyle,base,shirt].join('/')] = upper(r('UpperBody',{look,fabric,customArms:()=>null}));
      tile('topStyle',topStyle,look,base+'/'+shirt);
    }
    for (const shirt of keys('shirt')) pages['collar/'+shirt] = upper(r('SweaterCollar',{fabric:color('shirt',shirt)}));
    for (const base of keys('base')) for (const skin of keys('skin')) {
      const node = parse(r('UpperBody',{look:{...defaults,base},skin:color('skin',skin),fabric:'#ffffff'}));
      const hands = [...node.children].slice(-2);
      if (!hands.every(g=>g.tagName==='g' && g.children.length===3)) throw Error('Hand layer order changed');
      node.replaceChildren(...hands);
      pages['hands/'+base+'/'+skin] = upper(node.outerHTML);
    }
    for (const bottomStyle of keys('bottomStyle')) for (const trousers of keys('trousers')) for (const low of [false,true]) {
      const look={...defaults,bottomStyle,trousers,shoes:low?'sneakers':'wraps'};
      tile('bottomStyle',bottomStyle,look,trousers+'/'+low);
      for (const skin of bottomStyle==='shorts'?keys('skin'):['peach']) {
        pages[['lower',bottomStyle,trousers,low,skin].join('/')] = svg(r('LowerBody',{look,color:color('trousers',trousers),skin:color('skin',skin)}));
      }
    }
    for (const shoes of keys('shoes')) pages['shoes/'+shoes] = svg(r('Footwear',{shoes}));
    for (const [part,box] of [['top','18 350 473 294'],['bottom','99 545 319 448'],['shoes','57 869 155 164']]) {
      pages['trail/'+part] = part==='top'?upper(gear[part]):svg(gear[part]);
      pages['tile/trail/'+part] = svg(gear[part],box);
    }
    pages.stick=upper('<g transform="translate(382 552) rotate(-20.626)">'+gear.stick+'</g>');
    return {pages, options, tabs:A.tabs.map(([id,name])=>[id,name]),defaults};
  },legacy);
  if (process.env.MIRROR_PAGES) writeFileSync(process.env.MIRROR_PAGES, JSON.stringify(pages));
  const files=[], ids=new Map(), index={};
  for (const [key,svg] of Object.entries(pages)) {
    if (!ids.has(svg)) {
      const file = join(dir, files.length + '.svg');
      writeFileSync(file, svg);
      files.push(file);
      ids.set(svg, files.length);
    }
    index[key]=ids.get(svg);
  }
  execFileSync('rsvg-convert',['--dpi-x','72','--dpi-y','72','--format','pdf','-o',join(art,'MirrorLayers.pdf'),...files],{env:{...process.env,SOURCE_DATE_EPOCH:'0'}});
  writeFileSync(join(art,'MirrorCatalog.json'),JSON.stringify({revision,options,categories,defaults:Object.fromEntries(Object.entries(defaults).map(([k,v])=>[k,String(v)])),pages:index},null,2)+'\n');
  console.log(files.length+' vector pages, '+Object.keys(index).length+' named drawings');
} finally {
  await browser.close();
  rmSync(dir, {recursive: true, force: true});
}
