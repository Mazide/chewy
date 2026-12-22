import { EntryPage, Lens } from './CapturePages.jsx';
import { Mark } from './RecordPage.jsx';
import { createId } from './create-id.js';
import { useContext, useEffect, useId, useRef, useState } from 'react';
import { SANDBOX_DEVICES } from './sandbox-scene-layout.js';
import { CampSandbox } from './CampSandbox.jsx';
import { createCampSupplyMoment } from './camp-supply-metaphors.js';
import { MealRecord } from './MealRecord.jsx';
import { MealFoodAssessment } from './FoodAssessment.jsx';
import { SavedMealAlbum } from './SavedMealAlbum.jsx';
import { CAPTURE_THEMES, CAPTURE_OUTCOMES, DEFAULT_CAPTURE_DELAY, localDayKey, captureAttention, captureJournalDay, addCapturePhotos, capturePhotoRoom, capturePhotos, captureReading, completeDueCaptures, createCapture, formatCaptureTime, reviseCapture } from './capture-session.js';
import { createDemoSession, sessionWithJobs, SESSION_WRITE_ERROR, WORKBENCH_STORAGE_KEY } from './demo-session.js';
import { effectiveMultiplier } from './demo-rewards.js';
import { dailyCampContributions } from './food-assessment.js';
import { dailyCampStages } from './camp-daily-states.js';
import { HeroState } from './HeroState.jsx';
import { formatJourneyDay } from './journey-history.js';
import { resolveHeroState } from './hero-state.js';
import { RewardWallet, RewardReceipt } from './RewardWallet.jsx';
import { useDemoSession } from './use-demo-session.js';
import './add-food-canvas.css';
import { StudyContentContext } from './StudyMedia.jsx';
import { captureEntryTitle, samplePhoto } from './study-content.js';
import { CaptureFinder, CaptureIcon } from './CaptureInstrument.jsx';
import { CaptureDetails, CaptureGallery, CapturePhotoStrip, Portions } from './CapturePhotoSet.jsx';
import { CaptureProcessing } from './CaptureProcessing.jsx';
import { CaptureConfirmation } from './CaptureConfirmation.jsx';
import { CaptureNotice } from './CaptureNotice.jsx';
import { CapturePhotoFlight } from './CapturePhotoFlight.jsx';
import { moveCapturePhoto } from './capture-motion.js';
import { DEMO_MEAL_PHOTOS } from './demo-config.js';
import './capture-flow.css';
import './result-journal.css';

