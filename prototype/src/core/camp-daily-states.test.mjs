import test from 'node:test';
import assert from 'node:assert/strict';
import { createCapture, prepareCaptureReply, applyCaptureReply, captureDay, captureJournalDay, captureAttention, reviseCapture, validateCaptureJobs, deleteCapture } from './capture-session.js';
import { dailyCampStages } from './camp-daily-states.js';
import { createCampSupplyMoment } from './camp-supply-metaphors.js';

const empty = { protein: 0, carbs: 0, fats: 0, plants: 0 };
test('a chosen camp object comes from this meal and keeps its own stage', () => {
  const meal = { name: 'Овсянка с ягодами', imageKey: 'breakfast', notes: '', portion: 1, dayKey: '2026-11-30' };
  const after = { ...empty, carbs: 1 };
  const moment = createCampSupplyMoment(meal, { before: empty, after }, after, 'plants');
  assert.equal(moment.metric, 'plants'); assert.equal(moment.dayKey, meal.dayKey);
  assert.equal(moment.stage, 0); assert.equal(moment.changed, false); assert.equal(moment.requested, true);
  assert.equal(createCampSupplyMoment(meal, { before: empty, after }, after, 'protein'), null);
  const stale = createCampSupplyMoment(meal, { before: empty, after }, { ...after, plants: 1 }, 'plants');
  assert.equal(stale.stage, null); assert.equal(stale.changed, false);
});
test('the camp highlights a real stage change even when another ingredient contributed more', () => {
  const meal = { name: 'Овсянка с ягодами', imageKey: 'breakfast', notes: '', portion: 1 };
  const before = { ...empty, plants: 2 }, after = { ...before, carbs: 1 };
  const moment = createCampSupplyMoment(meal, { before, after }, after);
  assert.equal(moment.metric, 'carbs'); assert.equal(moment.beforeStage, 0); assert.equal(moment.stage, 1); assert.equal(moment.changed, true);
  const steady = createCampSupplyMoment(meal, { before, after: before }, before);
  assert.equal(steady.metric, 'plants'); assert.equal(steady.beforeStage, 2); assert.equal(steady.stage, 2); assert.equal(steady.changed, false);
});

test('opening an earlier meal cannot announce a stale or unknown camp stage', () => {
  const meal = { name: 'Курица с картофелем', imageKey: 'chicken', notes: '', portion: 1 };
  const after = { ...empty, protein: 1 };
  const old = createCampSupplyMoment(meal, { before: empty, after }, { ...after, protein: 2 });
  assert.equal(old.metric, 'protein'); assert.equal(old.beforeStage, null); assert.equal(old.stage, null); assert.equal(old.changed, false);
  assert.equal(createCampSupplyMoment(meal).stage, null);
});
const now = new Date(2026, 10, 6, 12).getTime();
const capture = id => ({ ...createCapture({ source:'camera', theme:'science', portion:1, notes:'', delay:20000, outcome:'random', photos:[{id:'cover',imageKey:'meal',source:'camera'}] },now), id });

