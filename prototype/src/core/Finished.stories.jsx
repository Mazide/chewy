import { useSyncExternalStore } from 'react';
import { ScreenStudy } from './ScreenStudy.jsx';
import './finished-app.css';

const compactViewport = window.matchMedia('(max-width: 359px), (max-height: 720px)');
const subscribe = listener => {
  compactViewport.addEventListener('change', listener);
  return () => compactViewport.removeEventListener('change', listener);
};

function FinishedApp({ galleryOnlyPreview = false }) {
  const compact = useSyncExternalStore(subscribe, () => compactViewport.matches);
  return <main className="chewy-app" aria-label="Чуви" lang="ru">
    <ScreenStudy presentation="app" initialScreen="camp" reviewMode="prototype" galleryOnlyPreview={galleryOnlyPreview} reviewDevice={compact ? 'compact' : 'standard'} />
  </main>;
}

export default {
  title: 'Чуви',
  id: 'chewy',
  parameters: { layout: 'fullscreen', controls: { disable: true } },
};
export const App = { name: 'Готовый дизайн', render: () => <FinishedApp /> };
export const WithoutCamera = { name: 'Без доступа к камере', render: () => <FinishedApp galleryOnlyPreview /> };
