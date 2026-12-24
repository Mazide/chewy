# chewy

iOS-тамагочи про еду: юзер фоткает приём пищи, AI оценивает состав тарелки,
герой и лагерь живут от качества питания. SwiftUI + Rive, соло-инди проект.

Приложение называется **Nom Diaries**: так оно говорит о себе на экранах, подписано под иконкой и будет
названо в App Store. Героя зовут Chewy, по-русски Чуви. `chewy` осталось именем проекта в коде: папки, схемы,
переменные и ID приложения людям не видны.

## Сборка

- Проект: `chewy/chewy.xcodeproj`, схема `chewy`, iOS Simulator.
- Проверка сборки: `xcodebuild -project chewy/chewy.xcodeproj -scheme chewy -destination 'generic/platform=iOS Simulator' build`. Для запуска выбрать установленный симулятор.
- Нативный вход воспроизводит историю «Чуви → Готовый дизайн» (`chewy--app`); лагерь переходит на «B · В стиле Чуви» (`chewy--style-camp-v-1`) по шагам из [STATUS](docs/STATUS.md). Сейчас в нём раскладка, меню, рисунки и фоны стиля v1. Предметы, питомцы и значки — SVG стиля v1 с движением из Storybook, их рисует `chewy/chewy/VectorArt.swift`; фон — плиты местности из Storybook, небо и свет времени суток над ними рисует `chewy/chewy/StyleBackdrop.swift`. У грибного леса и снежного перевала плит v1 нет, там прежний растр. В симуляторе камера, галерея и ответы берут примеры этой истории. На телефоне камера и галерея настоящие. В Debug без подключённого сервера отвечает демо, ключ для запуска не нужен. Release спрашивает сервер, вписанный в сборку, и демо не подставляет.
- Значения сборки (адрес и токен сервера, партнёр анализа, политика приватности, ключ TelemetryDeck) — `chewy/Config/Chewy.xcconfig`. В git он пустой; свои значения — в `chewy/Config/Chewy.local.xcconfig`, git его не видит. Адреса без `https://`. Архив без `CHEWY_SERVER` не собирается, обычная сборка Release предупреждает. Подробно — `server/README.md`, «Для беты».
- Приложение на английском, русский — если он выбран на телефоне. Слова экранов — `chewy/chewy/Localizable.xcstrings`, слова общих данных — `Story.xcstrings`. Новая фраза пишется в коде по-английски и получает русскую пару; `LanguageTests` проверяет обе стороны.
- В Debug для примерки других исходов в схеме Xcode можно задать `CHEWY_STORY_CAMERA=denied` или `CHEWY_STORY_OUTCOME=offline|error|timeout|notFood|uncertain`. Для проверки находки выбрать маршрут и при следующем запуске передать `CHEWY_STORY_ACTIVITY_TOTAL=2000` (накопленные демошаги за день).
- В Debug `CHEWY_STORY_PHOTOS=examples|own` выбирает примеры блюд или свои снимки (без неё: симулятор — примеры, телефон — свои). `CHEWY_STORY_PICK=meal|breakfast|chicken` в режиме своих снимков подставляет пример вместо системной галереи: её элементы UI-тест видит, но нажать может только на точку экрана, как в `ReleaseWalkTests`.
- В Debug `CHEWY_ANALYSIS_SERVER=http://127.0.0.1:8787` отправляет записи на запущенный сервер анализа вместо демо; без переменной работает строка, сохранённая в листе «Сервер разбора» (меню под названием места). Телефон подключается строкой, которую печатает `python3.11 -m server.phone` (Tailscale + токен), см. `server/README.md`. Сквозные тесты с сервером mock (`chewyTests/ServerRoundTripTests` и UI-тест `testOwnPhotoIsAnalysedByTheLocalServer`) включаются переменной `TEST_RUNNER_CHEWY_ANALYSIS_SERVER=<адрес>` у `xcodebuild test`, без неё пропускаются.
- В Debug `CHEWY_ANALYSIS_PARTNER=gemini|none` решает, кого назовёт страница согласия. Она появляется только с подключённым сервером: демо снимки никуда не отправляет. `CHEWY_TEST_USAGE=1` включает в тестовой сессии счётчик, который никуда не отправляет, `CHEWY_TEST_SAVE=<содержимое файла>` начинает её с готового сохранения.
- В Debug `CHEWY_STORY_INTRO=1` показывает знакомство с Чуви заново при этом запуске. Без неё его видит только новый лагерь; UI-тесты со своей сессией начинают в лагере.
- В Debug `CHEWY_STORY_HOUR=0…23` ставит час лагеря: свет, сон Чуви и его распорядок; без неё он идёт по часам телефона. `CHEWY_STORY_WEATHER=clear|cloudy|rain` задаёт погоду, `CHEWY_STORY_STAGE=0|1|2` ставит все предметы лагеря на одну ступень, как Controls историй B.
- В Debug `CHEWY_STORY_ACTION=water|warm|stock|pet|joy|peek|sleep|rest` ставит занятие Чуви на стоянке, `CHEWY_STORY_WALK` с тем же значением — через две секунды после запуска, чтобы увидеть ходьбу к месту занятия.
- UI-тесты схемы `chewy` используют отдельные сохраняемые сессии. Они идут на английском; на русском — с переменной `TEST_RUNNER_CHEWY_LANGUAGE=ru`. Unit-тесты логики — таргет `chewyTests`: `xcodebuild test -project chewy/chewy.xcodeproj -scheme chewy -only-testing:chewyTests -destination 'platform=iOS Simulator,name=iPhone 17'`.
- Release целиком проходит UI-тест `ReleaseWalkTests` схемы `chewy-release`: знакомство, снимки из системной галереи, согласие, разбор, лагерь, напоминание, отзыв согласия. Нужны симулятор, на котором Chewy ещё не запускали, с двумя снимками еды (`xcrun simctl addmedia`), и запущенный сервер: `xcodebuild test -project chewy/chewy.xcodeproj -scheme chewy-release -destination 'platform=iOS Simulator,id=<симулятор>' CHEWY_SERVER=127.0.0.1:8787 CHEWY_SERVER_TOKEN=<токен> CHEWY_ANALYSIS_PARTNER=`. В схеме `chewy` этот тест пропускается.
- Storybook: `cd prototype && npm run dev`; тесты `npm test`, сборка `npm run build`. Телефон — `npm run mobile -- --sudo` (HTTPS через Tailscale), см. `prototype/README.md`.
- Сервер анализа: `python3.11 -m server.app` (`--provider mock|ollama|gemini`); для телефона `python3.11 -m server.phone`; тесты `python3.11 -m unittest discover -s server -t .` (системный `python3` старше и даёт ложные падения).
- Локальная модель только называет продукты по-английски; названия для человека (английское и русское), направления и вопросы к блюду — таблица `server/foods.py`. Ошибки названий и вклада исправлять там, правила — [docs/NUTRITION.md](docs/NUTRITION.md).

