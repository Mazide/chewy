import { CAMP_ART } from './camp-art';


export default {
  title: 'Мастерская/Предметы лагеря',
  id: 'camp-svg',
  parameters: { layout: 'padded' },
};

export const Gallery = {
  name: 'Три стадии · SVG',
  args: { size: 'Крупно' },
  argTypes: { size: { name: 'Размер', control: 'radio', options: ['Крупно', '80 px'] } },
  render: ({ size, folderFilter }) => (
    <main style={{ maxWidth: 1050, margin: 'auto', padding: 16, background: '#f4eddf', color: '#403428', fontFamily: 'system-ui' }}>
      {CAMP_ART.filter(({ id }) => !folderFilter || id === folderFilter).map(({ name: label, id: folder, stages }) => (
        <section key={folder}>
          <h2 style={{ margin: '8px 0', fontSize: 18 }}>{label}</h2>
          <div style={{ display: 'grid', gridTemplateColumns: 'repeat(3, minmax(0, 1fr))', gap: 8 }}>
            {stages.map(([file, state]) => {
              const url = '/camp-svg/' + folder + '/' + file + '.svg';
              return <figure key={file} style={{ margin: '0 0 18px', textAlign: 'center' }}>
                <a href={url} target="_blank" rel="noreferrer" aria-label={label + ' — ' + state}>
                  <img src={url} alt={label + ' — ' + state} style={{ display: 'block', margin: 'auto', width: '100%', height: size === '80 px' ? 80 : 160, objectFit: 'contain' }} />
                </a>
                <figcaption>{state}</figcaption>
              </figure>;
            })}
          </div>
        </section>
      ))}
    </main>
  ),
};

export const FireflyJar = {
  ...Gallery,
  name: 'Банка со светлячками · три стадии',
  args: { ...Gallery.args, folderFilter: 'firefly-jar' },
  argTypes: { ...Gallery.argTypes, folderFilter: { table: { disable: true }, control: false } },
};

export const Animated = {
  name: 'Три стадии · анимация Rive',
  parameters: { layout: 'fullscreen' },
  render: () => <iframe title="Анимация предметов лагеря" src="/camp-idles/index.html"
    style={{ display: 'block', width: '100%', height: '100vh', border: 0 }} />,
};

export const WagonAnimated = {
  name: 'Кибитка · три анимированные стадии',
  parameters: { layout: 'fullscreen' },
  render: () => <iframe title="Кибитка — три анимированные стадии" src="/camp-idles/index.html?asset=wagon"
    style={{ display: 'block', width: '100%', height: '100vh', border: 0 }} />,
};

export const LettuceAnimated = {
  name: 'Листовой салат · три анимированные стадии',
  parameters: { layout: 'fullscreen' },
  render: () => <iframe title="Листовой салат — три анимированные стадии" src="/camp-idles/index.html?asset=lettuce-bed"
    style={{ display: 'block', width: '100%', height: '100vh', border: 0 }} />,
};

export const FireflyJarAnimated = {
  name: 'Банка со светлячками · три анимированные стадии',
  parameters: { layout: 'fullscreen' },
  render: () => <iframe title="Банка — три анимированные стадии" src="/camp-idles/index.html?asset=firefly-jar"
    style={{ display: 'block', width: '100%', height: '100vh', border: 0 }} />,
};

export const BranchHutAnimated = {
  name: 'Шалаш из веток · три анимированные стадии',
  parameters: { layout: 'fullscreen' },
  render: () => <iframe title="Шалаш — три анимированные стадии" src="/camp-idles/index.html?asset=branch-hut"
    style={{ display: 'block', width: '100%', height: '100vh', border: 0 }} />,
};

export const PaperLanternAnimated = {
  name: 'Бумажный фонарик · три анимированные стадии',
  parameters: { layout: 'fullscreen' },
  render: () => <iframe title="Бумажный фонарик — три анимированные стадии" src="/camp-idles/index.html?asset=paper-lantern"
    style={{ display: 'block', width: '100%', height: '100vh', border: 0 }} />,
};

export const TomatoBedAnimated = {
  name: 'Помидорная грядка · три анимированные стадии',
  parameters: { layout: 'fullscreen' },
  render: () => <iframe title="Помидорная грядка — три анимированные стадии" src="/camp-idles/index.html?asset=tomato-bed"
    style={{ display: 'block', width: '100%', height: '100vh', border: 0 }} />,
};

export const TripodPotAnimated = {
  name: 'Тренога с котелком · три анимированные стадии',
  parameters: { layout: 'fullscreen' },
  render: () => <iframe title="Тренога с котелком — три анимированные стадии" src="/camp-idles/index.html?asset=tripod-pot"
    style={{ display: 'block', width: '100%', height: '100vh', border: 0 }} />,
};

export const KettleFireAnimated = {
  name: 'Чайник на крюке · три анимированные стадии',
  parameters: { layout: 'fullscreen' },
  render: () => <iframe title="Чайник на крюке — три анимированные стадии" src="/camp-idles/index.html?asset=kettle-fire"
    style={{ display: 'block', width: '100%', height: '100vh', border: 0 }} />,
};

export const CookingFires = {
  name: 'Походные костры · сравнение',
  parameters: { layout: 'fullscreen' },
  render: () => <iframe title="Походные костры" src="/camp-idles/index.html?collection=fires"
    style={{ display: 'block', width: '100%', height: '100vh', border: 0 }} />,
};

export const VegetableSpitAnimated = {
  name: 'Овощи на вертеле · три анимированные стадии',
  parameters: { layout: 'fullscreen' },
  render: () => <iframe title="Вертел — три стадии" src="/camp-idles/index.html?asset=vegetable-spit"
    style={{ display: 'block', width: '100%', height: '100vh', border: 0 }} />,
};

export const FlatbreadHearthAnimated = {
  name: 'Лепёшка на камне · три анимированные стадии',
  parameters: { layout: 'fullscreen' },
  render: () => <iframe title="Лепёшка на камне — три стадии" src="/camp-idles/index.html?asset=flatbread-hearth"
    style={{ display: 'block', width: '100%', height: '100vh', border: 0 }} />,
};
