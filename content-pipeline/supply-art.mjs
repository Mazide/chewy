// Coordinates in local SVG space. Food sits on a shared baseline at y=0.
const wood='#a97449',bark='#76523c',straw='#dbac72',cream='#f4ebcc',ink='#24241b',
  pine='#647655',sage='#9baa70',gold='#efb742',red='#cb6647',cloth='#e9c691';
const p=(d,c='none',w=1.8)=>`<path d="${d}" fill="${c}" stroke-width="${w}"/>`;
const line=d=>p(d,'none',1.35);
const g=(id,body,t='')=>`<g id="${id}"${t?' transform="'+t+'"':''}>\n${body}\n</g>\n`;
const oval=(x,y,a,b,c,w=1.6)=>`<ellipse cx="${x}" cy="${y}" rx="${a}" ry="${b}" fill="${c}" stroke-width="${w}"/>`;
const svg=(w,h,body)=>`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}" stroke="${ink}" stroke-linejoin="round" stroke-linecap="round">\n${body}</svg>\n`;
const at=(x,y,k=1,r=0)=>`translate(${x} ${y}) rotate(${r}) scale(${k})`;
const cheese=p('M-23 -4L-22 -21Q-13 -31 2 -28L24 -17L23 -10Q17 -8 23 -5L22 0L-21 -1Z','#eaa03c')+
  p('M-22 -21Q-14 -33 2 -28L24 -17L2 -15Z','#ffda75')+
  p('M-22 -21L2 -15L2 0L-22 -1L-22 -7Q-15 -8 -22 -12Z','#ffca52')+
  oval(-7,-8,3.4,3.6,'#d78e33',1)+oval(10,-10,2.4,2.3,'#b96e2d',1)+oval(-4,-23,4,1.7,'#df9936',1);
const bottle=p('M-7 -42L-9 -57Q0 -61 9 -57L7 -42Z',wood)+
  p('M8 -35C27 -52 32 -23 15 -16L13 -21Q29 -36 10 -30Z',cream)+
  p('M-6 -43Q-14 -46 -9 -50Q-1 -48 9 -50Q14 -47 7 -43L8 -35C24 -24 18 -7 13 -2Q0 2 -13 -2C-20 -11 -22 -24 -7 -35Z',cream)+
  p('M-14 -24Q0 -21 15 -25Q20 -11 12 -3Q0 0 -12 -3Q-19 -14 -14 -24Z',gold,0)+
  line('M-7 -43Q0 -41 7 -43M-7 -36Q1 -34 8 -36M-2 -55L3 -55')+
  p('M-13 -11Q-14 -22 -8 -26L-6 -24Q-10 -19 -10 -11Z','#fff7d9',0)+
  g('olive-sprig',p('M-2 -36Q-11 -49 -22 -38Q-13 -31 -2 -36Q-13 -35 -11 -23Q-1 -25 -2 -36Z',pine,1.5));
const avocado=p('M-6 -50C5 -64 15 -43 17 -36C22 -24 31 -7 10 -1Q-13 5 -21 -10C-30 -26 -10 -37 -6 -50Z',pine)+
  p('M-4 -45C5 -58 11 -39 12 -34C20 -19 19 -4 0 -5Q-28 -6 -11 -33Z','#cdd784',1.4)+
  oval(0,-19,10,10.7,'#a45c38')+p('M-6 -20Q-6 -26 0 -26Q-3 -21 -6 -20Z',straw,0);
const nut=p('M-12 -9C-11 -17 -4 -18 -2 -21Q0 -24 3 -20Q13 -15 11 -7Q9 2 -1 0Q-12 1 -12 -9Z','#ad6238')+
  p('M-9 -16Q-6 -19 -2 -20Q0 -24 3 -20L9 -15Q4 -16 3 -13Q0 -16 -3 -13Q-4 -16 -9 -16Z',straw,1.2)+line('M6 -11Q9 -7 5 -4');
