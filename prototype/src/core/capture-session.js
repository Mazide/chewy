import { CAMP_DAILY_OBJECTS, dailyCampStages } from './camp-daily-states.js';
import { createId } from './create-id.js';
import { DEMO_MEAL_PHOTOS } from './demo-config.js';
import { demoMealName, mealAssessment, mealReading, snapshotMealAssessment, snapshotUncertainAssessment, snapshotRandomAssessment, validMealAssessment } from './food-assessment.js';

export const CAPTURE_STORAGE_KEY = 'chewy.capture-study.v1';
export const localDayKey = (time = Date.now()) => {
  const date = new Date(time);
  return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}-${String(date.getDate()).padStart(2, '0')}`;
};
export const formatCaptureTime = value => new Date(value).toLocaleTimeString('ru-RU', { hour: '2-digit', minute: '2-digit' });
export const DEFAULT_CAPTURE_DELAY = 20000;
export const CAPTURE_THEMES = {
  science: { label: 'Научная лаборатория', waiting: 'Исследуем твою еду', detail: 'Собираем снимки и детали в одну запись.' },
  alchemy: { label: 'Алхимическая', waiting: 'Колдуем над записью', detail: 'Снимки и детали складываются в запись дня.' },
  computer: { label: 'Компьютерная', waiting: 'Разбираем твою еду', detail: 'Сканер сопоставляет снимки и детали.' },
};
export const CAPTURE_OUTCOMES = {
  success: 'Готовый результат',
  random: 'Случайный тестовый состав',
  notFood: 'Не-еда',
  uncertain: 'Состав неясен',
  offline: 'Нет сети',
  error: 'Ошибка анализа',
  timeout: 'Долго нет ответа',
};

const errorAction = 'Можно повторить с теми же снимками.';
const timeoutAction = 'Можно попробовать ещё раз.';
export const CAPTURE_FAILURE_COPY = {
  offline: { title: 'Нет связи', text: 'Когда появится связь, отправь сохранённые снимки ещё раз.' },
  error: { short: 'Сбой разбора', title: 'Не получилось разобрать', action: errorAction, text: 'Во время разбора произошёл сбой. ' + errorAction },
  timeout: { short: 'Ответ задержался', title: 'Ответ пока не пришёл', action: timeoutAction, text: 'Разбор не ответил вовремя. ' + timeoutAction },
};

const validOutcome = outcome => Object.hasOwn(CAPTURE_OUTCOMES, outcome);
const validFailure = failure => ['offline', 'error', 'timeout'].includes(failure);

const validPhotos = photos => photos === undefined || (Array.isArray(photos) && photos.length > 0
  && photos.every(photo => photo && typeof photo.id === 'string' && typeof photo.imageKey === 'string' && ['camera', 'gallery'].includes(photo.source))
  && new Set(photos.map(photo => photo.id)).size === photos.length);
const validStages = stages => CAMP_DAILY_OBJECTS.every(({ metric, states }) =>
  Number.isInteger(stages?.[metric]) && stages[metric] >= 0 && stages[metric] < states.length);
const validResult = result => typeof result?.name === 'string' && typeof result?.notes === 'string'
  && [0, 1, 2].includes(result?.portion) && validPhotos(result?.photos)
  && (result.assessment === undefined || validMealAssessment(result.assessment));

// Older saved examples have one imageKey. Keep them usable without a destructive reset.
export function capturePhotos(job, result = false) {
  return (result ? job.result?.photos : job.photos) ?? [{ id: `${job.id}-cover`, imageKey: job.imageKey ?? 'meal', source: job.source ?? 'camera' }];
}

// What the rules say about the accepted answer of a task. Without one there is nothing to read.
export function captureReading(job) {
  return job?.result ? mealReading({ ...job.result, imageKey: capturePhotos(job, true)[0].imageKey }) : null;
}

// A response belongs to the submitted attempt, not whichever task happens to be
// open when it arrives. Keeping the envelope separate also models queued replies.
export function prepareCaptureReply(job) {
  if (!job || job.status !== 'processing') return null;
  const outcome = job.mockOutcome ?? 'success';
  if (!validOutcome(outcome)) throw new Error('Invalid capture outcome');
  const reply = { id: job.id, attempt: job.attempt ?? 1, outcome };
  if (validFailure(outcome) || outcome === 'notFood') return reply;
  const photos = capturePhotos(job).map(photo => ({ ...photo }));
  // Extra views of one dish never multiply its contribution.
  const result = { name: job.dishName.trim() || demoMealName(photos[0].imageKey), notes: job.notes.trim(), portion: job.portion, photos };
  return { ...reply, result: { ...result,
    assessment: outcome === 'random' ? snapshotRandomAssessment(`${job.id}:${job.attempt ?? 1}`)
      : (outcome === 'uncertain' ? snapshotUncertainAssessment : snapshotMealAssessment)({ ...result, imageKey: photos[0].imageKey }) } };
}

export function applyCaptureReply(jobs, reply) {
  if (!reply) return jobs;
  const index = jobs.findIndex(job => job.id === reply.id && job.status === 'processing' && (job.attempt ?? 1) === reply.attempt);
  if (index === -1) return jobs;
  if (!validOutcome(reply.outcome)) return jobs;
  let result;
  if (['success', 'uncertain', 'random'].includes(reply.outcome)) {
    // New responses require complete snapshots. Optional photos/assessment are
    // supported only when loading legacy saves, never as a partial new answer.
    // Copy at delivery so mutating a queued envelope cannot change saved state.
    try { result = JSON.parse(JSON.stringify(reply.result)); } catch { return jobs; }
    if (!validResult(result) || !Array.isArray(result.photos) || !validMealAssessment(result.assessment)) return jobs;
  }
  const job = jobs[index];
  // Failures and non-food answers keep an earlier confirmed result intact.
  const next = validFailure(reply.outcome) ? { ...job, status: 'failed', failure: reply.outcome, mockOutcome: reply.outcome, seen: false }
    : reply.outcome === 'notFood' ? { ...job, status: 'notFood', mockOutcome: reply.outcome, seen: false }
    : { ...job, status: 'ready', mockOutcome: reply.outcome, result, seen: false };
  const updated = jobs.map((current, currentIndex) => currentIndex === index ? next : current);
  if (result) {
    // Record the actual transition when this answer lands, including revisions.
    // Later meals and out-of-order replies must not rewrite what this meal did.
    const day = job.dayKey ?? localDayKey(job.createdAt);
    next.campEffect = {
      before: dailyCampStages(captureDay(jobs, day).meals),
      after: dailyCampStages(captureDay(updated, day).meals),
    };
  }
  return updated;
}

export function completeDueCaptures(jobs, now = Date.now()) {
  return jobs.reduce((current, job) => job.status === 'processing' && job.readyAt <= now
    ? applyCaptureReply(current, prepareCaptureReply(job)) : current, jobs);
}

export function cancelCapture(jobs, id) {
  const job = jobs.find(current => current.id === id);
  // A confirmation opened during processing must never delete a finished meal.
  if (!job || !['processing', 'failed', 'notFood'].includes(job.status)) return jobs;
  if (!job.result) return jobs.filter(current => current.id !== id);
  const { failure, mockOutcome, ...previous } = job;
  const photos = capturePhotos(job, true).map(photo => ({ ...photo }));
  // Keep the cancelled attempt number. The next revision must move beyond it,
  // so an old reply cannot match a new revision after cancellation or restart.
  const restored = { ...previous, status: 'ready', seen: true, photos,
    source: photos[0].source, imageKey: photos[0].imageKey,
    dishName: job.result.name, notes: job.result.notes, portion: job.result.portion };
  return jobs.map(current => current.id === id ? restored : current);
}

export function deleteCapture(jobs, id) {
  return jobs.some(job => job.id === id && job.result) ? jobs.filter(job => job.id !== id) : jobs;
}

export function readCaptureSession(storage) {
  const raw = storage.getItem(CAPTURE_STORAGE_KEY);
  if (!raw) return [];
  const parsed = JSON.parse(raw);
  if (parsed.version !== 1 || !Array.isArray(parsed.jobs)) throw new Error('Unsupported capture session');
  validateCaptureJobs(parsed.jobs);
  return completeDueCaptures(parsed.jobs);
}

export function validateCaptureJobs(jobs) {
  const valid = Array.isArray(jobs) && jobs.every(job => job && typeof job.id === 'string' && Number.isFinite(job.createdAt) && Number.isFinite(job.readyAt)
    && ['processing', 'ready', 'failed', 'notFood'].includes(job.status) && Object.hasOwn(CAPTURE_THEMES, job.theme)
    && (job.mockOutcome === undefined || validOutcome(job.mockOutcome))
    && (job.attempt === undefined || (Number.isSafeInteger(job.attempt) && job.attempt > 0))
    && (job.status === 'failed' ? validFailure(job.failure) && (job.mockOutcome === undefined || job.mockOutcome === job.failure) : job.failure === undefined)
    && (job.status !== 'notFood' || job.mockOutcome === undefined || job.mockOutcome === 'notFood')
    && [0, 1, 2].includes(job.portion) && typeof job.notes === 'string' && typeof job.dishName === 'string' && validPhotos(job.photos)
    && (job.campEffect === undefined || (validStages(job.campEffect?.before) && validStages(job.campEffect?.after)))
    && (job.result === null || validResult(job.result)));
  if (!valid) throw new Error('Invalid capture session');
  if (new Set(jobs.map(job => job.id)).size !== jobs.length) throw new Error('Duplicate captures');
}

export function writeCaptureSession(storage, jobs) {
  storage.setItem(CAPTURE_STORAGE_KEY, JSON.stringify({ version: 1, jobs }));
}

/** How many more photos one entry takes. An entry saved with more keeps them; it only cannot grow. */
export const capturePhotoRoom = photos => Math.max(0, DEMO_MEAL_PHOTOS - photos.length);

/** The photos of an entry after new ones arrive: one in place of the replaced photo, or as many as there is room for after the last. */
export function addCapturePhotos(photos, added, replacedId) {
  if (replacedId) return photos.flatMap(photo => photo.id === replacedId ? added.slice(0, 1) : [photo]);
  return [...photos, ...added.slice(0, capturePhotoRoom(photos))];
}

export function createCapture({ source, theme, portion, notes, delay, photos, outcome = 'success' }, now = Date.now()) {
  if (!validPhotos(photos)) throw new Error('Invalid capture photos');
  if (!validOutcome(outcome)) throw new Error('Invalid capture outcome');
  return { id: createId(), createdAt: now, readyAt: now + delay, status: 'processing', mockOutcome: outcome, attempt: 1, seen: false, source, theme, portion, notes, dishName: '', result: null,
    ...(photos ? { photos: photos.map(photo => ({ ...photo })), imageKey: photos[0].imageKey } : {}) };
}

export function reviseCapture(job, { dishName, notes, portion, photos }, delay, now = Date.now(), outcome = 'success') {
  if (!validPhotos(photos)) throw new Error('Invalid capture photos');
  if (!validOutcome(outcome)) throw new Error('Invalid capture outcome');
  const { failure, ...previous } = job;
  return { ...previous, dishName, notes, portion, readyAt: now + delay, status: 'processing', mockOutcome: outcome, attempt: (job.attempt ?? 1) + 1, seen: false,
    result: job.result ? { ...job.result, photos: capturePhotos(job, true).map(photo => ({ ...photo })) } : null,
    ...(photos ? { photos: photos.map(photo => ({ ...photo })), imageKey: photos[0].imageKey } : {}) };
}

export function retryCapture(job, { outcome = 'success', delay }, now = Date.now()) {
  if (job.status !== 'failed') throw new Error('Only failed captures can be retried');
  if (!validOutcome(outcome)) throw new Error('Invalid capture outcome');
  const { failure, ...previous } = job;
  return { ...previous, readyAt: now + delay, status: 'processing', mockOutcome: outcome, attempt: (job.attempt ?? 1) + 1, seen: false };
}

export function captureDay(jobs, date = new Date()) {
  // A saved calendar date is already the entry's identity. Parsing it as a UTC
  // instant would move that date in some browser time zones.
  const dayKey = typeof date === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(date) ? date : localDayKey(date);
  const meals = jobs.filter(job => job.result && (job.dayKey ?? localDayKey(job.createdAt)) === dayKey).map(job => {
    const photos = capturePhotos(job, true);
    const meal = { id: job.id, name: job.result.name, notes:job.result.notes, portion:job.result.portion, imageKey:photos[0].imageKey, photos,
      emoji: { meal: '🥗', breakfast: '🥣', chicken: '🍗', apple: '🍎' }[photos[0].imageKey] ?? '🍽️',
      time: formatCaptureTime(job.createdAt) };
    return { ...meal, assessment: job.result.assessment ?? mealAssessment(meal) };
  });
  return { meals };
}

// Keep tasks visible independently of whether their analysis contributes to the day.
export function captureJournalDay(jobs, now) {
  const day = localDayKey(now);
  const current = [], earlier = [];
  for (const job of [...jobs].reverse()) {
    if ((job.dayKey ?? localDayKey(job.createdAt)) === day) current.push(job);
    else if (job.status !== 'ready' || !job.seen) earlier.push(job);
  }
  return { ...captureDay(jobs, day), current, earlier, now };
}

export function captureAttention(jobs) {
  return jobs.findLast(job => job.status === 'ready' && !job.seen)
    ?? jobs.findLast(job => job.status !== 'ready');
}
