const assets = import.meta.glob('../../../content-pipeline/art-review/chewy-style-v1/**/*.svg', { eager: true, query: '?url', import: 'default' });
export const artUrl = path => assets['../../../content-pipeline/art-review/chewy-style-v1/' + path + '.svg'];
export { collection } from "./style-series.js";
export const stageUrl = (item, stage) => artUrl(item.id + '/' + item.stages[stage][0]);

export const stylePlate = id => artUrl('backgrounds/'+id);