const walnut=p('M-14 -9Q-15 -15 -10 -16Q-7 -25 0 -21Q7 -24 10 -16Q16 -13 13 -7Q13 1 3 0Q-3 3 -9 -1Q-14 -2 -14 -9Z',straw)+line('M-10 -10Q-5 -10 -5 -15L-1 -17M-5 -2Q-6 -10 2 -11Q6 -13 4 -17M1 -2Q0 -7 8 -9');
function jar(color){
  return p('M-12 -33L12 -33L12 -26Q18 -25 16 -5Q16 1 0 0Q-16 1 -16 -6Q-19 -23 -12 -26Z','#cee0c4')+
    p('M-15 -19Q-2 -15 15 -20L15 -6Q16 0 0 -1Q-16 0 -15 -7Z',color,0)+
    p('M-14 -34Q0 -38 14 -34L14 -28Q0 -25 -14 -28Z',wood)+oval(0,-34,13.7,3.3,straw,1.25)+line('M-10 -30L-5 -31M-6 -13L-3 -15M4 -8L8 -11M1 -13L3 -11M-8 -6L-5 -8')+
    p('M-12 -12L-12 -20L-9 -21L-9 -12Z','#fffae1',0);
}
// The supply spot is on the viewer's right. The near edge falls to the
// right, the short side recedes to the right and the uprights stay vertical.
function shelf(s){
  const frame=p('M27 135L39 41L45 42L38 136ZM139 144L134 34L139 27L143 30L142 52L149 45L152 49L144 61L150 142Z',bark)+
    p('M30 117L137 69L140 76L32 125Z',wood)+line('M55 111L74 103M142 82L145 123')+
    p('M12 142L17 52L11 38L16 35L22 43L26 24Q30 21 33 26L26 59L22 144Z',wood)+
    p('M117 154L114 79L107 48Q111 43 114 47L120 57L123 34Q126 31 130 35L125 77L128 155Z',wood)+
    line('M18 112L18 136M123 116L121 87M28 32L25 48');
  const plank=(y,depth)=>g('shelf-'+y,
    p('M5 -9L32 '+(-9-depth)+'L154 '+(2-depth)+'L132 5L131 13L6 -1Z',wood)+
    p('M5 -9L32 '+(-9-depth)+'L154 '+(2-depth)+'L132 5Q72 0 5 -9Z',straw)+
    p('M132 5L154 '+(2-depth)+'L154 '+(10-depth)+'L131 13Z',bark)+
    line('M33 -2L61 1M94 6L111 7M137 6L146 2')+
    p('M13 -12L17 -13L26 -1L22 1ZM13 -2L23 -12L27 -10L17 1ZM114 1L118 0L129 11L125 13ZM115 11L126 1L130 3L119 13Z',cloth,1.3),at(0,y));
  return svg(160,160,g('rack',frame)+plank(132,13)+
    (s?g('seeds',jar('#dda344'),at(49,123))+g('kernels',jar(sage),at(93,128,1.12)):'')+
    plank(73,9)+(s===2?g('flask',bottle,at(97,70,1.01))+g('wedge',cheese,at(48,65,.93,5))+g('hazelnut',nut,at(72,69,.72)):'')+
    g('twine',p('M23 72Q22 84 15 91L12 88Q19 81 19 72ZM22 72Q28 81 25 86L22 85Q24 81 18 72Z',cloth,1.3)));
}
function crate(s){
  return svg(168,125,
    g('back',p('M7 55L40 35L161 46L154 94L120 117L11 101Z',bark)+
      p('M7 55L40 35L42 78L10 99Z',wood)+
      p('M7 55L40 35L161 46L154 50L42 40L14 58Z',straw)+
      line('M42 40L43 69M51 48L83 51M140 52L147 53'))+
    (s===2?g('flask',bottle,at(119,71,1.03,7))+g('wedge',cheese,at(86,69,1.07,4)):'')+
    (s?g('half',avocado,at(34,70,1.03,-10))+g('walnut',walnut,at(63,64,1.14,8))+g('hazelnut',nut,at(47,66,.95)):'')+
    g('slats',p('M7 55Q62 59 123 68L121 90L9 76ZM10 79L121 93L119 116Q61 110 12 101Z',straw)+
      p('M123 68L161 46L158 67L121 90ZM121 93L158 71L154 95L119 116Z',wood)+
      p('M11 53L22 54L27 107L16 106ZM109 64L123 65L121 120L107 119Z',wood)+
      p('M123 65L131 61L129 115L121 120ZM150 50L159 45L154 97L146 102Z',bark)+
      p('M134 75L135 69L147 62L146 68Z','#513821',1.5)+
      line('M31 68Q47 70 58 69M63 77L96 81M83 98L103 100M29 95L56 98M64 94Q72 89 77 96Q70 99 64 94ZM132 100L143 93')+
      [[17,61],[21,98],[116,73],[114,110],[152,90]].map(([x,y])=>oval(x,y,1.6,1.6,ink,.4)).join(''))+
    g('tag',p('M34 61L40 57L46 65L46 80L32 79Z',cream,1.35)+line('M38 62Q37 52 41 54L42 62')+p('M36 75Q36 67 43 67Q43 73 36 75Z',pine,1)));
}
function sack(s){
  const folded=p('M10 120Q5 97 22 90L96 72Q118 72 121 98Q126 116 103 119L25 133Q14 133 10 120Z',cloth)+
    p('M15 111Q19 97 34 99L103 86Q120 90 114 106L30 122Q14 120 15 111Z',straw)+
    line('M30 99Q11 101 20 119Q31 131 40 116Q43 103 30 105Q23 106 27 115Q30 118 32 112M105 94L88 97')+
    p('M48 84Q67 93 61 126L71 125Q76 94 58 81Z',pine);
  const body=p(s===1?'M26 66L99 62C105 79 130 101 114 123L118 132Q93 139 69 135Q45 140 12 132L16 122C4 110 11 94 26 66Z':
    'M49 39L83 36C91 60 117 58 121 105Q123 120 115 126L119 133Q91 139 64 135Q33 140 11 132L16 124C-1 97 24 68 33 62Z',cloth)+
    p('M90 70Q129 93 111 123L115 131Q95 135 71 132C103 129 111 95 90 70Z','#dba66e',0)+
    line('M17 124L28 127M115 125L103 129M86 131Q71 133 50 131M28 90L24 99M105 102Q111 114 100 119')+
    p('M39 90Q54 86 70 94L69 117Q52 119 37 112Z',sage,1.4)+
    line('M44 94L44 97M64 96L66 99M41 106L42 110M62 113L65 111M48 106Q47 98 54 97Q55 103 48 106ZM51 109Q55 102 61 104Q57 110 51 109ZM93 79Q112 103 91 124');
  const opening=oval(63,60,47,16,bark)+g('walnut',walnut,at(68,60,1.55,5))+g('hazelnut',nut,at(38,65,1.25,-8))+g('nut-right',nut,at(91,65,1.33,9))+
    p('M16 59C21 73 93 81 110 58L107 72Q81 91 19 73Z',straw)+line('M28 65L31 74M95 63L93 72M69 70L70 76');
  const tied=p('M48 40Q47 29 31 12Q36 4 52 13Q60 2 73 13Q92 4 97 13Q81 30 84 40Z',straw)+
    line('M55 19L61 37M79 16L71 36M45 60L60 42M77 40L88 60M66 44L63 64')+
    p('M44 35Q63 39 86 33L87 41Q67 47 43 42Z',pine)+line('M49 39L75 39');
  const ribbon=p('M0 0C-25 -19 -32 8 -1 3C25 13 30 -13 0 0ZM0 2Q0 14 -14 21L-13 14L-22 14Q-6 9 -4 1ZM4 1Q6 15 18 24L18 17L25 18Q13 11 9 0Z',pine,1.55)+oval(1,1,5,5,sage);
  return svg(132,144,g('sack',s?body+(s===2?tied:opening):folded)+
    g('ribbon',ribbon,s===0?at(62,94,.8):s===1?at(87,73,.72):at(73,41)));
}
function picnic(s){
  const fold=p('M40 77L76 64L157 75L156 90L119 108L42 95Z',red)+
    p('M40 77L76 64L157 75L118 90Z',cream)+
    p('M53 79L89 66L101 68L68 81ZM89 85L124 71L139 73L102 87Z',red,0)+
    line('M118 90L119 107M45 86L119 99L152 84M50 92L71 95M130 99L144 92');
  const clothBase=p('M6 84Q34 68 64 47L126 53L190 65Q174 84 139 113L95 104L43 99L9 92Z',cream)+
    p('M39 65L51 56L179 77L169 86ZM10 83L25 74L159 94L147 105Z','#e5a47d',0)+
    p('M22 94L81 50L95 52L41 97ZM68 100L121 54L135 56L85 102ZM118 107L163 61L179 64L135 111Z','#cf7051',0)+
    line('M17 88L27 90M41 95L46 95M98 100L108 102M166 83L179 70M93 54L119 57');
  const board=oval(74,80,44,14,wood)+oval(74,77,44,13,straw)+line('M42 79L52 81M88 83L102 81');
  return svg(200,120,g('linen',s?clothBase:fold)+
    (s?g('board',board+g('wedge',cheese,at(70,78,1.23,5))):'')+
    (s===2?g('flask',bottle,at(136,77,1.07))+g('walnut',walnut,at(103,88,.91))+g('hazelnut',nut,at(117,98,.92)):'')+
    g('corner',p('M0 0Q8 -3 19 -6L18 1Q25 4 19 6Q10 4 0 0Z',red,1.35)+line('M21 4L26 4M18 2L24 0'),s?at(123,105):at(107,101,.8)));
}
export const supplyDrawings={'provisions-shelf':shelf,'provisions-crate':crate,'provisions-sack':sack,'provisions-picnic':picnic};
