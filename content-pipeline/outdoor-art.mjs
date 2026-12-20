// Local units match pixels on the 390px camp screen.
const bark='#76523c',wood='#a97449',sand='#d7a56e',cream='#efeacf',red='#c96242',
  gold='#efb943',pine='#647655',green='#77864c',sage='#9baa70';
const path=(d,fill='none',w=.95)=>`<path d="${d}" fill="${fill}" stroke-width="${w}"/>`;
const line=d=>path(d,'none',.7);
const oval=(x,y,a,b,c,w=.85)=>`<ellipse cx="${x}" cy="${y}" rx="${a}" ry="${b}" fill="${c}" stroke-width="${w}"/>`;
const group=(id,body,t='')=>`<g id="${id}"${t?' transform="'+t+'"':''}>${body}</g>\n`;
const svg=(w,h,body)=>`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}" stroke="#24241b" stroke-linejoin="round" stroke-linecap="round">\n${body}</svg>\n`;
const at=(x,y,r=0,k=1)=>`translate(${x} ${y}) rotate(${r}) scale(${k})`;
function tipi(stage){
  const poles=group('poles',
    path('M68 9Q68 6 72 7Q97 51 122 95L143 131Q143 134 139 133L116 94Q95 54 68 9Z',bark)+
    path('M81 3Q83 1 85 4Q79 35 78 66L75 125L71 125Q74 43 81 3Z',wood)+
    path('M89 11Q92 10 92 14Q74 39 58 68L15 136Q11 137 11 134L55 66Z',wood)+
    path('M77 15Q79 13 81 15Q58 69 39 144L35 143Q53 76 77 15Z',sand)+
    path('M75 11Q76 9 79 10Q88 56 95 90L104 143L100 144Q91 81 75 11Z',wood)+
    path('M73 21Q81 23 86 20Q88 22 86 23Q89 26 84 27L73 27Q70 26 73 24Q71 23 73 21Z',sand)+
    line('M73 24Q79 26 86 23M77 27L81 22'));
  const tie=group('tie',path('M84 25C91 27 94 36 105 30L102 35L106 37Q96 41 84 25Z',red)+line('M84 26Q90 34 88 39'));
  const back=group('canvas',
    path('M77 27Q69 95 36 134Q75 144 124 133L85 27Z','#59412e')+
    path('M81 27Q87 65 84 94Q85 124 78 142Q93 144 103 141Q117 141 123 137Q136 136 150 130C135 115 123 90 112 76Q92 45 86 26Z','#e4ae65')+
    path('M86 28Q102 65 111 88Q118 106 123 137Q136 136 150 130C135 115 123 90 112 76Q92 45 86 28Z','#cf8444',.7)+
    line('M89 34Q96 59 100 63M120 95Q130 117 138 122M129 135Q126 123 119 113M88 142Q92 139 92 128'));
  const front=group('flaps',
    path('M74 26C60 59 38 95 24 111Q15 124 5 132Q12 136 22 136Q31 141 39 141Q54 119 59 84Q74 99 78 142Q89 145 100 141Q91 129 90 110C87 79 84 53 84 26Z','#f0c58a')+
    path('M59 84C53 102 38 120 21 136Q31 141 39 141Q52 124 52 111Q57 104 59 84Z','#df8c42')+
    path('M59 84Q73 105 78 142Q86 144 95 142Q86 135 84 122Q80 104 59 84Z','#df8c42')+
    line('M79 28Q71 48 59 84M44 135Q45 128 36 129M72 113Q77 129 81 131M38 106Q54 87 58 74M10 133Q21 128 27 120M80 34Q78 50 80 56')+
    path('M68 48L74 50L73 52L67 50ZM63 60L70 61L69 63L63 62ZM59 72L65 73L65 75L59 74Z',wood,.65));
  const paint=group('paint',
    path('M91 112Q118 112 131 108L138 119Q122 125 93 125Z',red,0)+
    path('M93 123L99 114L107 122L113 113L122 121L125 111L134 119Q119 124 93 123Z','#f0c58a',0)+
    path('M20 118L28 108L40 109L30 121Z',red,0)+path('M22 118L30 110L30 119Z','#f0c58a',0)+
    path('M95 89Q94 82 100 82C108 82 110 94 102 95Q96 96 95 89Z',red,0)+
    line('M100 76L100 79M102 98L103 101M92 90L89 91M110 87L112 86M93 82L90 80M109 95L112 97M95 97L93 99M106 80L107 78'));
  return svg(158,148,poles+(stage?back:'')+(stage===2?front+paint:'')+tie);
}

