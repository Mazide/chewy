# Бета: решения и тексты для владельца

> 23 декабря 2026. Во втором разделе всё уже работает так, как написано
> в столбце «Сейчас»: ответ нужен, только если хочется иначе. Без первого раздела бету не раздать.
> Можно отвечать номерами: «1.2 — свой Mac, 2.9 — спрашивать заранее».
> Числа — на 22 декабря, живут они в коде: `server/app.py`, `GameConfig.swift`, `Consent.swift`.

## 1. Чего не хватает для TestFlight

Это есть только у владельца.

| № | Что нужно | Зачем и куда |
|---|---|---|
| 1.1 | Рисунок иконки | Есть: сам Чуви с тостом, см. 2.21 |
| 1.2 | Сервер разбора с адресом в интернете | Чужой телефон не достанет до сервера на твоём компьютере. **Свой Mac с туннелем**: бесплатно, снимки никому не передаются, но Mac должен быть включён, а записи разбираются по одной. **Хостинг и платный ключ Gemini**: работает без твоего компьютера, снимки видит Google; вызов Gemini ещё ни разу не проверен, ключа не было. Адрес, токен и имя партнёра пишутся в `chewy/Config/Chewy.local.xcconfig`, порядок — [server/README](../server/README.md), «Для беты» |
| 1.3 | Страница политики приватности | App Store [требует ссылку](https://developer.apple.com/app-store/review/guidelines/#5.1.1) на неё и в App Store Connect, и внутри приложения. Адрес — туда же, `CHEWY_PRIVACY_POLICY`; без него приложение ссылку не показывает |
| 1.4 | Ключ TelemetryDeck: ID приложения и namespace | Без него пороги из [VALIDATION](VALIDATION.md) не посчитать. Туда же: `CHEWY_TELEMETRY_APP` и `CHEWY_TELEMETRY_NAMESPACE` |
| 1.5 | Запись в App Store Connect, имя приложения, подпись | Имя выбрано: **Nom Diaries**, под иконкой и на экранах уже оно. Завести приложение в [App Store Connect](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-a-new-app) под этим именем. ID приложения остаётся `looseconfetti.chewy`: людям он не виден, а после первой загруженной сборки его [не сменить](https://developer.apple.com/help/app-store-connect/reference/app-information/app-information). На вопрос о шифровании: приложение пользуется только стандартным HTTPS и Keychain |
| 1.6 | Снять еду на своём iPhone | Камера и съёмка настоящей еды на телефоне не проверены: в симуляторе камеры нет, проход шёл через системную галерею |

## 2. Решения

| № | Вопрос | Сейчас | Можно иначе |
|---|---|---|---|
| 2.1 | Кого назвать в согласии | Google Gemini. Если строка партнёра пустая, страница говорит «An AI on the Nom Diaries server» | Зависит от 1.2 |
| 2.2 | Когда спрашивать согласие | После «Save and analyze»: запись и монеты уже сохранены, отказ ничего не отнимает, запись ждёт | На первом экране |
| 2.3 | Отзыв согласия | «Privacy» в меню под названием места. Отправка обрывается сразу, сервер стирает всё присланное, со старого телефона тоже; дневник и лагерь остаются | — |
| 2.4 | Срок хранения на сервере | 30 дней | Короче: меняются `--keep-days` и `Consent.swift` вместе, их сверяет тест |
| 2.5 | Дневной потолок | 20 разборов на телефон и 500 на всех. Лишняя запись ждёт и уходит на следующий день сама | Другие числа: `--daily-limit`, `--daily-total` |
| 2.6 | Возраст | В приложении о возрасте ничего нет. Условия Gemini не разрешают приложения для людей младше 18 | Если выбран Gemini: не звать подростков в бету и поставить возраст в App Store Connect |
| 2.7 | Вчерашние неотправленные снимки | Камера сначала предлагает отправить их в тот день или убрать | — |
| 2.8 | Сохранение не читается | Страница «The camp won’t open»: открыть ещё раз или начать новый лагерь. Старый файл и снимки остаются на телефоне | — |
| 2.9 | События беты | Включены сразу, первый экран о них говорит, выключатель — в «Privacy». Каждое несёт случайный номер телефона, версию, язык и регион; еда, снимки и имена туда не попадают | Спрашивать заранее: осторожнее для Европы, но на 30–50 человек данных почти не останется |
| 2.10 | Параметры событий | Метрики и пороги в [VALIDATION](VALIDATION.md) не тронуты, но таблицу событий я привёл к нынешним правилам: оценки тарелки и реакции в игре больше нет, поэтому `feed` сообщает порцию и число снимков, а имя героя и напоминание приходят с каждым `app_open` | Вернуть прежнюю таблицу: тогда нужны и прежние данные |
| 2.11 | Напоминание | Одно в день, предлагается после первого разбора, время по умолчанию 18:00. В день с фото не приходит, через неделю без визитов замолкает. Нажатие открывает лагерь | Открывать сразу камеру |
| 2.12 | Прогулки рядом | Скрыты вместе с находками и шляпами с прогулок: шаги телефон пока не считает | Подключить шаги отдельной задачей |
| 2.13 | Язык старых записей | Названия продуктов остаются на языке, на котором запись разобрана | — |
| 2.14 | Название блюда | Как его назвала модель: «Burger and fries». При уточнении оно стоит серой подсказкой, своё можно вписать | — |
| 2.15 | Меню «Morning / Day / Evening / Night» | Оставлено, как было | Убрать из беты: человеку оно ничего не объясняет |
| 2.16 | «Tipi» и «Painted tipi» в магазине | Перевод русских названий | «Pole tent» и нейтральный узор: в США расписной типи могут принять за заимствование у коренных народов. Рисунок я не менял |
| 2.17 | «Masculine» и «Feminine» в зеркале | Перевод «Мужское» и «Женское» | «Straight» и «Curvy»: про форму, а не про пол |
| 2.18 | Какие iPhone подойдут | iOS 26.2 и новее, как было | Опустить до 26.0 или 18: нужна отдельная проверка |
| 2.19 | RiveRuntime | Подключён, но код его больше не вызывает: 12 МБ в сборке для симулятора, около 5 МБ на телефоне | Убрать пакет |
| 2.20 | Запись без разбора | Вместо «Cancel the analysis» — «Delete the meal» с предупреждением о снимках: раньше отмена молча удаляла запись вместе с единственной копией фото. В Storybook осталось «Отменить разбор» | Оставлять запись со снимком, но без разбора: нужен новый вид записи |
| 2.21 | Иконка | Сам Чуви ест тост с дольками авокадо и яичницей и доволен. Иконка меняется вместе с его видом: после «Готово» в Зеркале и когда он надевает или снимает шляпу. О каждой смене телефон сообщает своим окном; кнопка «Иконка» в Зеркале оставляет обычную | Менять только по отдельной кнопке; одна иконка для всех, тогда приложение легче |
| 2.22 | Английское имя героя | Прежнее, Chewy: «Hi, I’m Chewy!». Приложение о себе так больше не говорит | До App Store спросить юриста или дать другое имя: Chewy — знак американского зоомагазина, а герой попадёт на снимки экрана. По-русски остаётся Чуви |

Осталось от редизайна: кнопка в рюкзаке надевает вещь сразу («Применить») или сначала
показывает («Примерить»); согласен ли ты с текстами, убранными с экранов в «походном дневнике»;
отличия нажатий на предметы от Storybook; чистить ли тестовые лагеря на твоём симуляторе `iPhone 17`.

## 3. Тексты

Английские тексты — черновик на согласование. Русские прежние, кроме отмеченных точкой «•»: они
появились вместе с новыми экранами. Многоточие стоит вместо имени, числа или блюда.

<!-- texts -->

### Знакомство

| English | Русский |
|---|---|
| Chewy greets you in the clearing by the tent | Чуви встречает тебя на поляне возле палатки |
| Hi, I’m Chewy! | Привет, я Чуви! |
| Come on in! I’m just putting up my tent. Even chickpeas come in handy here. | Заходи! Я как раз ставлю палатку. Тут даже нут пригодится. |
| Try an example | Попробовать на примере |
| Go straight to camp | Сразу в лагерь |
| To get better, Nom Diaries counts visits, meals sent and purchases. Photos, foods and names aren’t part of it. To turn it off, tap the name of the place at camp, then Privacy. | • Чтобы становиться лучше, Nom Diaries считает посещения, отправленные записи и покупки. Снимков, продуктов и имён там нет. Отключить можно в лагере: нажми на название места, затем «Приватность». |
| Tap the chickpeas | Коснись нута |
| Pick a food and see what changes at camp. | Выбери продукт и посмотри, что изменится в лагере. |
| A plate of chickpeas, grains and roasted vegetables | Тарелка с нутом, зерновым гарниром и запечёнными овощами |
| Pick a food in the sample photo | Выбери продукт на учебном фото |
| Before | Было |
| After | Стало |
| Go to my camp | В свой лагерь |
| Chickpeas | Нут |
| Chickpeas and the tent | Нут и палатка |
| Chickpeas have protein. It helps me put up the tent. | В нуте есть белок. Он помогает мне ставить палатку. |
| Grains | Гарнир |
| Grains and the campfire | Гарнир и костёр |
| The grains kept my campfire going. See the first flames? | Зёрна в гарнире поддержали мой костёр. Видишь первое пламя? |
| Veggies | Овощи |
| Veggies and the daisies | Овощи и ромашки |
| Fruits and veggies make the daisies at camp grow. There are buds today! | От овощей и фруктов в лагере растут ромашки. Сегодня появились бутоны. |
| …. Before: …. After: …. | • …. Было: …. Стало: …. |

### Реплики Чуви

| English | Русский |
|---|---|
| Chewy is resting | Чуви отдыхает |
| Chewy is happy | Чуви радуется |
| Chewy is asleep | Чуви спит |
| Chewy says hi | Чуви приветствует тебя |
| Cozy by the fire. | Хорошо у костра. |
| Yay, you’re here! | Ура, ты здесь! |
| Till morning… | До утра… |
| Hi! Good to see you. | Привет! Рад тебя видеть. |

### Согласие и приватность

| English | Русский |
|---|---|
| Privacy | • Приватность |
| May Nom Diaries send your meal photos for analysis? | • Можно отправлять снимки еды на разбор? |
| Your photos and privacy | • Твои снимки и приватность |
| Privacy policy | • Политика приватности |
| You said yes on …. | • Согласие дано … |
| I agree | • Разрешаю |
| Not now | Не сейчас |
| Stop sending photos | • Больше не отправлять снимки |
| Stop sending photos? | • Больше не отправлять снимки? |
| Cancel | Отмена |
| Stop and delete | • Прекратить и удалить |
| Everything you’ve sent will be deleted from the server, and new meals won’t be analyzed until you allow it again. Your journal and your camp stay as they are. | • Всё отправленное удалится с сервера, а новые блюда не будут разбираться, пока ты снова не разрешишь. Дневник и лагерь останутся как есть. |
| What’s sent | • Что отправляется |
| Your meal photos, the name, notes and portion you add, the time and time zone, the app’s language, and a random ID for this iPhone. Location data is removed from the photos first. | • Снимки еды, название, заметки и порция, которые ты укажешь, время и часовой пояс, язык приложения и случайный номер этого iPhone. Данные о месте съёмки удаляются заранее. |
| Who sees them | • Кто их увидит |
| How long they’re kept | • Сколько хранится |
| The server deletes everything after … day. Your journal stays on this iPhone. / The server deletes everything after … days. Your journal stays on this iPhone. | • Сервер удаляет всё через … день. Дневник остаётся на этом iPhone. / Сервер удаляет всё через … дня. Дневник остаётся на этом iPhone. / Сервер удаляет всё через … дней. Дневник остаётся на этом iPhone. / Сервер удаляет всё через … дня. Дневник остаётся на этом iPhone. |
| If you change your mind | • Если передумаешь |
| Tap the name of the place at camp, then Privacy. Everything you’ve sent will be deleted from the server. | • Нажми на название места в лагере, затем «Приватность». Всё отправленное удалится с сервера. |
| Please keep people and documents out of the picture. | • Пусть в кадре не будет людей и документов. |
| Help make Nom Diaries better | • Помочь Nom Diaries стать лучше |
| Nom Diaries counts visits, meals sent (how many photos and what portion) and purchases under a random ID, along with the app version, language and region. The photos themselves, foods and names are never part of it. | • Nom Diaries считает посещения, отправленные записи (сколько снимков и какая порция) и покупки под случайным номером, а ещё версию приложения, язык и регион. Самих снимков, продуктов и имён там нет. |
| An AI on the Nom Diaries server. Nobody else gets them. | • ИИ на собственном сервере Nom Diaries. Больше никто. |
| The Nom Diaries server and …, an AI that recognizes the food. It may keep a copy for a limited time to check for misuse. | • Сервер Nom Diaries и … — ИИ, который узнаёт продукты. Он может хранить копию ограниченное время, чтобы выявлять нарушения. |

### Напоминание

| English | Русский |
|---|---|
| Photo reminder | Напоминание о фото |
| Off in Settings | • Выключено в Настройках |
| Want a photo reminder? | Напомнить о фото? |
| Pick a good time for the next get-together. | Выбери удобное время для следующей встречи. |
| Later | Позже |
| Set it up | Настроить |
| When would you like a reminder? | Когда напомнить о фото? |
| Close | Закрыть |
| Notifications from Nom Diaries are off in Settings. Turn them on there, and the reminder will work. | • Уведомления от Nom Diaries выключены в Настройках. Включи их там — и напоминание заработает. |
| Open Settings | • Открыть Настройки |
| Reminder time | • Время напоминания |
| It comes once a day and skips the days that already have a photo. | • Приходит раз в день и пропускает дни, где уже есть фото. |
| Save | Сохранить |
| Turn off | Выключить |
| … is waiting by the campfire. Stop by? | … ждёт у костра. Заглянешь? |
| Chewy | Чуви |

### Лагерь и заметки первых дней

| English | Русский |
|---|---|
| Back to the result | К разбору |
| Time of day | Время суток |
| Auto | Авто |
| Time of day and privacy | • Время суток и приватность |
| Chewy found a new hat | Чуви нашёл новую шляпу |
| See the finds | Посмотреть находки |
| This is your camp | Это твой лагерь |
| A new day at camp | В лагере новый день |
| Take a look around, or add your first meal to the journal. | Можно осмотреться или добавить первое блюдо в дневник. |
| The tent is waiting to be put up again today. Your things are still with you, and past days are there to revisit on your journey. | Сегодня палатка снова ждёт сборки. Твои вещи с тобой. Прошлые дни можно посмотреть на пути. |
| Add a meal | Добавить еду |
| Got it | Понятно |
| Today | Сегодня |
| Open today’s food journal | Открыть дневник еды за сегодня |
| Backpack | Рюкзак |
| Mirror | Зеркало |
| Added by this meal | Вклад блюда |
| Same stage · … | Та же стадия · … |
| Couldn’t open your saved camp. | Не удалось открыть сохранённый лагерь. |
| Couldn’t save the changes. Please try again. | Не удалось сохранить изменения. Попробуй ещё раз. |

### Съёмка и запись перед отправкой

| English | Русский |
|---|---|
| Couldn’t take the photo | Не получилось сделать снимок |
| Couldn’t add the photo | Не удалось добавить снимок |
| Please try again. | Попробуй ещё раз. |
| Try another photo. | Попробуй другой снимок. |
| Leave this meal? | Выйти из записи? |
| Discard the changes? | Отменить изменения? |
| Save and analyze | Сохранить и разобрать |
| Keep editing | Продолжить |
| The photos of this meal haven’t been sent yet. | Снимки этой записи ещё не отправлены на разбор. |
| The previous result stays in the journal. | Прежний разбор останется в дневнике. |
| Back to editing | К уточнению |
| Adding the photo | Добавляем снимок |
| The camera isn’t available | Камера недоступна |
| Pick one or more photos of this meal. | Выбери один или несколько снимков этого блюда. |
| Choose from your photos | Выбрать из галереи |
| Photo library | Галерея |
| Take a photo | Снять блюдо |
| Take another photo | Снять кадр |
| Back to the meal | К записи |
| +… for this meal | +… за запись |
| Up to … photos per meal. | В одной записи до … снимков. |
| Name of the dish | Название блюда |
| Ingredients, sauce or portion size | Состав, соус или размер порции |
| For example, yogurt sauce | Например, соус с йогуртом |
| Send the update | Отправить уточнение |
| The journal shows the previous result until the update is ready. | Пока идёт уточнение, в дневнике виден прежний разбор. |
| Retake | Переснять |
| Replace from the library | Заменить из галереи |
| Remove the photo | Убрать фото |
| Photo options | Действия со снимком |
| Photo … of … | Фото … из … |
| Another photo of this meal | Ещё фото этого блюда |
| Another from the library | Ещё из галереи |
| Bring the photo back | Вернуть снимок |
| Back to this meal | Назад к записи |
| Pick one photo | Выбери один кадр |
| Pick photos of one meal | Выбери фото одного блюда |
| Choose a photo: … | Выбрать фото: … |
| Replace the photo | Заменить снимок |
| Add photos | Добавить фото |
| Add photo · … / Add photos · … | Добавить фото · … |
| Portion: … | Порция: … |
| This meal hasn’t been sent yet | • Это блюдо ещё не отправлено |
| Send it, and it will go on that day’s page. New photos will start a meal for today. | • Отправь его — оно попадёт на страницу того дня. Новые снимки станут сегодняшним блюдом. |
| Remove the photos | • Убрать снимки |
| Remove these photos? | • Убрать эти снимки? |
| Keep them | Оставить |
| They haven’t been sent anywhere, so the meal won’t be in the journal. You keep the coins. | • Они никуда не отправлены, поэтому блюда не будет в дневнике. Монеты останутся. |

### Запись и разбор

| English | Русский |
|---|---|
| Small | Небольшая |
| Regular | Обычная |
| Large | Большая |
| … and … more | … и ещё … |
| Several food groups together | Разные группы вместе |
| This helps the camp | Есть вклад |
| Meal saved | Еда записана |
| Some ingredients are unclear | Состав понятен частично |
| Needs a few details | Нужны детали |
| You can fill in the other ingredients. | Остальные ингредиенты можно уточнить. |
| Add the ingredients to get a result. | Укажи ингредиенты, чтобы разобрать блюдо. |
| In the photo | На фото |
| Added by you | С твоих слов |
| Not clear yet | Неясно |
| fiber-rich carbs | углеводы с клетчаткой |
| unsaturated fats | ненасыщенные жиры |
| fruits and vegetables | овощи и фрукты |
| Some details are missing | Есть что уточнить |
| Room for some veggies | Можно добавить овощи |
| A mix of food groups | Разные группы на месте |
| The day is taking shape | День складывается |
| Some ingredients are still unknown. Adding them fills in the picture of the day. | Часть состава ещё неизвестна. Уточнения помогут собрать картину дня. |
| A salad or a veggie side would go well with your next meal. | К следующему обеду можно добавить салат или овощной гарнир. |
| Your meals have …. | В записях есть …. |
| The first foods are in the journal. More meals will show how the groups come together. | Первые продукты уже в дневнике. Остальные записи помогут увидеть сочетание групп. |
| Nom Diaries needs your OK | • Нужно твоё разрешение |
| The photos are still on this iPhone. Once you allow it, they’ll be sent for analysis. | • Снимки пока на этом iPhone. Когда разрешишь, они отправятся на разбор. |
| That’s it for today | • На сегодня разборы закончились |
| Your photos are saved. Nom Diaries will send this meal tomorrow. | • Снимки сохранены. Завтра запись отправится сама. |
| No connection | Нет связи |
| Your photos are saved. Nom Diaries will send them once you’re back online. | Снимки сохранены. Отправим их сами, когда появится связь. |
| That didn’t work | Не получилось разобрать |
| Something went wrong along the way. You can try again with the same photos. | Во время разбора произошёл сбой. Можно повторить с теми же снимками. |
| No answer yet | Ответ пока не пришёл |
| The answer took too long. You can try again. | Разбор не ответил вовремя. Можно попробовать ещё раз. |
| Couldn’t spot the food | Не удалось узнать еду |
| We couldn’t recognize any food in these photos yet. Add details or replace a photo. | На этих снимках пока не получилось распознать еду. Добавь детали или замени фото. |
| Waiting for your OK | • Ждёт твоего разрешения |
| Will be sent tomorrow | • Отправится завтра |
| Waiting for a connection | Ждёт связи |
| Sending your photos | • Отправляем снимки |
| Sending the update | • Отправляем правки |
| Looking at your meal | Разбираем еду |
| Updating the meal | Уточняем запись |
| Needs another try | Разбор ждёт повтора |
| The update needs another try | Уточнение ждёт повтора |
| Partial result is ready | Готов частичный разбор |
| Partial result viewed | Частичный разбор просмотрен |
| Ready · needs details | Готово · нужны детали |
| Viewed · needs details | Просмотрен · нужны детали |
| Result is ready | Разбор готов |
| Result viewed | Разбор просмотрен |
| … photo / … photos | … фото |
| Delete this meal? | Удалить запись? |
| Keep it | Оставить |
| The meal and what it added to the camp will leave the journal. You keep the coins. | Еда и её вклад будут убраны из дневника. Монеты останутся. |
| Meal details | Детали записи |
| About this result | Подробнее о разборе |
| Delete the meal | Удалить запись |
| Open the photo | Открыть снимок блюда |
| Photo saved | Фото сохранено |
| Added at … | Запись в … |
| Photos · … | Снимки · … |
| Open the previous result | Открыть прежний разбор |
| Previous result · an update is on its way | Прежний разбор · готовится уточнение |
| Also in this meal: … | Ещё в блюде: … |
| Not clear yet: … | Неясно: … |
| … (added by you) | … (с твоих слов) |
| See at camp | В лагере |
| Show at camp · … | Показать в лагере · … |
| Add ingredients | Уточнить состав |
| Edit | Уточнить |
| Back to the update | К уточнению |
| Back to the day | К дню |
| Back to camp | В лагерь |
| See what’s sent | • Посмотреть, что отправляется |
| Edit the meal | Уточнить запись |
| Try again | Повторить разбор |
| Try the update again | Повторить уточнение |
| Portion: …. | Порция: …. |
| Your notes: … | Твои детали: … |
| When it’s ready, the result will show up at camp and in Today. | Готовый разбор появится в лагере и в дневнике «Сегодня». |
| Cancel the update | Отменить уточнение |
| … · no longer fed by this meal | … · Прежний вклад снят |
| A photo can’t tell how much salt or added sugar is in a meal. | Количество соли и свободных сахаров по снимку не установлено. |
| What a meal adds comes from the foods recognized in it. | Вклад складывается из продуктов, которые удалось узнать в этом блюде. |
| Cancel the update? | Отменить уточнение? |
| Keep going | Продолжить разбор |
| Yes, cancel | Отменить |
| The meal and its photos will leave the journal. You keep the coins. | • Еда и её снимки будут убраны из дневника. Монеты останутся. |

### Сегодня и дни

| English | Русский |
|---|---|
| A day at camp | День на стоянке |
| Close the journal | Свернуть дневник |
| No meals yet | Пока нет записей |
| No meals yet today | Сегодня пока без записей |
| Your first meal will show up here, photo and all. | Здесь появятся фото и разбор твоего первого блюда. |
| From earlier days | За прошлые дни |
| Past meals | История еды |
| Day · … | День · … |
| Nothing confirmed here yet. | Пока без подтверждённого вклада. |
| Nothing yet | Пока без вклада |
| How food changes the camp | Как еда меняет лагерь |
| Open | • Открыто |
| Closed | • Закрыто |
| The camp changes with the meals in today’s journal. One meal can help several things at once. | Лагерь меняется от блюд в сегодняшнем дневнике. Одно блюдо может поддержать сразу несколько предметов. |
| The protein in chickpeas helps Chewy put up the tent. | Белок из нута помогает Чуви ставить палатку. |
| Fiber-rich carbs, like the ones in oatmeal, keep the fire going. | Углеводы с клетчаткой, например из овсянки, поддерживают огонь. |
| Nuts and olive oil help Chewy stock up for the trail. | Орехи и оливковое масло помогают Чуви пополнить походные припасы. |
| Veggies, fruit and berries help the daisies grow. | Овощи, фрукты и ягоды помогают ромашкам расти. |
| … coin / … coins | … монета / … монеты / … монет / … монеты |

### Рюкзак

| English | Русский |
|---|---|
| No light | Без фонаря |
| Hedgehog | Ёжик |
| Bunny | Кролик |
| Duckling | Утёнок |
| Frog | Лягушка |
| Capybara | Капибара |
| Piglet | Поросёнок |
| Along the route | По маршруту |
| Quiet Lake | Тихое озеро |
| Golden Grove | Золотая роща |
| Blooming Meadow | Цветущий луг |
| Seashore | Морское побережье |
| Mountain Valley | Горная долина |
| Desert | Пустыня |
| Sandy Beach | Песчаный пляж |
| Pine Forest | Хвойный лес |
| Living Lake | Озеро в движении |
| … · trail | … · тропа |
| No hat | Без шляпы |
| Everyday outfit | Обычный наряд |
| Trail outfit | Походный наряд |
| Empty hands | Свободные руки |
| Marshmallow stick | Палочка с зефиром |
| Shelter | Укрытие |
| Supplies | Припасы |
| Lights | Свет |
| Campfire | Очаг |
| Pets | Питомцы |
| Scenery | Фоны |
| Hats | Шляпы |
| Outfits | Наряды |
| Props | Реквизит |
| Garden | Сад |
| Back to the backpack | К рюкзаку |
| See it at camp | Посмотреть в лагере |
| Use it | Применить |
| Buy · … | Купить · … |
| Buy “…”? | Купить «…»? |
| Buy for … | Купить за … |
| You’ll have … left. Look for it under “Mine”. | После покупки останется …. Оформление появится в «Моё». |
| Finds | Находки |
| At camp | В лагере |
| In your camp now. | Сейчас в твоём лагере. |
| You can take a look before using it. | Можно примерить перед применением. |
| Not enough coins yet. Come back anytime. | Пока не хватает монет. Можно вернуться позже. |
| Buying adds it to “Mine”. | Покупка добавит оформление в «Моё». |
| All | Все |
| Yours | Куплено |

### Зеркало

| English | Русский |
|---|---|
| Done | Готово |
| Body type | Туловище |
| Skin tone | Оттенок кожи |
| Friend’s name | Имя друга |
| App icon | • Иконка |
| Same look on the app icon | • Такой же вид на иконке приложения |
| Face details | Детали лица |
| Show the hat | Показать шляпу |
| Hairstyle | Причёска |
| Glasses and monocles | Очки и монокли |
| Headwear | Головной убор |
| Tops | Верхняя одежда |
| Top color | Цвет верха |
| Pants style | Фасон |
| Pants color | Цвет низа |
| Pair of shoes | Пара обуви |
| Trail jacket | Походная куртка |
| Trail pants | Походные брюки |
| Trail boots | Походные ботинки |

### Путь

| English | Русский |
|---|---|
| Your camp | Твой лагерь |
| … · your camp | … · твой лагерь |
| Your journey | Твой путь |
| Show my camp | Показать мою стоянку |
| You are here | Ты здесь |
| Farther down the road. Your camp is still at the current stop. | Дальше по дороге. Твой лагерь пока на текущей стоянке. |
| You two have already been here. | Здесь вы уже были вместе. |
| Your first photo starts the story. | Первый снимок начнёт вашу историю. |
| … · Your camp | … · Твой лагерь |
| Open the day | Открыть день |
| Back to my camp | К моему лагерю |
| Explore nearby | Исследовать рядом |
| Look what turned up! | Смотри, что нашлось! |
| Let’s pick a place to explore | Выберем, куда заглянуть |
| It’s just around the bend | Уже виднеется за поворотом |
| The trail is getting familiar | Тропинка становится знакомой |
| The start of a little adventure | Начало маленького приключения |
| Back to the map | К карте |
| How exploring works | Как исследовать окрестности |
| My finds | Мои находки |
| …. It’s in the backpack already — try it on. | …. Она уже в рюкзаке — можно примерить. |
| Take a closer look | Рассмотреть находку |
| Nearby | Окрестности |
| Walks, bike rides, swims and other activities help Chewy explore the area. | Прогулки, велосипед, плавание и другие занятия помогают Чуви исследовать окрестности. |
| It all started at “…”. | Начали у стоянки «…». |
| There’s no rush. We’ll go on whenever you feel like it. | Спешить некуда. Продолжим, когда захочется. |
| Explored | Исследовано |
| Heading here | Идём сюда |
| Not explored yet | Пока незнакомое место |

### Прогулки рядом и находки (в бете скрыты)

| English | Русский |
|---|---|
| A bucket hat from the quiet shore. A little reminder of the water and the adventure. | Панама с тихого берега. Маленькое напоминание о воде и приключении. |
| A hat from the trail among the pines. Just right for heading to new places. | Шляпа с тропы среди сосен. В ней можно отправляться к новым местам. |
| Finds will show up here | Здесь будут находки |
| There are things nearby worth taking along. | В окрестностях встречаются вещи, которые можно взять с собой. |
| Not this time | Отменить примерку |
| Wear it | Надеть |
| Take the hat off | Снять головной убор |
| Try it on | Примерить |
| Explore the area | Исследовать окрестности |
| Back to the area | К окрестностям |
| On Chewy | На Чуви |

### Лагерь не открылся

| English | Русский |
|---|---|
| Time to update Nom Diaries | • Пора обновить Nom Diaries |
| The camp won’t open | • Лагерь не открывается |
| A newer version of the app saved this camp. Update Nom Diaries, and it will open just as you left it. | • Этот лагерь сохранила более новая версия приложения. Обнови Nom Diaries — и он откроется таким, каким был. |
| Nom Diaries can’t read the saved file. Nothing has been deleted: the file and your photos are still on this iPhone. | • Nom Diaries не может прочитать файл сохранения. Ничего не удалено: файл и твои снимки остались на этом iPhone. |
| Try opening it again | • Открыть ещё раз |
| Start a new camp | • Начать новый лагерь |
| Start a new camp? | • Начать новый лагерь? |
| The old file and its photos will be set aside on this iPhone. Chewy will start from the beginning. | • Старый файл и снимки к нему останутся на этом iPhone в стороне. Чуви начнёт сначала. |

### Общее

| English | Русский |
|---|---|
| Coins for showing up | Монеты за регулярность |
| Right now it’s ×…. The first photo of every new meal brings coins right away. The multiplier grows when you add meals on different days. After a long break it slowly goes down. Your coins, your things and the road you’ve traveled stay with you. | Сейчас ×…. Первое фото каждой новой записи сразу приносит монеты. Множитель растёт, когда ты добавляешь еду в разные дни. После долгого перерыва он постепенно снижается. Монеты, вещи и пройденный путь остаются с тобой. |

### Остальное

| English | Русский |
|---|---|
| Day | День |
| Delete | Удалить |
| Evening | Вечер |
| Example | Пример |
| Journey | Путь |
| Leave | Выйти |
| Meal | Блюдо |
| Mine | Моё |
| Morning | Утро |
| Night | Ночь |
| Off | Выключено |
| Photo … | Фото … |
| Pine Trail | Сосновая тропа |
| Quiet Shore | Тихий берег |
| Remove | Убрать |
| Sauce on the side | Соус отдельно |
| Shop | Магазин |
| Shore bucket hat | Панама у берега |
| Trail hat | Походная шляпа |
| With olive oil | С оливковым маслом |
| dressing | заправка |
| olive oil | оливковое масло |
| protein | белок |
| what’s in the dish | состав блюда |

### Названия предметов, вещей, мест и блюд

Английский — перевод русских слов из `StoryDesign.json` и `MirrorCatalog.json`.

| English | Русский |
|---|---|
| Avocado and nuts | Авокадо и орехи |
| Starter garden | Базовый сад |
| Jar of fireflies | Банка со светлячками |
| Jars of seeds | Банки с семечками |
| No glasses | Без очков |
| No hat | Без шляпы |
| White Camp | Белая стоянка |
| Protein | Белок |
| White flowers | Белые цветы |
| Birch Glade | Берёзовая опушка |
| More green in a familiar corner. | Больше зелени в знакомом уголке. |
| Boots | Ботинки |
| Bronze | Бронзовый |
| Long pants | Брюки |
| Paper lantern | Бумажный фонарик |
| Buds | Бутоны |
| Heather | Вереск |
| Top | Верх |
| Freckles | Веснушки |
| Kettle’s boiling | Вода закипела |
| Hair | Волосы |
| Sprouts | Всходы |
| Peeking out of the tent | Выглядывает из палатки |
| High Valley | Высокая долина |
| Knit hat | Вязаная шапка |
| Hammock | Гамак |
| Petting a friend | Гладит питомца |
| Clay | Глина |
| Mountain Valley | Горная долина |
| Mountain Meadows | Горные луга |
| Graphite | Графит |
| Warming up by the fire | Греет руки |
| Mushroom Clearing | Грибная полянка |
| Mushroom Forest | Грибной лес |
| Wooden crate | Деревянный ящик |
| Feminine | Женское |
| Vest | Жилет |
| Fats | Жиры |
| Breakfast | Завтрак |
| Stars | Звёзды |
| The familiar little garden by the camp. | Знакомый маленький сад у лагеря. |
| Golden Clearing | Золотая поляна |
| Golden Grove | Золотая роща |
| Ready to pick | Зрелая грядка |
| Stone warming up | Камень прогревается |
| Reed Cove | Камышовая бухта |
| Cargo pants | Карго |
| Bob | Каре |
| Frame | Каркас |
| Chestnut | Каштан |
| Sneakers | Кеды |
| Cap | Кепка |
| Covered wagon | Кибитка |
| Classic | Классические |
| Clover Hill | Клеверный склон |
| Strawberries | Клубника |
| Basket | Корзинка |
| Brown | Коричневый |
| Short | Короткие |
| Campfire | Костёр |
| Red Rocks | Красные скалы |
| Red Canyon | Красный каньон |
| Round | Круглые |
| Roof done | Крыша готова |
| Curls | Кудри |
| Chicken with potatoes | Курица с картофелем |
| Lava jacket | Лавовая куртка |
| Lava joggers | Лавовые джоггеры |
| Lava sneakers | Лавовые кеды |
| Lava glasses | Лавовые очки |
| Flatbread’s ready | Лепёшка готова |
| Flatbread on a stone | Лепёшка на камне |
| Forest Brook | Лесной ручей |
| Lettuce | Листовой салат |
| Leaves | Листья |
| Face | Лицо |
| Meadow Camp | Луговая стоянка |
| Watchmaker’s loupe | Лупа часовщика |
| Oil, cheese and nuts | Масло, сыр и орехи |
| Oil lantern | Масляный фонарь |
| Baby lettuce | Молодые розетки |
| Cream | Молочный |
| Monocle | Монокль |
| Sea Dunes | Морские дюны |
| Seashore | Морское побережье |
| Moss | Мох |
| Masculine | Мужское |
| Mossy Glade | Мшистая опушка |
| In the clearing | На поляне |
| Canopy and bedding | Навес и постель |
| Full and tied up | Наполнен и завязан |
| Trailhead | Начало тропинки |
| Lunch | Обед |
| Wraps | Обмотки |
| Shoes | Обувь |
| Veggies roasting | Овощи жарятся |
| Fruits and veggies | Овощи и фрукты |
| Veggies on a spit | Овощи на вертеле |
| Veggies on the spit | Овощи нанизаны |
| Veggies with grains | Овощи с гарниром |
| Oatmeal with berries | Овсянка с ягодами |
| Lakeside Camp | Озёрная стоянка |
| Nuts | Орехи |
| Nuts in the sack | Орехи в мешке |
| Nuts and oil | Орехи и масло |
| Resting in the hammock | Отдыхает в гамаке |
| Bare hoops | Открытые дуги |
| Glasses | Очки |
| Tent | Палатка |
| Shore bucket hat | Панама у берега |
| First flames | Первое пламя |
| Peach | Персиковый |
| Sand | Песок |
| Sandy Gate | Песчаный вход |
| Picnic | Пикник |
| Picnic’s ready | Пикник готов |
| Frog raincoat | Плащ-лягушка |
| Doorway up | Поднят вход |
| Sunflowers | Подсолнухи |
| Watering the garden | Поливает грядку |
| Branch shelf | Полка из веток |
| Half a roof | Половина крыши |
| Canvas | Полотно |
| Pine Clearing | Поляна под соснами |
| Tomato bed | Помидорная грядка |
| Stew bubbling | Похлёбка кипит |
| Stew warming up | Похлёбка нагревается |
| Trail hat | Походная шляпа |
| Trail sack | Походный мешок |
| Checking the supplies | Проверяет припасы |
| Empty | Пустая |
| Empty shelf | Пустая полка |
| Empty spit | Пустой вертел |
| Empty crate | Пустой ящик |
| Lush garden | Пышный сад |
| Happy about the meal | Радуется еде |
| Burning bright | Разгорелся |
| Laid out | Разложена |
| Shell Beach | Ракушечный берег |
| Painted tipi | Расписной типи |
| Seedlings | Рассада |
| Daisies | Ромашки |
| Shoots | Ростки |
| Shirt | Рубашка |
| Frog boots | Сапоги-лягушки |
| Light | Светлый |
| Sweater | Свитер |
| Tied poles | Связанные жерди |
| Rolled up | Свёрнут |
| Blue | Синий |
| Folded blanket | Сложенная скатерть |
| Snowy Glade | Снежная опушка |
| Snowy Pass | Снежный перевал |
| Pitched | Собрана |
| Pine Slope | Сосновый склон |
| Ripe tomatoes | Спелые помидоры |
| Ripe berries | Спелые ягоды |
| Spirals | Спирали |
| Sleeping in the tent | Спит в палатке |
| Posts | Стойки |
| Cheese and oil | Сыр и масло |
| Cheese on the blanket | Сыр на скатерти |
| Bunny slippers | Тапочки-зайцы |
| Body | Тело |
| Canvas halfway up | Тент наполовину |
| Canvas on | Тент натянут |
| Dough on the stone | Тесто на камне |
| Tipi | Типи |
| Quiet Cove | Тихая бухта |
| Quiet Woods | Тихая чаща |
| Quiet Shore | Тихий берег |
| Quiet Pass | Тихий перевал |
| Quiet Lake | Тихое озеро |
| Glowing embers | Тлеющие угли |
| Pot on a tripod | Тренога с котелком |
| Mist | Туман |
| Deep | Тёмный |
| Warm Plateau | Тёплое плато |
| Warm Hills | Тёплые холмы |
| Carbs | Углеводы |
| Embers | Угли |
| Dinner | Ужин |
| Mustache | Усы |
| Pine Forest | Хвойный лес |
| In bloom | Цветение |
| Flower bed | Цветник |
| Flower Glade | Цветущая поляна |
| Blooming Meadow | Цветущий луг |
| Flowers | Цветы |
| Flowers next to Chewy’s garden. | Цветы рядом с садом Чуви. |
| Kettle on a hook | Чайник на крюке |
| Kettle warming up | Чайник нагревается |
| Four fireflies | Четыре светлячка |
| Branch hut | Шалаш из веток |
| Sage | Шалфей |
| Hats | Шляпы |
| Shorts | Шорты |
| Pants | Штаны |
| Bright flame | Яркий огонь |
| Bright light | Яркий свет |
| A bright corner of flowers at camp. | Яркий цветочный уголок лагеря. |
| broccoli | брокколи |
| blueberries | голубика |
| zucchini | кабачок |
| potatoes | картофель |
| strawberries | клубника |
| grains | крупа |
| chicken | курица |
| carrots | морковь |
| chickpeas | нут |
| oatmeal | овсянка |

<!-- /texts -->
