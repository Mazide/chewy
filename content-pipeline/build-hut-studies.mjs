import { writeFileSync } from 'node:fs';
const dir = new URL('art-review/in-progress/style-detail/', import.meta.url);
const frame = `
  <g id="back" fill="#80583b">
    <path d="M19 151L82 32 88 36 28 154ZM77 24L83 21 127 143 118 147Z"/>
    <path d="M24 133Q117 128 230 142L232 148Q133 137 24 140Z"/>
    <path d="M134 117L209 105 212 112 131 123Z"/>
  </g>
  <path id="interior" fill="#584432" d="M136 158L187 38 217 125 178 116Z"/>
  <path id="roof" fill="#72603a" d="M28 125L78 40 190 31 137 143Z"/>
  <g id="ridge" fill="#a4774e">
    <path d="M55 36Q121 35 180 25Q199 25 227 22Q234 21 229 31Q154 39 56 44Q51 43 55 36Z"/>
    <path d="M78 55L63 19Q63 16 69 16L81 37 90 22 95 24 87 49Z"/>
    <path d="M185 29L198 10 204 12 194 36Z"/>
    <path d="M60 40L68 40M156 31L171 29M215 28L224 27" fill="none"/>
  </g>`;
const poles = `
  <g id="inner-leaves" fill="#706735">
    <path d="M194 77Q220 86 233 116L227 113 244 132Q211 126 201 108L202 115 181 100Z"/>
    <path d="M179 59Q195 66 206 90L202 87 213 109Q190 99 185 89L184 94 170 80Z"/>
    <path d="M190 40Q212 48 225 84L218 81 232 104Q206 95 202 80L200 83 187 58Z"/>
    <path d="M187 31Q204 29 216 60L210 58 220 76Q202 70 194 57Z"/>
    <path d="M200 64L214 83M216 109L231 122M183 76L194 91" fill="none" stroke-width=".85"/>
  </g>
  <path d="M151 106Q178 109 225 114L229 121Q183 117 150 112Z" fill="#946944"/>
  <path d="M170 114L194 134 191 137 159 114Z" fill="#80583b"/>
  <g id="entrance" fill="#956841">
    <path d="M126 168Q146 121 160 88Q171 58 185 27L193 29Q168 97 138 171Q129 173 126 168Z"/>
    <path d="M175 12Q179 8 184 9Q197 46 218 91Q224 78 227 86L222 101Q232 129 241 145Q239 150 231 150Q211 107 197 65Z"/>
    <path d="M177 12Q179 8 184 9L185 12Q181 16 177 12ZM127 167Q133 165 138 170L135 173 126 171Z" fill="#d7a56e"/>
    <path fill="none" stroke-width=".9" d="M133 160L144 133M180 17L190 43M225 118L230 131M229 137L234 146"/>
  </g>
  <g id="bindings" fill="#e5bd79">
    <path d="M179 31L192 24 196 30 183 37ZM180 26L184 23 197 32 194 36Z"/>
    <path d="M71 37L81 31 85 36 74 43ZM217 116L223 113 228 120 220 124Z"/>
  </g>`;
function roof(green,stage){
  const tones=green?['#879953','#748549','#9ba85b','#a5af68']:['#bc9548','#ad833e','#c4a053','#ba9444'];
  const blades=green?[
    'M0 0C-12 6 -18 16 -17 32L-12 28Q-16 36 -16 45Q-10 56 0 63Q15 50 17 35L11 38Q22 22 8 5Z',
    'M0 0C-17 8 -20 27 -12 46L-9 42Q-8 55 2 61Q11 53 15 40L9 41Q21 31 12 12Z'
  ]:[
    'M0 0C-9 3 -16 19 -12 28Q-10 28 -9 26C-14 36 -12 47 -7 52Q-5 53 -5 50Q-4 61 -1 62C6 60 14 45 12 39Q11 38 9 41C17 30 14 6 0 0Z',
    'M0 0C-12 4 -16 24 -11 33Q-9 34 -7 31C-11 44 -8 59 -3 62Q5 59 8 46Q10 50 12 46C18 26 11 4 0 0Z'
  ];
  const rows=green?[
    [[51,97,32,1],[81,101,26,1],[112,106,28,.98],[144,108,24,1]],
    [[67,68,32,.98],[97,68,24,1.07],[130,65,32,1.12],[162,66,23,1.09]],
    [[82,39,31,.96],[112,37,26,1.03],[146,34,33,1.08],[177,30,24,1.15]]
  ]:[
    [[44,94,30,.87],[65,96,29,.94],[90,100,31,.92],[116,100,24,1],[141,108,22,.95]],
    [[58,67,32,.85],[84,69,27,.91],[107,70,29,.95],[133,68,31,1],[159,67,23,1.05]],
    [[76,39,33,.87],[99,37,29,.94],[124,36,25,.95],[149,34,29,1],[176,29,23,1.08]]
  ];
  return rows.slice(0,stage===1?1:3).map((row,r)=>row.map(([x,y,angle,size],i)=>`
  <g id="leaf-${r}-${i}" transform="translate(${x} ${y}) rotate(${angle}) scale(${green?size:size*1.17} ${size})">
    <path fill="${tones[(i+2*r)%4]}" d="${blades[(i+r)%2]}"/>
    <path stroke-width=".92" fill="none" d="M0 4Q-3 24 0 48M-1 26Q-7 23 -8 18${green?'M-1 34L10 24':''}"/>
    ${r===2?'<path fill="none" d="M-2 3Q-6 -8 1 -8L5 -7"/>':''}
  </g>`).join('')).join('');
}
export function hut(stage,green=false) {
  const base = stage===2 ? frame : frame.split('<path id="interior"')[0]+'<g id="ridge"'+frame.split('<g id="ridge"')[1];
  const front = stage ? poles : poles.slice(poles.indexOf('<path d="M151'));
  const rails = '<path fill="#976b49" d="M18 145Q82 155 133 164L130 170Q68 161 19 152ZM36 114Q94 121 152 119L150 125Q82 126 35 120ZM57 73Q104 74 171 68L169 74Q104 80 55 79Z"/>';
  return `<svg xmlns="http://www.w3.org/2000/svg" width="260" height="185" viewBox="0 0 260 185" stroke="#24241b" stroke-width="1.19" stroke-linejoin="round" stroke-linecap="round">
  ${base}${stage<2?rails:''}${stage?roof(green,stage):''}${green?front.replace('#706735','#586740'):front}
</svg>`;
}
for(const green of [false,true]){
  const art=hut(2,green).replace(/[ \t]+$/gm,'');
  writeFileSync(new URL(green?'grove.svg':'autumn.svg',dir),art);
}
