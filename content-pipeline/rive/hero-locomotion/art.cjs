// Render only authoring landmarks. React and SVG aren't used by the player.
const path=require('node:path');
const root=path.resolve(__dirname,'../../../prototype');
const load=require('node:module').createRequire(path.join(root,'package.json'));
const bundle=load('esbuild').buildSync({
  absWorkingDir:root,stdin:{resolveDir:root,contents:`
    export {QuarterChewy} from './src/core/QuarterChewy';
    export {outfits,hats} from './src/core/JourneyLife';
  `},bundle:true,platform:'node',format:'cjs',jsx:'automatic',write:false,
  packages:'external',loader:{'.svg':'text','.css':'empty'},
});
const api={};
new Function('require','module',bundle.outputFiles[0].text)(load,api);
const {QuarterChewy,outfits,hats}=api.exports;
const {createElement}=load('react');
const {renderToStaticMarkup}=load('react-dom/server');
const draw=(outfit,hat)=>Array.from({length:11},(_,i)=>renderToStaticMarkup(
  createElement(QuarterChewy,{progress:i/10,appearance:outfits[outfit][1],headwearId:hat})));
console.log(JSON.stringify({
  outfits:Object.fromEntries(Object.keys(outfits).map(id=>[id,draw(id,null)])),
  hats:Object.fromEntries(Object.keys(hats).filter(id=>id!=='none').map(id=>[id,draw('classic',id)])),
}));