## Документы

| Документ | Что внутри |
|---|---|
| [docs/STATUS.md](docs/STATUS.md) | Что сделано и работает сейчас |
| [docs/DESIGN.md](docs/DESIGN.md) | Правила продукта |
| [docs/APP_LOGIC.md](docs/APP_LOGIC.md) | Логика iOS: данные, хранение, анализ, правила, порядок работы |
| [docs/USER_FLOW.md](docs/USER_FLOW.md) | Переходы, сохранение, проверенные сценарии |
| [docs/DECISIONS.md](docs/DECISIONS.md) | Почему принято решение, одной строкой |
| [docs/BETA_REVIEW.md](docs/BETA_REVIEW.md) | Бета: что решить владельцу и все английские тексты |
| [docs/VALIDATION.md](docs/VALIDATION.md) | Метрики и пороги беты, заморожены |
| [docs/SCREEN_STUDIES.md](docs/SCREEN_STUDIES.md) | Что есть в Storybook и чем проверяется |
| [docs/ASSETS.md](docs/ASSETS.md) | Медиа, Rive-ассеты, происхождение |
| [docs/FOOD_ANALYSIS_ARCHITECTURE.md](docs/FOOD_ANALYSIS_ARCHITECTURE.md) | Сервер анализа и контракт для клиента |
| [docs/NUTRITION.md](docs/NUTRITION.md) | Источники по питанию, на которые опирается оценка |
| [docs/CAMP_ASSET_PIPELINE.md](docs/CAMP_ASSET_PIPELINE.md) | Как сделать предмет лагеря: растр → SVG → Rive |

`docs/exports/` и `docs/references/` — медиа для ревью и происхождение материалов.

## Инварианты дизайна (нарушать нельзя ни в коде, ни в копирайте)

1. **Без цифр питания**: никаких ккал/граммов БЖУ/процентов питания в UI. Питание — через вид героя, речь, визуальные запасы и тарелку секторами. Непищевые числа (монеты, цены, даты, множитель регулярности) разрешены владельцем 2026-10-29.
2. **Герой никогда не умирает**: дно деградации — `starving`. Никаких game over.
3. **Еда не ухудшает состояние героя**: любой лог = стрик жив + минимум энергии. Никаких `sluggish` / `stuffed`, вялости или реплик о тяжести и переедании из-за состава еды или размера порции. Подтверждено владельцем 2026-10-25.
4. **Деградация только за молчание** (нет лога), и только днём (quiet hours — герой спит).
5. **Без стыда в текстах**: герой — друг, не тренер и не диетолог. Никаких «ты переел», «плохая еда», диет-лексики.
6. **Рост не отнимается**: накопленный прогресс (рост, коллекция, стрик-рекорд) назад не откатывается.

## Правила работы

