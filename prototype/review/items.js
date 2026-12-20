import { pets,petPath,controls } from '../src/core/style-catalog.js';
import {collection} from "../src/core/style-series.js";
const singles = [ ...Object.entries(pets).map(([id,name])=>({id,name,slot:'pet',sceneWidth:66,path:petPath(id)})),
  ...Object.entries(controls).map(([id,name])=>({id,name,slot:'icons',sceneWidth:30,path:'icons/'+id})),
].map(item=>({...item,stages:[[item.path,item.name]]}));
const sizes = {tent:254, campfire:133, daisies:82, lantern:35};
export const groups = { fire:'Очаг', shelter:'Жильё', supplies:'Припасы', garden:'Растения', light:'Свет', pet:'Питомцы', icons:'Меню' };
export const items = Object.keys(groups).flatMap(slot => [...collection,...singles].filter(item=>item.slot===slot)).map(item => ({
  ...item, width:sizes[item.id] ?? item.sceneWidth,
  poses:item.stages.map(([file,label],index)=>({
    path:item.path ?? item.id+'/'+file, label, name:item.name, stage:index,
  })),
}));
export const poses = items.flatMap(item=>item.poses);