function hammock(stage){
  const posts=group('posts',
    path('M28 116Q30 97 25 81L20 58L11 49L13 45L20 50Q19 27 12 14L20 11Q24 18 26 37L33 30L36 33L27 47C27 64 39 90 36 115Z',wood)+
    oval(16,12.5,4.3,1.9,sand)+line('M19 25L22 37M31 93Q33 101 32 110M26 67L29 76M14 47L18 51')+
    path('M162 105Q169 77 170 54L163 41L167 39L172 45Q173 23 180 6L187 8L181 34L187 28L189 32L179 43Q180 53 176 64Q171 83 172 106Z',wood)+
    oval(183.5,7,3.8,1.7,sand)+line('M181 17L177 34M169 83Q166 96 167 100M175 51L174 58')+
    path('M6 118L9 109L13 110L11 120ZM186 109L183 100L187 99L190 108Z',bark)+
    line('M10 114Q17 65 19 25Q100 42 181 19Q182 68 187 105M6 114L14 115M182 105L191 103')+
    path('M15 22L24 20Q26 23 24 24Q27 27 17 28ZM176 15L185 18L184 23L175 20Z',sand)+line('M16 25L24 24M176 18L184 21'));
  const ribbons=group('ribbons',path('M84 31Q88 34 88 41L95 31Z',red)+path('M99 31L105 40L109 30Z',cream)+path('M114 30L121 37L124 29Z',gold));
  const sling=group('sling',
    line('M24 48L44 56L40 66L24 48L43 60M176 41L153 48L160 59L176 41L156 54')+
    path('M20 46L28 44L29 50L21 52ZM170 39L180 40L179 45L170 44Z',sand)+line('M21 49L29 47M170 41L179 43')+
    path('M44 55C82 74 111 79 153 47L160 59Q109 129 40 66Z',pine));
  const cushion=group('pillow',path('M117 77C119 68 115 58 131 55Q141 54 145 49Q150 48 148 54Q155 63 147 71L123 81Z',cream)+line('M141 58Q146 57 147 54M123 68Q121 64 124 62'));
  const edge=group('edge',path('M40 66C72 84 118 92 160 59C148 77 125 97 98 95Q64 94 40 66Z',sage)+
    path('M40 66C70 81 114 91 160 59L153 67Q103 103 47 73Z',cream,.75)+line('M46 66Q55 73 67 76M137 80Q147 75 155 65'));
  const blanket=group('blanket',path('M64 80Q68 65 76 66Q91 69 105 68Q111 68 112 73C99 79 109 99 102 103Q95 100 90 102Q78 99 67 100Q71 92 64 80Z',red)+
    path('M68 86Q83 85 104 89L104 95Q83 91 68 93Z','#efbe70',.6)+line('M69 100L68 104M75 100L74 103M83 101L83 105M91 102L90 106M99 103L98 107M78 68Q72 71 73 80M98 77Q96 83 99 91'));
  const canopy=group('awning',
    path('M19 21Q99 41 181 17Q185 32 193 42Q172 42 151 49L20 48Z',bark)+
    path('M19 21C51 25 74 33 105 28Q142 28 181 17C169 26 168 41 154 48Q143 46 121 51Q94 55 72 51C46 49 31 57 5 51Q16 42 19 21Z','#df9446')+
    path('M6 51Q13 49 20 50C45 51 53 45 74 48Q100 52 122 47Q146 43 157 46L153 50Q141 49 121 53Q95 57 72 53C52 51 27 59 6 51Z','#efbc74',.8)+
    line('M22 25Q20 36 16 40M31 24Q49 32 65 32M175 21Q155 34 139 36Q135 36 139 34M46 53Q51 49 50 44M126 52Q134 46 133 40'));
  return svg(198,124,posts+(stage?sling+(stage===2?cushion:'')+edge+(stage===2?blanket:''):'')+(stage===2?canopy:ribbons));
}

