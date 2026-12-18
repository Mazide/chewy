// Words of the first meeting with the hero. The app has the same in chewy/chewy/StoryIntro.swift;
// chewy/chewyTests/IntroCases.json checks both. Draft copy until the owner approves it.
export const INTRO_WORDS = Object.freeze({
  welcome: Object.freeze({
    scene: 'Чуви встречает тебя на поляне возле палатки',
    title: 'Привет, я Чуви!',
    text: 'Заходи! Я как раз ставлю палатку. Тут даже нут пригодится.',
    example: 'Попробовать на примере',
    skip: 'Сразу в лагерь',
  }),
  example: Object.freeze({
    title: 'Коснись нута',
    text: 'Выбери продукт и посмотри, что изменится в лагере.',
    photo: 'Тарелка с нутом, зерновым гарниром и запечёнными овощами',
    mark: 'Пример',
    choice: 'Выбери продукт на учебном фото',
    before: 'Было',
    after: 'Стало',
    finish: 'В свой лагерь',
  }),
  // `metric` names the camp object a product helps.
  products: Object.freeze([
    { metric: 'protein', food: 'Нут', title: 'Нут и палатка', words: 'В нуте есть белок. Он помогает мне ставить палатку.' },
    { metric: 'carbs', food: 'Гарнир', title: 'Гарнир и костёр', words: 'Зёрна в гарнире поддержали мой костёр. Видишь первое пламя?' },
    { metric: 'plants', food: 'Овощи', title: 'Овощи и ромашки', words: 'От овощей и фруктов в лагере растут ромашки. Сегодня появились бутоны.' },
  ]),
});
