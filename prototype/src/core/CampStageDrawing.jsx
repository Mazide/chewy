import { useContext } from 'react';
import { ArtPreview } from './ArtPreview';
// Every drawing for an object uses the same crop to keep its ground and scale
// consistent between the result and the receipt in camp.
const viewBoxes = {
  Tent: '48,110,672,385',
  Campfire: '57,52,214,237',
  Daisies: '24,14,252,273',
  Lantern: '74,2,152,296',
};

export function CampStageDrawing({ board, pose }) {
  const art = useContext(ArtPreview);
  if (art) return <img src={art.stage(board.toLowerCase()+'/'+pose)} alt=""/>;
  const source = `/camp-svg/${board.toLowerCase()}/${pose}.svg#svgView(viewBox(${viewBoxes[board]}))`;
  return <img src={source} alt="" />;
}
