# chewy — реестр ассетов

> Что используется, откуда взято, где лежит. Как делать новый предмет — [CAMP_ASSET_PIPELINE](CAMP_ASSET_PIPELINE.md).
> «Используется» = подключено к Storybook или native; художественная приёмка — отдельно.

Общий ориентир стиля — исходный герой: тонкая спокойная линия, плоские матовые заливки,
без глянца. Генерации — встроенный ImageGen / Nano Banana 3 (`gemini-nano-banana-3`, до 10 декабря 2026 — Nano Banana Pro `gemini-3-pro-image`),
видео — Runway Gen-4.5. Промпты и референсы хранятся в манифестах рядом с файлами.

## Native (`chewy/chewy/`)

| Файл | Назначение |
|---|---|
| `AppIcon.icon` | Главная иконка приложения для Icon Composer из Xcode: Чуви с обычной внешностью ест тост с дольками авокадо и яичницей. Светлый и тёмный фон заданы, прозрачный и одноцветный вид система делает сама; все виды без сборки рисует `ictool` из Icon Composer. Прежние рисунки (`egg.icon`, `hug.icon`, `cub.icon`) и логотип-яйцо без фона (`egg-logo*.svg`) — в `content-pipeline/art-review/app-icon/`; там же в `more/` ещё десять вариантов, номера как на [листе](exports/app-icon-more.jpg) |
| `HomeIcons/chewy-*.png` | Та же иконка для каждого вида Чуви: кожа, причёска, шляпа, очки, усы — 1200 видов по 120 и 180 точек, 128 цветов. Рубашка всегда молочная, веснушек нет. Список для iOS — `CFBundleAlternateIcons` в `Config/Info.plist`, нужную выбирает `HomeIcon.swift`. Экспорт вместе с `AppIcon.icon` — `tools/export_home_icons.mjs`, герой берётся из компонентов Storybook, тост и довольное лицо нарисованы в самом скрипте |
| `StoryArt/StoryDesign.json` | Данные истории: места сцены лагеря, блюда-примеры с продуктами, компоненты и альтернативы, стоянки, сады |
| `StoryArt/MirrorCatalog.json`, `StoryArt/MirrorLayers.pdf` | Каталог зеркала и векторные слои героя (506 × 1060, одна страница — один слой); `torso/*` — торс без рукавов и кистей для рук занятий из `JourneyLife.jsx`. Экспорт — `tools/export_mirror_art.mjs` (по умолчанию текущий коммит), `tools/export_mirror_hero.py` |
| `StoryArt/StyleV1/*.svg` | Рисунки стиля v1: стадии предметов лагеря во всех обликах и фонарей (`v1-<предмет>-<стадия>`, с движением — `-motion`, переход в стадию — `-arrive`), шесть питомцев (`v1-pet-*`), значки меню (`v1-icon-*`). Выгрузка из Storybook — `prototype/scripts/export-style-art.mjs`, рисует `VectorArt.swift` |
| `StoryArt/Journey/journey-stop-*.svg` | Земля 27 стоянок путешествия из `JourneyBackdrop.jsx` с движением травы, ряби и мельницы в SMIL. Выгрузка — `prototype/scripts/export-journey-backdrops.mjs`, рисует `VectorArt.swift` (растягивает на весь экран), небо и воздух — `JourneyBackdrop.swift` |
| `StoryArt/CampArt.xcassets`: `v1-terrain-*`, `v1-details-*`, `v1-ground-*` | Фоны стиля v1: местность без неба, детали и маска земли для утреннего света, 1320 × 2854, восемь сцен. Выгрузка из Storybook — `prototype/scripts/export-style-backdrops.mjs`; небо и свет времени суток рисует `StyleBackdrop.swift` |
| `StoryArt/variant-quiet-lake.apng` | Анимированный фон «Озеро в движении» |
| `StoryArt/CampArt` | Растровые слои лагеря. `camp-tent-ground`, `camp-fire-ground` — земля под палаткой и костром, растр из `prototype/src/core/camp-tent-ground.svg` и `camp-fire-ground.svg` |

