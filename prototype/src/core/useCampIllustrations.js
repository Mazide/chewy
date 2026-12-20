import {useContext} from 'react';
import {ArtPreview} from './ArtPreview';
import {CAMP_DAILY_OBJECTS} from './camp-daily-states';
import {CAMP_SUPPLY_METAPHORS} from './camp-supply-metaphors';

// The story can change the drawing and caption together. Scoring and the
// selected day's stage still come from the same metric.
export function useCampIllustrations(){
  const supplies=useContext(ArtPreview)?.supplySkin;
  if(!supplies)return {objects:CAMP_DAILY_OBJECTS,metaphors:CAMP_SUPPLY_METAPHORS};
  const objects=CAMP_DAILY_OBJECTS.map(item=>item.metric==='fats'?{
    ...item,name:supplies.name,board:supplies.id,poses:supplies.poses,
    states:supplies.stages.map(([,label])=>label),
  }:item);
  const fats={zone:'provisions',label:supplies.name,
    guide:'Орехи и оливковое масло помогают Чуви пополнить походные припасы.',
    detail:'Ненасыщенные жиры из орехов, семечек и растительного масла пополняют припасы Чуви.'};
  return {objects,metaphors:{...CAMP_SUPPLY_METAPHORS,fats}};
}
