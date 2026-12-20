import { CAMP_ART } from './camp-art.js';
import { supplyArt } from './supply-art.js';

export const outdoorArt = [
  ['tipi','shelter','Типи',158,['01-poles','Связанные жерди'],['02-canvas','Полотно'],['03-painted','Расписной типи']],
  ['hammock','shelter','Гамак',187,['01-posts','Стойки'],['02-sling','Гамак'],['03-awning','Навес и постель']],
  ['strawberries','garden','Клубника',82,['01-leaves','Листья'],['02-flowers','Белые цветы'],['03-berries','Спелые ягоды']],
  ['sunflowers','garden','Подсолнухи',82,['01-shoots','Ростки'],['02-buds','Бутоны'],['03-bloom','Подсолнухи']],
].map(([id,slot,name,sceneWidth,...stages])=>({id,slot,name,sceneWidth,stages,poses:stages.map(([file])=>file)}));

export const collection = [...CAMP_ART,...supplyArt,...outdoorArt];
