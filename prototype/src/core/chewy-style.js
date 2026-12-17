import { CAMP_ART } from './camp-art';
const assets = import.meta.glob('../../../content-pipeline/art-review/chewy-style-v1/**/*.svg', { eager: true, query: '?url', import: 'default' });
export const artUrl = path => assets['../../../content-pipeline/art-review/chewy-style-v1/' + path + '.svg'];
export const collection = [...CAMP_ART, {
  id: 'provisions-basket', slot: 'light', name: 'Корзинка с припасами', sceneWidth: 80,
  stages: [['01-empty','Пустая'], ['02-nuts','Орехи'], ['03-full','Орехи и масло']],
}];
export const stageUrl = (item, stage) => artUrl(item.id + '/' + item.stages[stage][0]);

export const stylePlate = id => artUrl('backgrounds/'+id);
