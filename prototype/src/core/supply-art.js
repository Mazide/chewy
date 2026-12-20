// One progress track, five interchangeable skins. Lights are separate decor.
export const supplyArt = [
  ['basket','Корзинка',80,['01-empty','Пустая'],['02-nuts','Орехи'],['03-full','Орехи и масло']],
  ['shelf','Полка из веток',87,['01-empty','Пустая полка'],['02-jars','Банки с семечками'],['03-full','Масло, сыр и орехи']],
  ['crate','Деревянный ящик',86,['01-empty','Пустой ящик'],['02-avocado','Авокадо и орехи'],['03-full','Сыр и масло']],
  ['sack','Походный мешок',72,['01-folded','Свёрнут'],['02-open','Орехи в мешке'],['03-tied','Наполнен и завязан']],
  ['picnic','Пикник',106,['01-folded','Сложенная скатерть'],['02-cheese','Сыр на скатерти'],['03-full','Пикник готов']],
].map(([key,name,sceneWidth,...stages])=>({
  id:'provisions-'+key,slot:'supplies',name,sceneWidth,stages,poses:stages.map(([file])=>file),
}));