- Доки на русском, код и коммиты на английском.
- Тюнинг-цифры живут в коде (`chewy/chewy/Logic/GameConfig.swift` и `prototype/src/core/demo-config.js`). В доках на них только ссылаться, не дублировать.
- Вклад еды и слова разбора одинаковы в iOS и Storybook: правило или текст меняется сразу в обоих, вместе с общими примерами `chewy/chewyTests/MealRuleCases.json`. Правила и реплики состояний Чуви — так же, с `chewy/chewyTests/HeroCases.json`; слова знакомства — с `chewy/chewyTests/IntroCases.json`. Общие примеры сверяют русские слова; английская пара каждой фразы живёт только в приложении. Мимика и живая голова Чуви на стоянке — раздел `hero` в `chewy/chewy/StoryArt/StoryDesign.json` и формулы `chewy/chewy/HeroFace.swift`; `prototype/src/core/hero-life.test.mjs` сверяет их с `ChewyFace.jsx` и `journey-camp.css`. Распорядок Чуви на стоянке — `prototype/src/core/camp-routine.js` и `chewy/chewy/Logic/CampRoutine.swift` с общими примерами `chewy/chewyTests/RoutineCases.json`; паузы `useCampRoutine.js` сверяет `camp-routine.test.mjs`. Занятия Чуви — раздел `hero.actions` и `HeroArms.swift`: руки, мимика и окно в укрытии сверяет `hero-life.test.mjs` с `JourneyLife.jsx` и `journey-camp.css`; места героя, питомца и окон — `journey.actions` и примеры `actions` в `CampSceneCases.json`; нажатия на предметы — `chosenActivity` в `camp-routine.js` и `CampRoutine.chosen` с примерами `chosen` в `RoutineCases.json`, подписи кнопок — `hero.actions.labels` в `StoryDesign.json` из `actions` в `JourneyLife.jsx`, области — `.journey-hit` из `journey-camp.css`, всё сверяет `camp-routine.test.mjs`; шаги ног — `camp-stride.js` и `CampStride.swift` с общими примерами `chewy/chewyTests/StrideCases.json`, сборку шагающего героя из `CustomChewy.jsx` сверяет `camp-stride.test.mjs`.
- Места предметов в лагере одинаковы в iOS и Storybook: сцена меняется в `prototype/src/core/camp-layout-study.css` и в `chewy/chewy/StoryArt/StoryDesign.json` вместе с общими примерами `chewy/chewyTests/CampSceneCases.json` (их меряет `prototype/scripts/check-camp-scene.mjs`). Места на стоянках путешествия — `prototype/src/core/journey-camp.css` и раздел `journey` в `StoryDesign.json`, примеры — `stops` того же файла.
- Рисунки стиля v1 в приложении — выгрузка из Storybook: при работающем `npm run dev` из `prototype` выполнить `node scripts/export-style-art.mjs`, файлы ложатся в `chewy/chewy/StoryArt/StyleV1`. Unit-тест `VectorArtTests` проверяет, что каждый файл понятен рисовальщику.
- Фоны стиля v1 в приложении — тоже выгрузка из Storybook: из `prototype` выполнить `node scripts/export-style-backdrops.mjs` (сервер не нужен), плиты ложатся в `chewy/chewy/StoryArt/CampArt.xcassets` (`v1-terrain-*`, `v1-details-*`, `v1-ground-*`). Числа неба, облаков, воды, дождя и фильтров времени суток — раздел `backdrop` в `chewy/chewy/StoryArt/StoryDesign.json`; `prototype/src/core/camp-backdrop.test.mjs` сверяет их и то, что `StyleBackdrop.swift` пишет сам, с `CampBackdrop.jsx` и стилями истории.
- Стоянки путешествия в приложении — выгрузка из Storybook: при работающем `npm run dev` из `prototype` выполнить `node scripts/export-journey-backdrops.mjs`, земля 27 стоянок ложится в `chewy/chewy/StoryArt/Journey` (`journey-stop-*`). Небо, птиц и воздух рисует `JourneyBackdrop.swift`; `prototype/src/core/journey-backdrop.test.mjs` сверяет его и раздел `journey` в `StoryDesign.json` с `JourneyBackdrop.jsx` и `journey-camp.css`.
- Иконки приложения — тоже выгрузка из Storybook: из корня выполнить `node tools/export_home_icons.mjs` (сервер не нужен). Скрипт рисует Чуви из `CustomChewy.jsx` во всех видах, которые видны на иконке, и пишет `chewy/chewy/AppIcon.icon`, `chewy/chewy/HomeIcons` и список `CFBundleIcons` в `chewy/Config/Info.plist`. Запускать после новой кожи, причёски, шляпы или очков и после правок лица. Unit-тест `HomeIconTests` проверяет, что у каждого вида из Зеркала есть своя иконка.
- Коммиты/пуши — только по явной команде.
- Новые механики, финальные реплики и арт согласуются с владельцем.