export function AddFoodCanvas({ compact = false, appLayout = false, previewArt, journeyStep = 0, firstDayGuide = false, cameraPermission, onCameraPermissionChange, initialView, initialJobId, initialConfirmed = false, initialMetric, deviceOverride, onCamp, onBackToJournal, onLocateInCamp, sessionStore, returnLabel = 'В лагерь', dayPhase = 'day', themeOverride, outcomeOverride, cameraAccessOverride, previewSample = 'meal', previewDishName, previewNotes = 'Соус отдельно', pausePreview = false }) {
  const content = useContext(StudyContentContext);
  const fixture = ['waiting', 'result', 'offline', 'notFood', 'uncertain'].includes(initialView) && !initialJobId;
  const [initialSession] = useState(() => {
    if (!fixture) return createDemoSession();
    const job = createCapture({ source:'camera', theme:'science', portion:1, notes:previewNotes, delay:20000, outcome:['offline', 'notFood', 'uncertain'].includes(initialView) ? initialView : 'success' });
    job.imageKey = previewSample; job.dishName = previewDishName || samplePhoto(previewSample).name;
    return sessionWithJobs(createDemoSession(), ['result', 'offline', 'notFood', 'uncertain'].includes(initialView) ? completeDueCaptures([job], Infinity) : [job]);
  });
  const { store, session, hero, error } = useDemoSession({
    store: fixture ? undefined : sessionStore,
    storage: !fixture && !sessionStore ? () => window.localStorage : undefined,
    storageKey: WORKBENCH_STORAGE_KEY,
    initialSession,
    paused: fixture && pausePreview && initialView === 'waiting',
  });
  const jobs = session.jobs;
  const heroState = resolveHeroState({ ...hero, phase: dayPhase, now: store.now() });
  const draftEntry = useRef(null);
  const [newAward, setNewAward] = useState(null);
  const shotLock = useRef(false);
  const workbench = useRef(null);
  const [photoFlight, setPhotoFlight] = useState(null);
  const [view, setView] = useState(initialView ? ['waiting', 'result', 'offline', 'notFood', 'uncertain'].includes(initialView) ? 'analysis' : initialView === 'cameraDenied' ? 'camera' : initialView : jobs.length ? 'camp' : 'camera');
  const [selectedId, setSelectedId] = useState(initialJobId ?? (fixture ? jobs[0]?.id : null));
  const [deviceKey, setDeviceKey] = useState('standard');
  const [theme, setTheme] = useState(jobs.at(-1)?.theme ?? 'science');
  const [delay, setDelay] = useState(DEFAULT_CAPTURE_DELAY);
  const [outcome, setOutcome] = useState('success');
  const nextOutcome = outcomeOverride ?? outcome;
  const [cameraAccess, setCameraAccess] = useState(initialView === 'cameraDenied' ? 'denied' : 'allowed');
  const cameraDenied = (cameraAccessOverride ?? cameraAccess) === 'denied' || firstDayGuide && cameraPermission === 'denied';
  const cameraNeedsPermission = firstDayGuide && cameraPermission === 'ask' && !cameraDenied;
  const galleryOnly = appLayout && cameraDenied;
  const galleryFrom = useRef('camera');
  const [confirmation, setConfirmation] = useState(null);
  const [confirmationError, setConfirmationError] = useState(null);
  const [portion, setPortion] = useState(1);
  const [notes, setNotes] = useState('');
  const [detailsOpen, setDetailsOpen] = useState(false);
  const detailsOpener = useRef(null);
  const openDetails = event => { detailsOpener.current = event.currentTarget; setDetailsOpen(true); };
  const [correction, setCorrection] = useState(() => { const job = jobs.find(item => item.id === initialJobId) ?? (fixture ? jobs[0] : null); return { dishName: job?.dishName || job?.result?.name || 'Овощи с гарниром', notes:job?.notes ?? '', portion:job?.portion ?? 1 }; });
  const [draftPhotos, setDraftPhotos] = useState([]);
  const [removedPhoto, setRemovedPhoto] = useState(null);
  const [draftSaveFailed, setDraftSaveFailed] = useState(false);
  const [unaddedPhotos, setUnaddedPhotos] = useState(null);
  const saveErrorId = useId();
  const attachErrorId = useId();
  const showSaveError = appLayout && draftSaveFailed && (!error || error === SESSION_WRITE_ERROR);
  const showAttachError = !!unaddedPhotos && (!error || error === SESSION_WRITE_ERROR);
  const heldShot = showAttachError && unaddedPhotos[0].source === 'camera' ? unaddedPhotos[0] : null;
  const [composingNext, setComposingNext] = useState(false);
  const cameraFocus = useRef(null);
  const [selectedPhoto, setSelectedPhoto] = useState(null);
  const [retakeId, setRetakeId] = useState(null);
  const [editingResult, setEditingResult] = useState(false);
  const editorFocus = useRef(initialMetric ? `[data-locate-metric="${CSS.escape(initialMetric)}"]` : null);
  const [photoRevision, setPhotoRevision] = useState(false);
  const [resultPhoto, setResultPhoto] = useState(null);
  const [photoAlbum, setPhotoAlbum] = useState(null);
  const albumTrigger = useRef(null);
  const [showPrevious, setShowPrevious] = useState(() => initialConfirmed && jobs.some(job => job.id === initialJobId && job.result && job.status !== 'ready'));
  const [supplyMoment, setSupplyMoment] = useState(null);
  const currentDevice = deviceOverride ?? deviceKey;
  const device = SANDBOX_DEVICES[currentDevice];
  const active = jobs.find(job => job.id === selectedId);
  const playedResult = useRef(null);
  const record = appLayout && view === 'analysis' && active && !editingResult;
  const animateResult = record && active.status === 'ready' && !active.seen && playedResult.current !== active.result;
  useEffect(() => {
    if (animateResult) playedResult.current = active.result;
  }, [animateResult, active?.result]);
  const firstUnrecognized = appLayout && active?.status === 'notFood' && !active.result && (active.attempt ?? 1) === 1;
  const submittedName = firstUnrecognized && active.dishName === samplePhoto(capturePhotos(active)[0].imageKey).name ? '' : active?.dishName;
  const resultDay = active && (active.dayKey ?? localDayKey(active.createdAt));
  const resultDayLabel = resultDay && resultDay !== localDayKey(store.now()) ? formatJourneyDay(resultDay) : undefined;
  const resultPhotos = active?.result ? capturePhotos(active, true) : [];
  const shownResultPhoto = resultPhotos.find(photo => photo.id === resultPhoto) ?? resultPhotos[0];
  const shownDraftPhoto = draftPhotos.find(photo => photo.id === selectedPhoto) ?? draftPhotos[0];
  const shownDraftIndex = draftPhotos.indexOf(shownDraftPhoto);
  const liveSample = samplePhoto((retakeId ? shownDraftPhoto : draftPhotos[0])?.imageKey);
  const room = capturePhotoRoom(draftPhotos);
  const full = room === 0 && !retakeId;
  const photoLimit = full && <p className="capture-photo-limit" role="status">В одной записи до {DEMO_MEAL_PHOTOS} снимков.</p>;
  const viewingPrevious = showPrevious && !!active?.result && active.status !== 'ready';
  const updatedWhileOpen = showPrevious && active?.status === 'ready';
  const showResult = editingResult || active?.status === 'ready' || (showPrevious && !!active?.result);
  const activePhoto = samplePhoto(showResult ? shownResultPhoto?.imageKey : active?.imageKey);
  const openAlbum = event => {
    albumTrigger.current = event.currentTarget;
    setPhotoAlbum({ dish: active.result.name, photos: resultPhotos });
  };
  const openSubmittedAlbum = event => {
    const photos = capturePhotos(active);
    albumTrigger.current = event.currentTarget;
    setPhotoAlbum({ dish:captureEntryTitle(active, photos[0].imageKey), photos, submitted:true,
      contextLabel: active.result ? 'Название в уточнении' : 'Отправленная запись' });
  };
  const day = { ...captureJournalDay(jobs, store.now()), onRetry: id => store.retryAnalysis(id, nextOutcome, delay), onMealSelect: (id) => { const job = jobs.find(item => item.id === id); if (job) openAnalysis(job); } };
  const attention = captureAttention(jobs);
  const reward = session.rewardEvents.find(event => event.entryId === draftEntry.current?.id);
  const walletControl = <RewardWallet coins={session.inventory.coins} multiplier={effectiveMultiplier(session, store.now())} />;
  const pending = jobs.some(job => job.status === 'processing');
  useEffect(() => { if (themeOverride) setTheme(themeOverride); }, [themeOverride]);
  useEffect(() => {
    if (view !== 'camera') setPhotoFlight(null);
  }, [view]);
  useEffect(() => {
    if (!['camera','review','analysis'].includes(view) || !cameraFocus.current) return;
    workbench.current?.querySelector(cameraFocus.current)?.focus({ preventScroll: true });
    cameraFocus.current = null;
  }, [view, composingNext, draftPhotos.length, heldShot, retakeId]);
  useEffect(() => {
    if (view !== 'analysis' || (appLayout && editingResult && !editorFocus.current)) return;
    const target = (editorFocus.current && workbench.current?.querySelector(editorFocus.current))
      || workbench.current?.querySelector('.capture-analysis .capture-top button, .record-tools button');
    if (target?.matches('[data-locate-metric], .record-previous')) target.scrollIntoView({ block:'nearest' });
    target?.focus({ preventScroll:true });
    editorFocus.current = null;
  }, [view, selectedId, active?.status, showPrevious, editingResult]);

  const commit = next => store.replaceJobs(next);
  const exitCapture = (destination = onBackToJournal ?? onCamp) => {
    destination ? destination() : setView('camp');
  };
  const askConfirmation = kind => { setConfirmationError(null); setConfirmation({ kind, id:active?.id, updating:!!active?.result }); };
  const closeConfirmation = () => { setConfirmation(null); setConfirmationError(null); };
  const confirmAction = () => {
    if (confirmation.kind === 'draft' || confirmation.kind === 'details') {
      setDraftSaveFailed(false);
      setRemovedPhoto(null);
      draftEntry.current = null; setDraftPhotos([]); setNotes(''); setPortion(1); setRetakeId(null);
      closeConfirmation(); exitCapture(); return;
    }
    const saved = confirmation.kind === 'delete' ? store.deleteCapture(confirmation.id) : store.cancelCapture(confirmation.id);
    if (!saved) {
      const current = store.getSnapshot();
      setConfirmationError(current.error || 'Запись уже изменилась. Вернись к ней и проверь результат.');
      return;
    }
    closeConfirmation(); setEditingResult(false); setPhotoRevision(false); setDraftPhotos([]); setShowPrevious(false); setResultPhoto(null);
    if (confirmation.kind === 'delete' || !confirmation.updating) exitCapture(onCamp);
  };

  const openCamera = () => {
    draftEntry.current = null;
    setUnaddedPhotos(null);
    setDraftSaveFailed(false);
    setRemovedPhoto(null);
    setComposingNext(false);
    shotLock.current = false; setPortion(1); setNotes(''); setDetailsOpen(false);
    setDraftPhotos([]); setSelectedPhoto(null); setRetakeId(null); setPhotoRevision(false); setEditingResult(false); setView('camera');
  };
  const addPhotos = samples => {
    // A full entry takes a new photo only in place of another one.
    samples = samples.slice(0, retakeId ? 1 : room);
    if (!samples.length) return;
    if (!editingResult && !photoRevision && !draftEntry.current) {
      const entry = store.startEntry();
      if (!entry) {
        if (appLayout && store.getSnapshot().error === SESSION_WRITE_ERROR) {
          if (view === 'camera') cameraFocus.current = '.capture-attach-retry';
          setUnaddedPhotos(samples);
        }
        return;
      }
      draftEntry.current = entry;
      if (appLayout) setNewAward(entry.id);
    } else if (appLayout) setNewAward(null);
    setUnaddedPhotos(null);
    store.reactToPhoto();
    const added = samples.map(sample => ({ id:createId(), imageKey:sample.key, source:sample.source }));
    setRemovedPhoto(null);
    if (appLayout) cameraFocus.current = retakeId || editingResult ? '.draft-print button' : '.record-actions button';
    setDraftPhotos(current => addCapturePhotos(current, added, retakeId));
    setSelectedPhoto(added.at(-1).id); setRetakeId(null); setView(appLayout && editingResult ? 'analysis' : 'camera');
    setComposingNext(false);
    setPhotoFlight(content && view === 'camera' ? added.at(-1) : null);
  };
  const openGallery = () => { galleryFrom.current = view; setView('gallery'); };
  const discardUnadded = () => {
    setUnaddedPhotos(null);
    store.dismissWriteError();
  };
  const closeGallery = () => {
    if (unaddedPhotos) discardUnadded();
    if (appLayout) {
      cameraFocus.current = retakeId ? '.draft-print button' : galleryOnly && !draftPhotos.length && !editingResult
        ? '.record-actions button' : '.draft-gallery, .lens-page footer button, .record-actions button';
      if (retakeId) {
        setRetakeId(null);
        setView(editingResult ? 'analysis' : 'camera');
        return;
      }
    } else if (galleryFrom.current === 'review') setRetakeId(null);
    setView(galleryFrom.current);
  };
  const editPhoto = source => {
    setRetakeId(shownDraftPhoto.id);
    if (source === 'gallery') openGallery();
    else {
      if (appLayout) cameraFocus.current = '.lens-shutter';
      setView('camera');
    }
  };
  const addFromReview = () => {
    setRetakeId(null);
    if (galleryOnly) openGallery();
    else if (appLayout && !photoRevision) composeNextPhoto(true);
    else setView('camera');
  };
  const composeNextPhoto = next => {
    if (next) setNewAward(null);
    cameraFocus.current = next ? '.lens-shutter' : '.draft-add';
    setComposingNext(next); setView('camera');
  };
  const removePhoto = () => {
    if (appLayout) {
      setRemovedPhoto({ photo: shownDraftPhoto, index: shownDraftIndex });
      cameraFocus.current = '.capture-undo-photo button';
    }
    const next = draftPhotos.filter(photo => photo.id !== shownDraftPhoto.id);
    setDraftPhotos(next); setSelectedPhoto(next[Math.min(shownDraftIndex, next.length - 1)]?.id ?? null);
    if (!next.length) { setDraftSaveFailed(false); if (!appLayout || !editingResult) setView('camera'); }
  };
  const restorePhoto = () => {
    const { photo, index } = removedPhoto;
    setDraftPhotos(current => [...current.slice(0, index), photo, ...current.slice(index)]);
    setSelectedPhoto(photo.id); setRemovedPhoto(null); setRetakeId(null); setComposingNext(false);
    cameraFocus.current = '.draft-print button';
    setView(editingResult ? 'analysis' : 'camera');
  };
  const capture = () => {
    if (shotLock.current || !draftPhotos.length) return;
    shotLock.current = true;
    const sample = samplePhoto(draftPhotos[0].imageKey);
    const job = createCapture({ source:draftPhotos[0].source, theme, portion, notes, delay, photos:draftPhotos, outcome:nextOutcome }, store.now());
    if (draftEntry.current) Object.assign(job, { id: draftEntry.current.id, createdAt: draftEntry.current.firstPhotoAt, dayKey: draftEntry.current.dayKey });
    job.dishName = sample.name;
    if (commit([...store.getSnapshot().session.jobs, job])) {
      setRemovedPhoto(null);
      setDraftSaveFailed(false);
      if (confirmation?.kind === 'draft') closeConfirmation();
      const source = workbench.current.querySelector(`[data-photo-id="${draftPhotos[0].id}"]`);
      const host = workbench.current.closest('.screen-study') ?? workbench.current;
      const journalReturn = appLayout ? onBackToJournal : undefined;
      const cover = `[data-capture-id="${CSS.escape(job.id)}"]`;
      moveCapturePhoto(source, () => {
        draftEntry.current = null; setDraftPhotos([]); setSelectedId(job.id);
        if (journalReturn) journalReturn({savedCaptureId:job.id});
        else if (onCamp) onCamp(appLayout ? {savedCaptureId:job.id} : undefined);
        else setView('camp');
      }, () => host.querySelector(journalReturn ? `.today-dialog ${cover}` : cover));
    }
    else {
      shotLock.current = false;
      const cause = store.getSnapshot().error;
      setDraftSaveFailed(cause === SESSION_WRITE_ERROR);
      if (confirmation?.kind === 'draft') setConfirmationError(cause && cause !== SESSION_WRITE_ERROR ? cause : 'Снимки и детали остались здесь. Попробуй сохранить ещё раз.');
    }
  };
  const finishPhotoRevision = () => {
    setRemovedPhoto(null);
    setCorrection(current => ({...current,notes,portion})); setPhotoRevision(false); setEditingResult(true); setView('analysis');
  };
  const closeCamera = event => {
    if (heldShot) {
      cameraFocus.current = '.lens-shutter';
      discardUnadded(); return;
    }
    if (retakeId) {
      if (appLayout) cameraFocus.current = '.draft-print button';
      setRetakeId(null); setView(appLayout ? editingResult ? 'analysis' : 'camera' : 'review'); return;
    }
    if (appLayout && editingResult) {
      cameraFocus.current = '.draft-add'; setComposingNext(false); setView('analysis'); return;
    }
    if (photoRevision) { finishPhotoRevision(); return; }
    if (composingNext) { composeNextPhoto(false); return; }
    if (draftPhotos.length || (appLayout && (notes.trim() || portion !== 1))) {
      event?.currentTarget?.focus({preventScroll:true});
      askConfirmation(draftPhotos.length ? 'draft' : 'details');
      return;
    }
    exitCapture();
  };
  const editResult = destination => {
    setRemovedPhoto(null);
    editorFocus.current = appLayout ? destination === 'description' ? '.draft-name' : destination === 'ingredients' ? '.draft-note textarea' :
      destination === 'photos' ? '.draft-print button' : '.record-tools button' : destination === 'description' ? '.capture-result-content input' : destination === 'ingredients' ? '.capture-result-content textarea' : null;
    const source = active.status === 'ready' ? active.result : { name:submittedName, notes:active.notes, portion:active.portion };
    const photos = capturePhotos(active, active.status === 'ready');
    setCorrection({ dishName:source.name, notes:source.notes, portion:source.portion });
    setDraftPhotos(photos.map(photo => ({...photo})));
    draftEntry.current = null; setSelectedPhoto(null); setShowPrevious(false); setPhotoRevision(!appLayout && destination === 'photos'); setRetakeId(null); setEditingResult(true);
    if (!appLayout && destination === 'photos') {
      setNotes(source.notes); setPortion(source.portion); setView('review');
    }
  };
  const editResultPhotos = () => {
    setNotes(correction.notes); setPortion(correction.portion); setPhotoRevision(true); setRetakeId(null); setView(draftPhotos.length ? 'review' : 'camera');
  };
  const openAnalysis = (job) => {
    setRemovedPhoto(null);
    setSelectedId(job.id);
    setTheme(job.theme);
    setCorrection({ dishName: job.dishName || job.result?.name || 'Овощи с гарниром', notes: job.notes, portion: job.portion });
    draftEntry.current = null; setPhotoRevision(false); setRetakeId(null); setDraftPhotos([]);
    setEditingResult(false); setShowPrevious(false); setResultPhoto(null); setView('analysis');
  };
  const leaveAnalysis = (destination, requestedMetric) => {
    const announce = active?.status === 'ready' && !active.seen;
    const moment = active?.result && (announce || requestedMetric) && resultDay === localDayKey(store.now()) ? createCampSupplyMoment(
      { ...active.result, id:active.id, imageKey:resultPhotos[0]?.imageKey, dayKey:resultDay },
      appLayout ? active.campEffect : undefined, appLayout ? dailyCampStages(day.meals) : undefined, requestedMetric
    ) : null;
    if (announce && !commit(store.getSnapshot().session.jobs.map(job => job.id === active.id ? { ...job, seen: true } : job))) return;
    setSupplyMoment(moment);
    destination ? destination({ supplyMoment:moment }) : setView('camp');
  };
  const returnToCamp = () => leaveAnalysis(onCamp);
  const resumeCorrection = () => {
    if (appLayout) editorFocus.current = '.record-previous';
    setShowPrevious(false);
  };
  const locateInCamp = onLocateInCamp && active?.result && !resultDayLabel ? metric => leaveAnalysis(onLocateInCamp, metric) : undefined;
  const revise = () => {
    if (!active || !['ready', 'notFood'].includes(active.status)) return;
    if (commit(store.getSnapshot().session.jobs.map(job => job.id === active.id ? reviseCapture(job, {...correction, photos:draftPhotos}, delay, store.now(), nextOutcome) : job))) { setEditingResult(false); setShowPrevious(false); setResultPhoto(null); }
  };
  const retry = () => {
    if (store.retryAnalysis(active?.id, nextOutcome, delay)) {
      setShowPrevious(false); setResultPhoto(null);
    }
  };
  const reset = () => { if (store.reset()) { setSelectedId(null); openCamera(); } };
  const editBaseline = active?.status === 'notFood' ? { name:submittedName, notes:active.notes, portion:active.portion, photos:capturePhotos(active) } : active?.result;
  const previousIdentity = appLayout && editingResult && active?.result
    && (correction.dishName.trim() !== active.result.name || draftPhotos[0]?.imageKey !== resultPhotos[0]?.imageKey);
  const dirty = editBaseline && (correction.dishName.trim() !== editBaseline.name || correction.notes.trim() !== editBaseline.notes || correction.portion !== editBaseline.portion || JSON.stringify(draftPhotos) !== JSON.stringify(editBaseline.photos ?? resultPhotos));

  const saveLabel = showSaveError ? 'Сохранить ещё раз' : 'Сохранить и разобрать';
  const saveAlert = showSaveError && !confirmation && <div className="capture-draft-save-error" role="alert" id={saveErrorId}>
    <strong>Блюдо ещё не сохранено</strong><span>Снимки и детали остались здесь.</span>
  </div>;
  const undoPhoto = removedPhoto && <div className="capture-undo-photo">
    <img src={samplePhoto(removedPhoto.photo.imageKey).src} alt="" />
    <span role="status">Фото {removedPhoto.index + 1} убрано</span>
    <button type="button" onClick={restorePhoto}>Вернуть фото</button>
  </div>;
  const submitPhotos = retakeId ? <button type="button" className="capture-tray-submit" onClick={closeCamera}>Отмена</button> : <button type="button" className="capture-tray-submit" aria-label={photoRevision ? 'Готово, к уточнению' : saveLabel} aria-describedby={saveAlert ? saveErrorId : undefined} onClick={photoRevision ? finishPhotoRevision : capture}><span>{photoRevision ? 'Готово' : appLayout ? saveLabel : 'Разобрать'}</span><span aria-hidden="true">→</span></button>;
  const draftDock = appLayout && draftPhotos.length > 0;
  const guided = draftDock && view === 'camera' && !retakeId && (!photoRevision || galleryOnly);
  const draftStill = guided && (!composingNext || galleryOnly);
  const nextFrame = guided && composingNext && !galleryOnly;
  const still = draftStill || !!heldShot;
  const cameraHeading = heldShot ? 'Снимок блюда' : retakeId ? 'Переснять кадр' : nextFrame ? `Фото ${draftPhotos.length + 1} к блюду` : photoRevision && galleryOnly ? 'Снимки блюда' : draftStill ? 'Перед отправкой' : 'Добавить еду';
  const cameraBackLabel = heldShot ? 'Назад к съёмке' : retakeId ? 'Отменить пересъёмку' : nextFrame ? 'Вернуться к записи' : photoRevision ? 'К уточнению' : draftPhotos.length ? 'Выйти из добавления' : onBackToJournal ? 'Вернуться в дневник' : 'Вернуться в лагерь';
  const galleryBackLabel = retakeId || galleryFrom.current === 'review' ? 'Вернуться к снимку' : draftDock ? 'К снимкам блюда' : 'Вернуться к добавлению';
  const draftExit = appLayout && confirmation?.kind === 'draft';
  const missingName = editingResult && active?.status !== 'notFood' && !correction.dishName.trim();
  const nameHints = appLayout && editingResult && active
    ? [missingName && `missing-name-${active.id}`, previousIdentity && `previous-name-${active.id}`].filter(Boolean).join(' ') || undefined
    : undefined;
  const backToProcessing = viewingPrevious && !initialConfirmed;
  const backLabel = editingResult ? active.status === 'notFood' ? 'Вернуться к разбору' : 'Вернуться к результату'
    : backToProcessing ? 'Вернуться к разбору' : onBackToJournal ? 'Вернуться в дневник'
    : returnLabel === 'В лагерь' ? 'Вернуться в лагерь' : 'Вернуться к дню';
  const backFromAnalysis = () => editingResult ? setEditingResult(false) : backToProcessing ? resumeCorrection() : leaveAnalysis(onBackToJournal ?? onCamp);
  const analysisHeading = editingResult ? appLayout ? 'Уточнить блюдо' : 'Уточнение' : 'Разбор еды';
  const galleryButton = <button type="button" className="capture-gallery" aria-label="Галерея" disabled={full} onClick={openGallery}><span className="capture-instrument-side-icon"><CaptureIcon kind="gallery" /></span>{appLayout && <small>Галерея</small>}</button>;
  const detailsButton = <button type="button" className="capture-details-toggle" aria-label={notes || portion !== 1 ? 'Детали добавлены' : 'Детали'} aria-expanded={detailsOpen} onClick={openDetails}><span className="capture-instrument-side-icon"><CaptureIcon kind="notes" />{(notes || portion !== 1) && <i className="capture-details-mark" aria-hidden="true" />}</span>{appLayout && <small>Детали</small>}</button>;
  const portionName = ['Небольшая', 'Обычная', 'Большая'][portion];
  const reviewTitle = portion !== 1 ? `${portionName} порция` : notes.trim() ? 'Заметка к блюду' : 'Добавить детали';
  const reviewHint = notes.trim() || (portion === 1 ? 'Состав, соус или размер порции' : '');
  const draftAnnotation = [portion !== 1 && reviewTitle, notes.trim()].filter(Boolean).join(' · ');
  const saveHint = firstDayGuide && !photoRevision && !retakeId && <p className="capture-first-save-hint">По этим снимкам разберём состав блюда.</p>;
  const detailsReturn = view === 'review' ? 'К снимку' : draftStill || galleryOnly ? 'К записи' : 'К съёмке';
  const chooseCameraAccess = permission => {
    if (onCameraPermissionChange(permission) === false) {
      setConfirmationError('Не удалось сохранить выбор. Попробуй ещё раз.');
      return;
    }
    closeConfirmation();
    if (permission === 'allowed' && draftStill) composeNextPhoto(true);
    if (permission === 'denied') { setRetakeId(null); setComposingNext(false); }
  };
  const takePhoto = () => {
    if (cameraNeedsPermission) askConfirmation('camera');
    else if (draftStill) composeNextPhoto(true);
    else addPhotos([{ ...liveSample, source: 'camera' }]);
  };
  const shutterButton = <button type="button" className="capture-shutter" aria-label={cameraNeedsPermission ? 'Открыть камеру' : retakeId ? 'Снять новый кадр' : nextFrame ? 'Снять ещё кадр' : draftDock ? 'Ещё фото этого блюда' : 'Сфотографировать еду'} disabled={cameraDenied || full} onClick={takePhoto}>
    <span><CaptureIcon kind="camera" /></span>{appLayout && <small>{cameraNeedsPermission ? <>Открыть <em className="capture-permission-label">камеру</em></> : retakeId ? 'Переснять' : nextFrame ? 'Снять кадр' : draftDock ? <>Ещё фото <em>этого блюда</em></> : 'Снять блюдо'}</small>}
  </button>;
  const draftStrip = <CapturePhotoStrip photos={draftPhotos} selected={shownDraftPhoto?.id} revealSelected onSelect={id => { setSelectedPhoto(id); setRetakeId(null); setView('review'); }} />;

  const page = { inventory:session.inventory, landscape:{ step:journeyStep, phase:dayPhase, preview:previewArt, heroState, stages:dailyCampStages(day.meals) } };
  const editField = patch => setCorrection(current => ({ ...current, ...patch }));
  const editor = appLayout && (view === 'analysis' && editingResult || view === 'camera' && draftStill);
  const entry = editor && <EntryPage {...{page, galleryOnly, editing:editingResult, photos:draftPhotos, photo:shownDraftPhoto}}
    backLabel={editingResult ? backLabel : cameraBackLabel} onBack={editingResult ? backFromAnalysis : closeCamera}
    onSelect={setSelectedPhoto} onCamera={() => cameraNeedsPermission ? askConfirmation('camera') : composeNextPhoto(true)}
    onGallery={openGallery} onEdit={editPhoto} onRemove={removePhoto} limit={photoLimit}
    reward={!editingResult && reward && newAward === reward.entryId ? reward : null}
    portion={editingResult ? correction.portion : portion} onPortion={editingResult ? value => editField({portion:value}) : setPortion}
    unclear={editingResult && captureReading(active)?.unclear}
    notes={editingResult ? correction.notes : notes} onNotes={editingResult ? value => editField({notes:value}) : setNotes}
    nameField={editingResult && <>
      <input className="draft-name" aria-label="Название блюда" placeholder="Название блюда" value={correction.dishName} maxLength={100}
        aria-invalid={missingName || undefined} aria-describedby={nameHints} onChange={event => editField({dishName:event.target.value})} />
      {missingName && <p className="draft-error" id={`missing-name-${active.id}`} role="status">Введи название блюда</p>}
      {previousIdentity && <span id={`previous-name-${active.id}`} className="capture-sr-only">В прежнем разборе · {active.result.name}</span>}
    </>}
    submit={<button type="button" className="record-button" data-primary="true" disabled={missingName || !draftPhotos.length}
      aria-describedby={saveAlert ? saveErrorId : undefined} onClick={editingResult ? revise : capture}>
      <Mark name="lens" />{editingResult ? 'Отправить уточнение' : saveLabel}</button>}>
    {firstDayGuide && editingResult && !correction.notes.trim() && draftPhotos[0]?.imageKey === 'meal' && correction.dishName.trim() === samplePhoto('meal').name &&
      <button type="button" className="record-button" onClick={() => editField({notes:'С оливковым маслом'})}>С оливковым маслом</button>}
    {undoPhoto}{saveAlert}{!editingResult && saveHint}
  </EntryPage>;
  const lens = appLayout && view === 'camera' && !editor && <Lens page={page} backLabel={cameraBackLabel} onBack={closeCamera}
    denied={galleryOnly} ask={cameraNeedsPermission} photos={draftPhotos} photo={shownDraftPhoto} sample={heldShot ?? liveSample}
    onGallery={openGallery} onShutter={takePhoto} shutterLabel={cameraNeedsPermission ? 'Открыть камеру' : retakeId ? 'Снять новый кадр'
      : nextFrame ? 'Снять ещё кадр' : 'Сфотографировать еду'} undo={undoPhoto}
    held={heldShot && <>
      <div className="capture-draft-save-error" role="alert" id={attachErrorId}><strong>Снимок ещё не добавлен</strong><span>Кадр останется здесь до выхода.</span></div>
      <div className="record-actions"><button type="button" className="record-button" onClick={closeCamera}>Переснять</button>
        <button type="button" className="record-button capture-attach-retry" data-primary="true" aria-describedby={attachErrorId}
          onClick={() => addPhotos(unaddedPhotos)}>Добавить снова</button></div>
    </>} />;

  return <section ref={workbench} data-inline-write-error={showSaveError || showAttachError || undefined} className={`capture-workbench${compact ? ' capture-workbench-compact' : ''}`}>
    {!compact && <header className="capture-heading"><h1>Добавить еду · камера и анализ</h1><p>Снимки одной еды, детали по желанию и одна запись. После сохранения можно убрать телефон.</p></header>}
    <div className="capture-layout">
      <div className="capture-preview" style={{ '--capture-width': `${device.width}px` }}>
        {view === 'camp' ? <div className="capture-camp-host"><CampSandbox supplyMoment={supplyMoment} key={currentDevice} presentation={content ? 'art' : 'blocks'} initialPreset="growth" initialDevice={currentDevice} foodLayout="separate" foodPresentation="journal" initialEditing={false} onAddFood={openCamera} journalData={day} dailyStages={dailyCampStages(day.meals)} dailyContributions={dailyCampContributions(day.meals)} heroState={heroState} dayPhase={dayPhase} walletControl={walletControl} activity={attention && <CaptureNotice job={attention} now={store.now()} onOpen={openAnalysis} />} /></div> : <div className={`capture-phone capture-flow capture-stage-${view} capture-theme-${theme}${still ? ' capture-draft-still' : nextFrame ? ' capture-next-frame' : ''}${view === 'camera' && cameraDenied ? ' capture-camera-denied' : ''}${content ? ' capture-camp-style' : ''}${content && ['camera','review'].includes(view) ? ' capture-instrument' : ''}${currentDevice === 'compact' ? ' capture-small' : ''}`} style={{ aspectRatio: `${device.width} / ${device.height}`, '--capture-safe-top': `${device.safeTop / device.width * 100}cqw`, '--capture-safe-bottom': `${device.safeBottom / device.width * 100}cqw` }} aria-label={view === 'camera' ? 'Экран камеры' : view === 'review' ? 'Просмотр снимков' : view === 'gallery' ? 'Галерея' : 'Обработка и результат'}>
          {!appLayout && <div className="capture-camera-world" aria-hidden="true">{view === 'camera' && (cameraDenied || cameraNeedsPermission) && !still ? null : content ? <img className="capture-live-photo" src={heldShot?.src ?? (view === 'review' || draftStill ? samplePhoto(shownDraftPhoto?.imageKey).src : liveSample.src)} alt="" /> : <div className="capture-dish"><i /><i /><i /></div>}</div>}
          <div className="capture-home-indicator" aria-hidden="true" />
          {!appLayout && view === 'camera' && (appLayout
            ? draftPhotos.length > 0 && !nextFrame && <div className="capture-shot-feedback">{reward && newAward === reward.entryId && <RewardReceipt event={reward} forEntry />}<HeroState state={heroState} compact /></div>
            : <><div className="capture-reward"><RewardReceipt event={reward} />{walletControl}</div>{draftPhotos.length > 0 && <div className="capture-hero-reaction"><HeroState state={heroState} compact /></div>}</>)}
          {entry || lens || (view === 'camera' ? <>
            <header className="capture-top"><button type="button" aria-label={cameraBackLabel} onClick={closeCamera}>{content ? <CaptureIcon kind="back" /> : '←'}</button><div className="capture-instrument-title"><h2 aria-live={appLayout ? 'polite' : undefined}>{cameraHeading}</h2></div>{appLayout ? walletControl : <span className="capture-top-spacer" />}</header>
            {still ? null : cameraDenied ? <section className="capture-camera-permission">
              {galleryOnly && <CaptureIcon kind="gallery" />}
              <h3>Камера недоступна</h3><p>{galleryOnly ? 'Выбери один или несколько снимков этого блюда.' : 'Можно выбрать фото этой еды из галереи или вернуться позже.'}</p>
              <button type="button" onClick={openGallery}>Выбрать из галереи</button>
              {galleryOnly && undoPhoto}
            </section> : cameraNeedsPermission ? <section className="capture-camera-permission"><CaptureIcon kind="camera" /><h3>Фото твоего блюда</h3><p>Можно снять блюдо или взять готовый снимок из галереи.</p></section>
              : content ? <CaptureFinder theme={theme} /> : <div className="capture-viewfinder" aria-hidden="true"><span /><span /><span /><span /></div>}
            {(!galleryOnly || draftDock) && <div className="capture-camera-controls">
              {heldShot ? <>
                <div className="capture-draft-save-error" role="alert" id={attachErrorId}><strong>Снимок ещё не добавлен</strong><span>Кадр останется здесь до выхода.</span></div>
                <div className="capture-draft-actions"><button type="button" className="capture-gallery-add" onClick={closeCamera}>Переснять</button>
                  <button type="button" className="capture-tray-submit capture-attach-retry" aria-describedby={attachErrorId} onClick={() => addPhotos(unaddedPhotos)}>Добавить снова</button></div>
              </> : nextFrame ? <div className="capture-shutter-row">{galleryButton}{shutterButton}
                <button type="button" className="capture-next-return" aria-label="К снимкам блюда" onClick={() => composeNextPhoto(false)}>
                  <img src={samplePhoto(shownDraftPhoto.imageKey).src} alt="" /><small>К записи</small>
                </button></div> : draftDock ? <>
                <div className="capture-draft-heading">
                  <p role="status">{retakeId ? `Замена фото ${draftPhotos.findIndex(photo => photo.id === retakeId) + 1}` : <><span>Одна запись</span> <b>{draftPhotos.length} фото</b></>}</p>
                  <div>{!galleryOnly && !full && galleryButton}{detailsButton}</div>
                </div>
                <div className="capture-photo-tray">{draftStrip}</div>
                {photoLimit}
                {draftAnnotation && <p className="capture-draft-annotation">{draftAnnotation}</p>}
                {undoPhoto}
                {saveAlert}
                {saveHint}
                <div className="capture-draft-actions">{full ? null : galleryOnly ? <button type="button" className="capture-gallery-add" onClick={openGallery}><CaptureIcon kind="gallery" /><span>Ещё из галереи</span></button> : shutterButton}{submitPhotos}</div>
              </> : <>
                {draftPhotos.length > 0 && <div className="capture-photo-tray">
                  <p role="status" className={retakeId ? undefined : 'capture-sr-only'}>{retakeId ? `Заменяем фото ${draftPhotos.findIndex(photo => photo.id === retakeId) + 1}` : <>В этой записи <b>{draftPhotos.length} фото</b></>}</p>
                  <div className="capture-photo-tray-row">{draftStrip}{submitPhotos}</div>
                </div>}
                {undoPhoto}
                {photoLimit}
                <div className="capture-shutter-row">{galleryButton}{shutterButton}{detailsButton}</div>
              </>}
            </div>}
          </> : view === 'review' ? <>
            <header className="capture-top"><button type="button" aria-label={photoRevision ? 'К уточнению' : galleryOnly ? 'Назад к записи' : 'Назад к камере'} onClick={() => photoRevision ? finishPhotoRevision() : setView('camera')}>{content ? <CaptureIcon kind="back" /> : '←'}</button><div className="capture-instrument-title"><h2 aria-live={appLayout ? 'polite' : undefined}>{appLayout ? `Фото ${shownDraftIndex + 1} из ${draftPhotos.length}` : photoRevision ? 'Фото записи' : 'Снимок еды'}</h2>{appLayout ? draftPhotos.length > 1 && <small>{shownDraftIndex === 0 ? 'Обложка записи' : 'Дополнительный снимок'}</small> : <small>Всё в одной записи</small>}</div><span className="capture-top-spacer" /></header>
            <div className="capture-photo-tools" role="group" aria-label="Изменить выбранное фото">
              {!galleryOnly && <button type="button" onClick={() => editPhoto('camera')}>{appLayout ? <><CaptureIcon kind="camera" />Переснять</> : '↻ Переснять'}</button>}
              {appLayout && <button type="button" onClick={() => editPhoto('gallery')}><CaptureIcon kind="gallery" />{galleryOnly ? 'Заменить фото' : 'Заменить из галереи'}</button>}
              <button type="button" onClick={removePhoto}>{appLayout && <CaptureIcon kind="removePhoto" />}Убрать фото</button>
            </div>
            <div className="capture-review-controls">
              {undoPhoto}
              <CapturePhotoStrip photos={draftPhotos} selected={shownDraftPhoto?.id} onSelect={setSelectedPhoto} pinnedAdd={appLayout} revealSelected={appLayout} onAdd={full ? undefined : addFromReview} />
              {photoLimit}
              <button type="button" className="capture-review-details" aria-haspopup="dialog" onClick={openDetails}>
                <CaptureIcon kind="notes" /><span>{appLayout ? reviewTitle : notes || 'Добавить детали'}
                  {appLayout ? reviewHint && <small>{reviewHint}</small> : <small>{portion === 1 ? 'Состав, соус или размер порции' : `Порция: ${portionName.toLocaleLowerCase('ru')}`}</small>}
                </span><b aria-hidden="true">›</b>
              </button>
              {saveAlert}
              {saveHint}
              <button type="button" className="capture-primary" aria-describedby={saveAlert ? saveErrorId : undefined} onClick={photoRevision ? finishPhotoRevision : capture}>{photoRevision ? 'Готово, к уточнению' : saveLabel}</button>
              {!appLayout && !photoRevision && <p>После сохранения можно убрать телефон</p>}
            </div>
          </> : view === 'gallery' ? <CaptureGallery page={page} appLayout={appLayout} addFailed={showAttachError} photos={draftPhotos} room={room} retakeId={retakeId} backLabel={appLayout && (galleryOnly || draftDock || editingResult) ? galleryBackLabel : undefined} onBack={closeGallery} onAdd={addPhotos} /> : record ? <MealRecord
            key={`${active.id}-${active.attempt}-${active.status}-${viewingPrevious}`} job={active} inventory={session.inventory}
            landscape={page.landscape}
            previous={viewingPrevious} updated={updatedWhileOpen} initialMetric={initialMetric} animate={animateResult}
            dayLabel={resultDayLabel} selectedPhoto={resultPhoto} onOpen={showResult ? openAlbum : openSubmittedAlbum}
            backLabel={backLabel} onBack={backFromAnalysis} onLocate={locateInCamp} onEdit={editResult} onConfirm={askConfirmation}
            onRetry={retry} onPrevious={() => setShowPrevious(true)} onResume={resumeCorrection} exitLabel={returnLabel} onExit={returnToCamp} />
          : active && <div className={`capture-analysis${showResult ? ' capture-result-screen' : ' capture-processing-screen'}`}>
            <header className="capture-top"><button type="button" aria-label={backLabel} onClick={backFromAnalysis}>←</button><h2>{analysisHeading}</h2></header>
            {!showResult ? <CaptureProcessing key={`${active.id}-${active.attempt}-${active.status}`} job={active} theme={theme} onCamp={returnToCamp} onRetry={retry} onEdit={editResult} onPrevious={() => setShowPrevious(true)} onCancel={() => askConfirmation('cancel')} exitLabel={returnLabel} /> : <>
              <div key={editingResult ? "editing" : "summary"} className={`capture-result-content${editingResult ? appLayout ? ' capture-result-editor' : '' : ' capture-result-journal'}`}>
                {editingResult ? <>
                  {!appLayout && <div className="capture-edit-heading"><h3>Уточним запись</h3><p>Добавь то, чего не видно на фото, или поправь ответ.</p></div>}
                  <button type="button" className="capture-edit-photos" onClick={editResultPhotos}>
                    <span className={appLayout && draftPhotos.length > 1 ? 'capture-edit-photo-set' : undefined}>
                      {content && draftPhotos.slice(0, appLayout ? 2 : 1).map(photo => <img key={photo.id} src={samplePhoto(photo.imageKey).src} alt="" />)}
                    </span>
                    <div><strong>{appLayout && !draftPhotos.length ? 'Добавить снимок' : `Снимки · ${draftPhotos.length}`}</strong>
                      {appLayout ? <time dateTime={new Date(active.createdAt).toISOString()}>{resultDayLabel ? `${resultDayLabel} · ` : 'Запись в '}{formatCaptureTime(active.createdAt)}</time>
                        : <small>Добавить, переснять или убрать</small>}
                    </div><b aria-hidden="true">{appLayout ? 'Изменить ›' : '›'}</b>
                  </button>
                  <label>Название блюда<input value={correction.dishName} maxLength={100} aria-invalid={appLayout && missingName || undefined}
                    aria-describedby={nameHints} onChange={event => setCorrection({ ...correction, dishName:event.target.value })} /></label>
                  {appLayout && missingName && <p className="capture-edit-validation" id={`missing-name-${active.id}`} role="status">Введи название блюда</p>}
                  {previousIdentity && <div id={`previous-name-${active.id}`} className="capture-edit-previous" role="group" aria-label="Прежний разбор">
                    {resultPhotos[0] && <img src={samplePhoto(resultPhotos[0].imageKey).src} alt="" />}
                    <span><small>В прежнем разборе</small><strong>{active.result.name}</strong></span>
                  </div>}
                  <label><span id={`correction-note-${active.id}`}>Что уточнить?</span><textarea aria-labelledby={`correction-note-${active.id}`} value={correction.notes} maxLength={500} onChange={event => setCorrection({ ...correction, notes:event.target.value })} placeholder={appLayout ? 'Например, соус с йогуртом' : 'Например: это нут, а не картофель. Соус с йогуртом.'} /></label>
                  {firstDayGuide && !correction.notes.trim() && draftPhotos[0]?.imageKey === 'meal' && correction.dishName.trim() === samplePhoto('meal').name &&
                    <button type="button" className="capture-oil-example" onClick={() => setCorrection({ ...correction, notes: 'С оливковым маслом' })}>С оливковым маслом</button>}
                  <Portions value={correction.portion} onChange={value => setCorrection({ ...correction, portion:value })} />
                  <p className="capture-edit-explanation">{appLayout ? active.result ? 'Пока идёт уточнение, в дневнике виден прежний разбор.' : 'Уточнение сохранится в этой записи.' : active.result ? "Обновим эту запись. Пока готовится уточнение, в дневнике останется прежний результат." : "Уточним эти же снимки. Новая запись и повторная награда не появятся."}</p>
                </> : <>
                  {viewingPrevious && <p className="capture-edit-explanation">Это прежний результат. {active.status === 'notFood' ? 'Новые снимки не удалось распознать. Прежний вклад сохранён.' : active.status === 'failed' ? 'Правки сохранены и ждут повтора.' : 'Уточнение ещё разбирается.'}</p>}
                  <MealFoodAssessment meal={{ ...active.result, id:active.id, imageKey:resultPhotos[0]?.imageKey }} campEffect={fixture && previewDishName ? undefined : active.campEffect} dayLabel={resultDayLabel}
                    photo={<div className="capture-result-photo" role="img" aria-label="Сохранённый снимок блюда">{content ? <img src={activePhoto.src} alt="" /> : <span />}</div>}
                    photoPicker={resultPhotos.length > 1 && <details className="capture-result-photos"><summary>Снимки · {resultPhotos.length}</summary><CapturePhotoStrip photos={resultPhotos} selected={shownResultPhoto?.id} onSelect={setResultPhoto} /></details>} />
                  <button type="button" className="capture-record-action" onClick={() => askConfirmation('delete')}>Удалить запись</button>
                </>}
              </div>
              <footer className={`capture-result-actions${editingResult ? '' : ' capture-result-journal-actions'}`}>{editingResult ? <><button type="button" className="capture-primary" disabled={missingName || !draftPhotos.length} onClick={revise}>{dirty ? appLayout ? 'Отправить уточнение' : 'Повторить анализ' : 'Разобрать ещё раз'}</button><button type="button" onClick={() => setEditingResult(false)}>{appLayout ? 'Отмена' : 'Отменить правки'}</button></> : <>{active.status === 'ready' ? <button type="button" className="capture-result-edit" aria-label="Уточнить результат" onClick={() => editResult()}><CaptureIcon kind="notes" /><span>Уточнить</span></button> : <button type="button" className="capture-result-edit" onClick={resumeCorrection}>К разбору</button>}<button type="button" className="capture-primary" onClick={returnToCamp}>{returnLabel}</button></>}</footer>
            </>}
          </div>)}
          {appLayout && photoAlbum && <SavedMealAlbum returnFocus={albumTrigger.current} dish={photoAlbum.dish} photos={photoAlbum.photos} contextLabel={photoAlbum.contextLabel} selected={resultPhoto} onSelect={setResultPhoto} onClose={() => setPhotoAlbum(null)}
            closeLabel={photoAlbum.submitted ? active?.status === 'ready' ? 'К готовому разбору' : 'К записи' : 'К разбору'} />}
          {content && view === 'camera' && photoFlight && <CapturePhotoFlight key={photoFlight.id} photo={photoFlight} />}
          {confirmation?.kind === 'camera' ? <CaptureConfirmation
            title="Разрешить доступ к камере?" saveLabel="Разрешить" saveDraft={() => chooseCameraAccess('allowed')}
            action="Не разрешать" onConfirm={() => chooseCameraAccess('denied')} cancelLabel="Позже" onClose={closeConfirmation} error={confirmationError}>
            В этой пробе камера показывает готовое блюдо. Галерея доступна отдельно.
          </CaptureConfirmation> : confirmation?.kind === 'details' ? <CaptureConfirmation
            title="Выйти без деталей?" action="Выйти без деталей" cancelLabel="Продолжить добавление"
            onClose={closeConfirmation} onConfirm={confirmAction}
            preview={<div className="draft-exit-preview draft-note-preview"><CaptureIcon kind="notes" /><div>
              {portion !== 1 && <strong>{portionName} порция</strong>}{notes.trim() && <span>{notes.trim()}</span>}
            </div></div>}>
            Добавь фото, чтобы сохранить блюдо с этими деталями.
          </CaptureConfirmation> : confirmation && <CaptureConfirmation
            title={draftExit ? 'Сохранить блюдо?' : confirmation.kind === 'draft' ? 'Уйти без разбора?' : confirmation.kind === 'delete' ? 'Удалить запись?' : confirmation.updating ? 'Отменить уточнение?' : 'Отменить разбор?'}
            action={draftExit ? 'Выйти без записи' : confirmation.kind === 'draft' ? 'Уйти без разбора' : confirmation.kind === 'delete' ? 'Удалить запись' : confirmation.updating ? 'Отменить уточнение' : 'Отменить разбор'}
            saveDraft={draftExit ? capture : undefined} saveLabel={saveLabel}
            preview={draftExit && <div className="draft-exit-preview"><span>{draftPhotos.slice(0,3).map(photo => <img key={photo.id} src={samplePhoto(photo.imageKey).src} alt="" />)}</span><strong>{draftPhotos.length} фото одного блюда</strong></div>}
            cancelLabel={draftExit ? 'Продолжить съёмку' : confirmation.kind === 'draft' ? 'Остаться' : 'Оставить запись'} error={confirmationError} onConfirm={confirmAction} onClose={closeConfirmation}>
            {draftExit ? 'При выходе без записи снимки и детали исчезнут. Монеты и засчитанный день останутся.' : confirmation.kind === 'draft' ? 'Эти снимки и детали не сохранятся. Монеты и засчитанный день останутся.' : confirmation.kind === 'delete' ? 'Запись и её вклад исчезнут из дневника и запасов лагеря. Монеты, вещи и пройденный путь останутся.' : confirmation.updating ? 'Останется прежний результат с его снимками и вкладом. Отправленные правки будут отменены.' : 'Снимки этой записи больше не будут разбираться. Монеты и засчитанный день останутся.'}
          </CaptureConfirmation>}
          {detailsOpen && <CaptureDetails notes={notes} portion={portion} onNotes={setNotes} onPortion={setPortion} onClose={() => setDetailsOpen(false)}
            appLayout={appLayout} photos={draftPhotos} returnLabel={appLayout ? detailsReturn : undefined} opener={detailsOpener} />}
        </div>}
        {error && !showSaveError && !showAttachError && <p className="capture-error" role="alert">{error}</p>}
      </div>
      {!compact && <aside className="capture-inspector">
        <label>Оформление<select value={theme} onChange={(event) => setTheme(event.target.value)}>{Object.entries(CAPTURE_THEMES).map(([key, item]) => <option key={key} value={key}>{item.label}</option>)}</select></label>
        <label>Размер экрана<select value={deviceKey} onChange={(event) => setDeviceKey(event.target.value)}>{Object.entries(SANDBOX_DEVICES).map(([key, item]) => <option key={key} value={key}>{item.label} · {item.width} × {item.height}</option>)}</select></label>
        <label>Ответ анализа<select aria-label="Ответ анализа" value={outcome} onChange={event => setOutcome(event.target.value)}>{Object.entries(CAPTURE_OUTCOMES).map(([key,label]) => <option key={key} value={key}>{label}</option>)}</select></label>
        <label>Доступ к камере<select aria-label="Доступ к камере" value={cameraAccess} onChange={event => setCameraAccess(event.target.value)}><option value="allowed">Разрешён</option><option value="denied">Нет доступа</option></select></label>
        <label>Ожидание в примере<select value={delay} onChange={(event) => setDelay(Number(event.target.value))}><option value={8000}>Короткое · 8 секунд</option><option value={20000}>Обычное · 20 секунд</option><option value={90000}>Долгое · полторы минуты</option></select></label>
        <div className="capture-demo-actions"><button type="button" onClick={openCamera}>Открыть камеру</button><button type="button" disabled={!pending} onClick={() => store.completeAnalysis()}>Завершить обработку</button><button type="button" onClick={reset}>Сбросить демо</button></div>
        <h2>Проба сценария</h2><ol><li>Снимай подряд: фото собираются в ленте над затвором.</li><li>Нажми миниатюру для просмотра или сразу «Разобрать» — теперь можно уйти.</li><li>Перезагрузи страницу: задача сохранится.</li><li>Открой результат из лагеря и попробуй уточнение.</li></ol>
        <p>Три оформления меняют только вид камеры и ожидания. Кнопки и сценарий одинаковые.</p>
        <p>Камера, снимки и анализ — заглушки. В браузере сохраняются демозадачи и текст. Таймер моделирует задержку; реальных фоновых запросов нет.</p>
        <p>Уточнение обновляет ту же запись и может менять набор фото. Оценка задана примером по первому снимку; реального совместного анализа изображений здесь нет.</p>
      </aside>}
    </div>
  </section>;
}
