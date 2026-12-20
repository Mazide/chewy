import {collection} from "./style-series.js";
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { CAMP_ART } from './camp-art.js';

const read = name => readFileSync(new URL('../../../content-pipeline/art-review/chewy-style-v1/' + name + '.svg', import.meta.url), 'utf8');
import {supplyArt} from './supply-art.js';
const [basket]=supplyArt;
test('each camp skin has three different poses sharing an artboard and the Chewy ink', () => {
  for (const {id, poses} of collection) {
    const drawings = poses.map(pose => read(id + '/' + pose));
    assert.equal(new Set(drawings).size, 3, id);
    assert.equal(new Set(drawings.map(svg => svg.match(/viewBox="([^"]+)"/)[1])).size, 1, id);
    for (const svg of drawings) {
      assert.match(svg, /stroke="#24241b"/i, id);
      assert.doesNotMatch(svg, /<image|<filter/, id);
      if (id !== 'firefly-jar') assert.doesNotMatch(svg,/Gradient/,id);
    }
  }
});
test('basket keeps its shape while nuts and then oil appear', () => {
  const drawings = basket.poses.map(pose => read(basket.id + '/' + pose));
  for (const part of ['handle', 'willow']) {
    const group = new RegExp('<g id="' + part + '">[^]*?</g>');
    assert.equal(new Set(drawings.map(svg => svg.match(group)[0])).size, 1);
  }
  assert.deepEqual(drawings.map(svg => svg.includes('id="nuts"')), [false,true,true]);
  assert.deepEqual(drawings.map(svg => svg.includes('id="oil"')), [false,false,true]);
});

import { pets,petPath,controls } from './style-catalog.js';
import { poses } from '../../review/items.js';

test('the review catalogue maps every drawing to one editable SVG', () => {
  const paths = poses.map(pose=>pose.path);
  assert.equal(new Set(paths).size,paths.length);
  const expected = [
    ...collection.flatMap(item=>item.poses.map(name=>item.id+'/'+name)),
    ...Object.keys(pets).map(petPath), ...Object.keys(controls).map(id=>'icons/'+id),
  ];
  assert.deepEqual(paths.sort(),expected.sort());
  for (const path of paths) {
    const svg = read(path);
    assert.match(svg,/stroke="#24241b"/i,path);
    assert.doesNotMatch(svg,/<image|<filter/i,path);
    for (const [,ref] of svg.matchAll(/url\(#([^)]+)\)/g)) {
      assert.equal(path.split('/')[0],'firefly-jar');
      assert.ok(svg.includes('<radialGradient id="'+ref+'"'),path);
    }
  }
});

test('the four approved studies are used unmodified at full progress', () => {
  for (const id of ['branch-hut','tomato-bed','kettle-fire','rabbit']) {
    const reference = readFileSync(new URL('../../../content-pipeline/art-review/in-progress/style-four/'+id+'.svg', import.meta.url),'utf8');
    const path = id==='rabbit' ? petPath(id) : id+'/'+CAMP_ART.find(item=>item.id===id).poses[2];
    assert.equal(read(path), reference, id);
  }
});

test('stages keep each drawing anchored and use distinct component IDs', () => {
  const anchors = {tipi:"poles",hammock:"posts",strawberries:"soil",sunflowers:"soil",'branch-hut':'front','tomato-bed':'stake','kettle-fire':'stand',
    'paper-lantern':'stand','tripod-pot':'tripod','vegetable-spit':'supports','flatbread-hearth':'plate'};
  for (const {id,poses} of collection) {
    const drawings=poses.map(pose=>read(id+'/'+pose));
    for (const svg of drawings) {
      const ids = [...svg.matchAll(/ id="([^"]+)"/g)].map(m=>m[1]);
      assert.equal(new Set(ids).size,ids.length,id);
      assert.match(svg,/<svg[^>]+width="[^"]+"[^>]*height=/,id);
    }
    if (anchors[id]) {
      const anchor = new RegExp('<g id="'+anchors[id]+'"[^]*?</g>');
      const frames = drawings.map(svg=>svg.match(anchor)?.[0]);
      assert.ok(frames.every(Boolean),id);
      assert.equal(new Set(frames).size,1,id);
    }
  }
});

import {scenes} from './style-catalog.js';
test('landscape colours change without moving the sky and ground masks', () => {
  const geometry = svg => svg.replace(/#[0-9a-f]{6}/gi,'#color');
  for (const id of Object.keys(scenes)) for (const layer of id==='01-lake'?['']:['','details/']) {
    const file='backgrounds/'+layer+id;
    const original=readFileSync(new URL('../../../content-pipeline/art-review/camp-svg-v1/'+file+'.svg',import.meta.url),'utf8');
    assert.ok(geometry(original)===geometry(read(file)),file);
    if (!layer) assert.ok(original!==read(file),id);
  }
});
