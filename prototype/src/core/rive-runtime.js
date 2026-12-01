let runtimePromise;
const buffers = new Map();

export function loadRiveRuntime() {
  if (!runtimePromise) {
    runtimePromise = (async () => {
      if (!window.rive) await new Promise((resolve, reject) => {
        const script = document.createElement('script');
        script.src = '/hero-actions/vendor/rive.js';
        script.onload = resolve;
        script.onerror = () => { script.remove(); reject(new Error('Не загрузилось движение лагеря.')); };
        document.head.append(script);
      });
      window.rive.RuntimeLoader.setWasmUrl('/hero-actions/vendor/rive.wasm');
      window.rive.RuntimeLoader.setWasmFallbackUrl('/hero-actions/vendor/rive_fallback.wasm');
      await window.rive.RuntimeLoader.awaitInstance();
      return window.rive;
    })().catch(error => { runtimePromise = null; throw error; });
  }
  return runtimePromise;
}

export function loadRiveAsset(url) {
  if (!buffers.has(url)) buffers.set(url, fetch(url)
    .then(response => { if (!response.ok) throw new Error('Не загрузился предмет.'); return response.arrayBuffer(); })
    .catch(error => { buffers.delete(url); throw error; }));
  return buffers.get(url);
}