const soil=group('soil',path('M3 87C3 82 20 81 40 81Q77 79 79 86C80 92 4 95 3 87Z','#bd905e',.6)+path('M10 87Q14 86 17 87M57 88Q61 86 65 87M33 89L36 89','none',.46));
const blades=[
  'M0 0Q-7 -2 -6 -6L-9 -6Q-9 -11 -6 -11Q-10 -15 -7 -17L-4 -16Q-6 -23 -2 -21Q1 -27 4 -20Q8 -20 6 -15Q11 -15 7 -9L9 -9Q8 -3 0 0Z',
  'M0 0Q-8 -2 -7 -8L-9 -9Q-10 -12 -7 -14Q-10 -19 -6 -18Q-7 -24 -2 -22Q3 -28 4 -19Q10 -21 7 -14Q11 -12 7 -8Q10 -4 0 0Z',
  'M0 0C-15 1 -11 -14 -4 -17Q0 -20 2 -25C4 -20 12 -16 10 -8Q9 -1 0 0Z',
  'M0 0Q-13 -2 -7 -14Q-3 -18 -3 -23C3 -18 10 -19 9 -8Q9 -2 0 0Z',
];
const leaf=(color,i)=>path(blades[i],color,.7)+path('M0 -1Q-2 -9 0 -17M-1 -9L4 -13M-1 -6L-5 -10','none',.48);
const blossom=path('M0 -1C-8 -10 4 -12 2 -3C9 -10 11 1 3 1C11 7 0 10 0 3C-5 11 -10 2 -3 1C-12 1 -7 -8 0 -1Z',cream,.65)+oval(0,0,2.5,2.2,gold,.55);
function berry(i){
  return path(i%2?'M-8 -2C-9 -9 4 -12 7 -5C10 0 6 10 2 11Q-4 10 -8 -2Z':'M-9 -2C-9 -10 8 -10 9 -3Q11 4 0 12Q-7 10 -9 -2Z',i===2?'#d87c48':'#ca6042',.72)+
    path('M-1 -7Q-6 -12 -8 -9L-5 -7L-10 -4Q-6 -3 -2 -5L0 -2L3 -6L8 -5L5 -8L7 -10Q3 -11 1 -8Z',pine,.67)+
    path('M-5 -1L-5 0M-2 3L-2 4M3 1L3 2M1 7L1 8M5 -3L5 -2','none',.72);
}
function strawberries(stage){
  const runners='M34 87Q39 68 33 46M35 87Q34 62 17 64M37 86Q40 44 53 49M59 87Q58 68 70 70';
  const stems=group('runners',path(runners,'none',1.75)+
    `<path d="${runners}" fill="none" stroke="${green}" stroke-width=".77"/>`);
  const crown=[[33,47,-46,.86],[33,47,10,1],[33,47,62,.8],[24,67,-49,.97],[22,67,-91,.75],[59,81,-22,.76],[60,79,33,.92],[60,80,70,.73],[35,86,-63,.9],[35,86,35,.83],[34,85,-18,.78]]
    .map(([x,y,r,k],i)=>group('leaf-'+i,leaf([green,sage,pine][i%3],i%2),at(x,y,r,k))).join('');
  const fruit=[[17,70,-16,.85],[51,56,21,1.04],[69,76,16,.7],[33,58,-14,.77]].map(([x,y,r,k],i)=>
    group('fruit-'+i,stage===1?blossom:berry(i),at(x,y,r,k))).join('');
  return svg(82,96,soil+stems+crown+(stage?fruit:''));
}

// Draw each head as a single uneven rim so petals share their contours.
function sunflower(small){
  const petals=small?
    'M-6 -5C-16 -14 -4 -21 -2 -8C-2 -21 9 -18 5 -7C15 -17 18 -6 8 -3C22 -5 18 6 8 4C18 10 11 17 5 7C9 20 -3 20 -2 8C-8 19 -17 14 -7 5C-19 10 -22 0 -9 0C-21 -3 -15 -13 -6 -5Z':
    'M-7 -6C-20 -18 -8 -24 -4 -9C-8 -23 4 -25 3 -9C10 -26 19 -17 8 -6C22 -16 25 -5 10 -2C26 -4 23 7 9 4C22 11 15 20 6 8C12 23 0 25 0 10C-4 25 -15 20 -7 8C-18 20 -24 9 -10 4C-26 8 -26 -5 -10 -2C-24 -7 -17 -16 -7 -6Z';
  return path(petals,small?'#e8ad39':'#efbf4e',.86)+
    path('M-10 0C-11 -12 9 -14 10 -2Q12 9 1 10Q-9 10 -10 0Z',bark,.9)+
    path('M-5 -3L-4 -2M0 -6L1 -5M-5 2L-4 3M0 0L1 1M5 -3L6 -2M4 4L5 5M-1 5L0 6','none',.86);
}
function sunflowers(stage){
  const stems=[[44,84,2,54],[24,87,-9,35]].map(([x,y,r,h],i)=>{
    const height=stage?h:14-i*4;
    const stem=path(`M-1.5 0Q${i?2:-6} -9 -1.5 -${height}L1.5 -${height}Q${i?5:-3} -10 1.5 0Z`,green,.7)+
      group('blade-'+i,leaf(sage,i?2:3),at(0,-5,i?41:66,i?.63:1.06))+
      group('blade-left-'+i,leaf(green,i?3:2),at(-1,-3,i?-58:-33,i?.82:.71));
    const top=group('top-'+i,group('upper-'+i,leaf(green,i?2:3),at(i?1:-2,i?19:30,i?-67:52,i?.67:.94))+
      group('head-'+i,stage===1?path('M0 5C-11 0 -11 -8 -7 -11Q-3 -17 4 -13Q13 -7 6 1Z',sage,.8)+path('M0 5Q-9 2 -10 -7L-4 -4L-3 -10L2 -4L8 -8Q8 0 0 5Z',green,.74):
      sunflower(i),at(0,0,i?-17:9,i?.8:1)),at(0,-height));
    return group('stem-'+i,stem+(stage?top:''),at(x,y,r));
  }).join('');
  return svg(82,96,soil+stems);
}
export const outdoorDrawings={tipi,hammock,strawberries,sunflowers};