Кадры первого нативного прототипа из приложения убраны. 121 кадр героя 506 × 1060 лежит в
`content-pipeline/hero-idle.spriteatlas`: от него отталкиваются пробы Rive и каталог референсов. Фон (242 кадра)
удалён: он нарезан из `assets/klbackground.mp4` и пересобирается `tools/video_to_spritesheet.py`.

## Storybook (`prototype/public/assets/`)

| Набор | Файлы | Подключение |
|---|---|---|
| Герой | `sandbox/archive-reference/hero_idle_sheet.png`, первый кадр | `sandbox-assets.js` |
| Базовый лагерь | `sandbox/camp-v3-flat/`: background, tent, fire, kettle, dog, map, backpack | `sandbox-assets.js`; промпты — `sandbox-flat-generation.json` |
| Развитие лагеря | `camp-growth/initial-v1.png`, `developed-v1.png` | `camp-growth.js`; [атласы](exports/camp-growth-atlases-2026-10-26.md) |
| Rive-компоненты | `camp-states/*.riv` из `content-pipeline/rive/camp-daily-states` | `camp-daily-states.js` |
| Фото еды | `screen-studies/meal.png`, `breakfast.png`, `chicken.jpg` | `study-content.js`; промпты — `study-generation.json` |
| Предметы и темы | `screen-studies/flowers.png`, `lantern.png`, `owl.png`, `theme_lab.png`, `theme_magic.png` | `StudyMedia.jsx` |
| Мир и путь | `screen-studies/journey-*.png`, `camp-{lake,grove,meadow,mushroom,coast,canyon,alpine,snow}-v1.png` | `journey-world.js`; [генерация](exports/journey-world-generation-2026-10-25.md), [биомы](exports/journey-nine-biomes-generation-2026-10-25.md) |
| Жизнь лагеря | `camp-life/`: атласы WebP птицы, бабочки, облака, цветов, палатки, лампы, огня | `CampLife.jsx`, `camp-life.json`, `bird-flight.js` |
| Анимации вариантов | `variant-motion/`: 21 WebP + постеры (из 27 роликов Gen-4.5; 6 исключены) | `VariantMotion.jsx`, `variant-motion.json`; экспорт — `tools/export_variant_animations.py` |
| Шляпы находок | SVG-накладки в `Headwear.jsx`: панама, походная шляпа | Лагерь, карта, окрестности, рюкзак |
| Оформления сада | `GardenAppearance.jsx` из атласов и `flowers.png` | Рюкзак |
| Фоны примерки | Восемь фонов лагеря с движением (побережье, луг, роща, озеро, горы, пустыня, пляж, хвойный лес) | `camp-backgrounds--*` |

Контактные тени, трава, тарелки, символы состояний рисуются интерфейсом. Границы PNG — в `*-bounds`.

## Rive-проекты (`content-pipeline/rive/`)

| Проект | Что внутри | Где используется |
|---|---|---|
| `camp-daily-states` | Четыре `.riv` (палатка, костёр, растения, лампа), три ступени, редактируемые RML-мастера | Storybook лагерь |
| `chewy-camp` | Векторный Чуви 506 × 1060 по `art-review/camp-svg-v1/chewy/chewy.svg`: обычный цикл, 10 жестов, 3 походки | Примерка лагеря, `workshop--chewy-camp` |
| `camp-svg-idles` | Rive-проект движения предметов по SVG из `art-review/camp-svg-v1` | Галерея `camp-svg--animated` |
| `hero-actions` | Управляемый риг Чуви: `action`, `outfit`, `prop`, `rootX/Y`, `facing`; два комплекта одежды, палочка | Стенд `workshop--hero-actions` |
| `hero-editable` | Ручной векторный мастер героя `scene.rml`, `.rev` экспорт/импорт с резервной копией | Источник для `camp-scene-vector`, `hero-wardrobe` |
| `hero-wardrobe` | Исходный и походный комплекты на общем idle | Технический черновик |
| `hero-vector-reference` | 11 поз старого видео на векторном риге; `chewy-vector.riv` 14 627 байт | Стенд «вектор по видео» |
| `hero-motion-pilot`, `hero-video-pilot` | Приветствие рукой (не принято); растровые кадры видео в `.riv` | Стенды Мастерской |
| `motion-pilot` | Растения с костями и запаздыванием; `pipeline.py run` — единый выпуск с QA | Стенд «до и после движения» |
| `campfire-base`, `campfire`, `campfire-arrow2` | Векторный костёр по `fire.png`; пять состояний (технический пример); брифы Arrow 2 | Не подключены |
| `camp-scene-vector` | Поляна с пятью artboard (палатка, герой, пёс, костёр, чайник), 375 518 байт | Локальный просмотрщик |

