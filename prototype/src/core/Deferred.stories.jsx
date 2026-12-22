import { ScreenStudy } from './ScreenStudy.jsx';
import './finished-app.css';

export default {
  title: 'Онбординг',
  id: 'deferred-intro',
  component: ScreenStudy,
  parameters: { layout: 'padded', controls: { disable: true } },
  render: args => <ScreenStudy key={JSON.stringify(args)} presentation="content" reviewMode="onboarding" initialCoins={0} initialPath="first" initialEmpty {...args} />,
};

export const Welcome = { name: 'Первый запуск', args: { initialScreen: 'welcome', journalCamp: true }, parameters: { __id: 'core-sandbox--welcome', layout: 'fullscreen' } };
export const Name = { name: 'Имя', args: { initialScreen: 'name' }, parameters: { __id: 'core-sandbox--name' } };
export const Reminders = { name: 'Напоминания · отдельная проба', args: { initialScreen: 'reminders' }, parameters: { __id: 'core-sandbox--reminders' } };

export const OriginalWelcome = { name: 'Первый запуск · было (29 октября)', args: { initialScreen: 'welcome', onboardingVersion: 'original' } };