test('saved mock analyses drive three camp states without rerolls, duplicate contributions or next-day leakage', () => {
  const variants = new Set();
  for(let run=0;run<30;run++) {
    let jobs=[], previous=empty;
    for(let index=0;index<3;index++) {
      const job=capture(`camp-${run}-${index}`);
      jobs.push(job);
      assert.deepEqual(dailyCampStages(captureDay(jobs,now).meals),previous,'pending analysis contributes nothing');
      const reply=prepareCaptureReply(job);
      assert.deepEqual(prepareCaptureReply(job),reply,'same submitted attempt has one answer');
      jobs=applyCaptureReply(jobs,reply);
      validateCaptureJobs(jobs);
      assert.strictEqual(applyCaptureReply(jobs,reply),jobs,'late duplicate is ignored');
      const stages=dailyCampStages(captureDay(jobs,now).meals);
      for(const metric of Object.keys(empty)) assert.ok(stages[metric]>=previous[metric]);
      if(index===0) { assert.ok(Object.values(stages).includes(0)); assert.ok(Object.values(stages).includes(1)); }
      previous=stages;
      variants.add(JSON.stringify(reply.result.assessment.supplies));
    }
    assert.ok(Object.values(previous).includes(2),'three meals visibly reach the full sample');
    const restored=JSON.parse(JSON.stringify(jobs));
    assert.deepEqual(dailyCampStages(captureDay(restored,now).meals),previous);
    assert.deepEqual(dailyCampStages(captureDay(restored,now+86400000).meals),empty);
    let deleted=restored; for(const job of restored) deleted=deleteCapture(deleted,job.id);
    assert.deepEqual(dailyCampStages(captureDay(deleted,now).meals),empty);
    assert.deepEqual(dailyCampStages(captureDay(restored,now).meals),previous,'history is unchanged');
  }
  assert.ok(variants.size>20,'separate entries get varied compositions');
});

test('a meal keeps its actual camp transition through later meals, out-of-order answers and revisions', () => {
  const dish = (id, imageKey) => createCapture({ source:'gallery', theme:'science', portion:1, notes:'', delay:20000,
    photos:[{ id, imageKey, source:'gallery' }] }, now);
  const chicken = dish('dinner', 'chicken');
  const first = dish('breakfast-1', 'breakfast');
  const second = dish('breakfast-2', 'breakfast');
  let jobs = [chicken, first, second];
  const deliver = job => { jobs = applyCaptureReply(jobs, prepareCaptureReply(job)); };
  deliver(chicken);
  deliver(second);
  const breakfastEffect = jobs[2].campEffect;
  assert.deepEqual(breakfastEffect, {
    before: { ...empty, protein:1 },
    after: { ...empty, protein:1, carbs:1, plants:1 },
  });
  assert.equal(captureAttention(jobs).id, second.id);
  deliver(first);
  assert.deepEqual(jobs[1].campEffect, {
    before: breakfastEffect.after,
    after: { ...empty, protein:1, carbs:1, plants:2 },
  });
  assert.deepEqual(jobs[2].campEffect, breakfastEffect);
  jobs[1] = reviseCapture(jobs[1], { dishName:'Курица с картофелем', portion:2, notes:'', photos:chicken.photos }, 20000, now);
  deliver(jobs[1]);
  assert.deepEqual(jobs[1].campEffect, {
    before: { ...empty, protein:1, carbs:1, plants:2 },
    after: { ...empty, protein:2, carbs:1, plants:1 },
  });
  assert.deepEqual(jobs[2].campEffect, breakfastEffect);
  validateCaptureJobs(JSON.parse(JSON.stringify(jobs)));
  const legacy = { ...jobs[0] };
  delete legacy.campEffect;
  validateCaptureJobs([legacy]);
  assert.throws(() => validateCaptureJobs([{ ...legacy, campEffect: { before: empty } }]));
});

test('the diary lists each task once and a pending meal cannot hide an unread result', () => {
  const pending = capture('pending');
  const failed = applyCaptureReply([capture('failed')], { id:'failed', attempt:1, outcome:'offline' })[0];
  const ready = applyCaptureReply([capture('ready')], prepareCaptureReply(capture('ready')))[0];
  const earlier = { ...ready, id:'late', dayKey:'2026-11-05' };
  const jobs = [earlier, ready, failed, pending];
  const day = captureJournalDay(jobs, now);
  assert.deepEqual(day.current.map(job => job.id), ['pending', 'failed', 'ready']);
  assert.deepEqual(day.earlier.map(job => job.id), ['late']);
  assert.deepEqual(day.meals.map(meal => meal.id), ['ready']);
  assert.equal(captureAttention(jobs).id, 'ready');
  assert.deepEqual(captureJournalDay([{ ...earlier, seen:true }], now).earlier, []);
});