Rive CLI 1.8.0. Команды сборки и проверки — `content-pipeline/README.md` и README каждого проекта.
Мастер героя в облаке: [Rive Editor](https://editor.rive.app/file/hero-editable/2696405).

## Финальные растры и SVG (`content-pipeline/art-review/`)

`camp-png-final/` — по одному PNG на стадию принятых предметов (палатка, костёр, фонарь,
ромашки, грядки и др.); `camp-svg-v1/` — послойные SVG. Статусы папок:
`in-progress` → `for-review` → `camp-png-final`. Общий промпт — `content-pipeline/prompts/camp-style.txt`,
кадр лагеря для референса — `prompts/camp-scene.png`.

## Генерации вне Git (`content-pipeline/workspace/`)

- `batches/variants-2026-10-29/` — 60 статичных PNG (жильё, растения, питомцы, светильники,
  очаги, фоны), `revised-v6/` — 12 исправленных; манифесты с промптами и SHA-256.
- `batches/variants-2026-10-29/animated-v1/` — 27 роликов Gen-4.5 по 5 с (1620 кредитов);
  `review-notes.json` отмечает 6 неудач: гамак, горох, щенок, кот, луна, бухта.
- `exports/camp-life-2026-10-29/` — цветы, палатка, лампа, птица, бабочка, облака: 749 RGBA-кадров,
  lossless WebP, MP4, паспорта.

## Архив (`prototype/archive/`, `assets/`)

| Где | Что |
|---|---|
| `prototype/archive/sandbox-variants/camp-v1/`, `camp-v2/` | Предыдущие лагеря, герои, белка, версии пса |
| `prototype/archive/screen-studies/forest-path-v1.png` | Перспективный эскиз дороги |
| `prototype/archive/legacy-prototype/` | Старый прототип, паки A–C, web-спрайтшит героя |
| `prototype/archive/storybook-before-cleanup/` | Исходные 51 история |
| `assets/`, `assets/output/` | Исходные видео (`idle.mov`), изображение героя и спрайтшит раннего спайка |
| `archive/camp-asset-studies/` | Черновые серии предметов и история генерации |

Манифесты ранних генераций — `prototype/src/core/sandbox-prompts.json`, `sandbox-generation*.json`,
`sandbox-dog*-generation.json`.

## Инструменты

- `tools/export_mirror_art.mjs`, `tools/export_mirror_hero.py` — слои зеркала в PDF и каталог.
- `tools/export_home_icons.mjs`, `tools/export_home_icons.py` — иконки приложения для всех видов Чуви и их список.
- `tools/export_camp_life_assets.py`, `tools/export_campfire_sprites.py`, `tools/export_variant_animations.py` — атласы из видео.
- `tools/video_to_spritesheet.py` — видео → кадры/спрайтшит.
- `prototype/scripts/export-provision-vectors.mjs`, `record-camp-life.mjs`.
- `content-pipeline/pipeline.py`, `runway.py` — мастерская: импорт, QA, Runway API.

## Референсы и экспорты

`docs/references/` — референс владельца по композиции ([лагерь](references/camp-layout-2026-10-24.png),
[жизнь лагеря](references/camp-life-reference-2026-11-02.png)).
`docs/exports/` — скриншоты, видео и журналы генераций по датам; сравнения native и Storybook —
`native-*.jpg`. Записи ревью: `chewy-product-review-2026-11-05-v2.mp4`, `chewy-hero-actions-2026-11-02.mp4`,
`chewy-camp-three-states-2026-11-06.mp4`.
