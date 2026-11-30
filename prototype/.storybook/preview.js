import './mobile-preview.css';

// Opt in only from the standalone mobile entry; keep the review workbench intact.
document.documentElement.classList.toggle('chewy-mobile', new URLSearchParams(window.location.search).get('mobile') === '1');

/** @type { import('@storybook/react').Preview } */
const preview = {
  parameters: {
    options: { storySort: { order: ['Чуви', 'Прототип', 'Онбординг', 'Состояния', 'Мастерская', 'Отложено'] } },
    layout: 'centered',
    controls: {
      matchers: { color: /(background|color)$/i, date: /Date$/i },
    },
    backgrounds: {
      default: 'light',
      values: [
        { name: 'light', value: '#f5f5f5' },
      ],
    },
  },
};

export default preview;
