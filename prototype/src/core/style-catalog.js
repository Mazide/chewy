export const pets = {
  pet:'Ёжик', rabbit:'Кролик', capybara:'Капибара', duckling:'Утёнок', frog:'Лягушонок', piglet:'Поросёнок',
};
export const petPath = id => id === 'pet' ? id : 'companions/'+id;
export const controls = {map:'Путь',notes:'Сегодня',camera:'Камера',backpack:'Рюкзак',mirror:'Зеркало'};
export const marks = {
  lens:'Лупа', photos:'Стопка снимков', gallery:'Галерея', pencil:'Карандаш',
  'bowl-small':'Небольшая порция', 'bowl-regular':'Обычная порция', 'bowl-large':'Большая порция',
  offline:'Нет сети', retry:'Повторить', question:'Вопрос', star:'Новый разбор', check:'Галочка',
  arrow:'Вперёд', trash:'Удалить', info:'Подробнее', coin:'Монета', plus:'Добавить', back:'Назад', close:'Закрыть',
  compass:'Показать мою стоянку', footprints:'В пути', signpost:'Незнакомое место',
  'campfire-out':'Потухший костёр', antenna:'Сервер анализа',
  'look-body':'Тело', 'look-face':'Лицо', 'look-hair':'Волосы', 'look-eyewear':'Очки',
  'look-hats':'Шляпы', 'look-top':'Верх', 'look-bottom':'Штаны', 'look-shoes':'Обувь',
};
export const maps = {vicinity:'Окрестности'};
export const scenes = {
  '01-lake':'Озеро', '02-grove':'Осенняя роща', '03-meadow':'Луг', '04-coast':'Побережье',
  '05-alpine':'Горы', '06-desert':'Пустыня', '07-beach':'Пляж', '08-conifers':'Хвойный лес',
};
