import {stylePlate} from './chewy-style';
import {scenes} from './style-catalog';
import { CampBackdrop, Sky } from './CampBackdrop';
import { JOURNEY_STOPS } from './journey-world';
import './journey-camp.css';

export const camps = JOURNEY_STOPS.map((stop,i)=>({...stop,id:'stop-'+(i+1),variant:i%3}));
const references=['08-conifers','01-lake','02-grove','03-meadow','04-coast','05-alpine','06-desert','07-beach'];
export const originalCamps=references.map((plate,i)=>({
  ...camps[[0,3,6,9,15,21,18,16][i]],plate,name:scenes[plate],
}));
const ground={
  forest:['#91a263','#a2ad6c','#899e63'],lake:['#99ac6b','#98a461','#b0b878'],
  grove:['#bcac61','#d1af61','#bca25d'],meadow:['#afbc70','#92ae68','#a3b961'],
  mushroom:['#859966','#8fa562','#768e60'],coast:['#ddba80','#e9c991','#cbbb87'],
  canyon:['#e4ae74','#ce9062','#dda26d'],alpine:['#9aaf68','#88a567','#a6b577'],
  snow:['#dce7e6','#eef0e3','#cbdde4'],
};
const repeat=(n,fn)=>Array.from({length:n},(_,i)=><g key={i}>{fn(i)}</g>);
function Pine({x,y,k=1,snow=false,color='#526e54'}){
  return <g transform={`translate(${x} ${y}) scale(${k})`} strokeWidth=".93">
    <ellipse rx="27" ry="3.8" cy=".5" fill="#2e3829" opacity=".24" stroke="none"/>
    <path fill="#876344" d="M-13 1Q-6 -4 -7 -24L-9 -69L-5 -112L5 -97L6 -58L4 -45L7 -14Q8 -6 15 2L5 -1L1 3L-3 -1Z"/>
    <path fill="none" stroke="#513827" d="M-2 -7Q-4 -24 -1 -34M4 -15L2 -18M-5 -46L-4 -38M0 -31Q4 -36 2 -39Q-2 -40 0 -31"/>
    <path fill={color} d="M-8 -103Q-10 -82 -39 -58L-31 -60Q-42 -46 -52 -43Q-45 -40 -35 -45L-39 -39Q-18 -40 -4 -54L-6 -48L1 -52Q17 -39 31 -37L28 -42Q44 -36 55 -41Q44 -43 37 -55L45 -52Q24 -67 13 -100Z"/>
    <path fill="#263f35" opacity=".32" stroke="none" d="M-15 -87Q-23 -70 -34 -64L-22 -66L-26 -60Q-8 -62 0 -75Q15 -59 32 -58L24 -66L34 -64L13 -89Z"/>
    <path fill={color} d="M0 -164Q-7 -134 -25 -118L-16 -121Q-19 -111 -34 -96L-26 -98Q-29 -86 -45 -71Q-39 -70 -33 -74L-36 -69Q-23 -70 -15 -76L-18 -70Q-6 -75 0 -82Q8 -74 17 -73L15 -77Q26 -68 41 -69L36 -74L44 -72Q32 -85 25 -96L34 -93Q21 -106 16 -119L24 -116Q7 -139 0 -164Z"/>
    <path fill="none" d="M-23 -98Q-15 -98 -8 -106L-10 -100Q-4 -102 1 -109Q11 -97 21 -99M-14 -121Q-7 -123 -3 -129M13 -118L9 -121M-22 -56L-14 -61M6 -59Q12 -53 19 -53"/>
    {snow?<path fill="#edf1e5" d="M0 -167Q-9 -140 -26 -119Q-22 -112 -12 -120Q-6 -113 1 -123Q10 -112 23 -117Q7 -141 0 -167ZM-23 -92Q-30 -79 -45 -71Q-36 -62 -25 -74Q-12 -68 -4 -83Q13 -68 22 -75Q34 -64 43 -69L21 -92Q4 -81 -23 -92ZM-36 -54Q-24 -49 -12 -58Q-15 -43 -34 -44Q-42 -37 -49 -42Z"/>:
      <path fill="none" stroke="#b1b974" opacity=".68" d="M-13 -85L-19 -81M-25 -83L-28 -79M-11 -111L-15 -108M9 -92L13 -88M-3 -145L-6 -137M23 -53L29 -49"/>}
  </g>;
}
function Birch({x,y,k=1}){
  return <g transform={`translate(${x} ${y}) scale(${k})`}>
    <path fill="#d9943d" d="M-37 -91Q-66 -97 -48 -126Q-64 -150 -38 -166Q-43 -191 -19 -192Q5 -220 24 -188Q55 -184 44 -158Q71 -136 49 -114Q54 -85 23 -89Q-9 -70 -37 -91Z"/>
    <path fill="#edbd50" d="M-39 -131Q-65 -149 -38 -166Q-43 -191 -19 -192Q5 -220 24 -188Q55 -184 44 -158Q30 -135 12 -142Q-2 -121 -20 -133Z"/>
    <path fill="#e5ac42" d="M-42 -127Q-34 -145 -22 -136Q-7 -153 3 -134Q-1 -120 -20 -122Q-31 -112 -42 -127Z"/>
    <path fill="none" stroke="#86522f" d="M-38 -156Q-36 -166 -28 -165M9 -181Q21 -186 26 -173M18 -119Q29 -128 39 -117M-40 -102Q-35 -96 -27 -101"/>
    <path fill="#eee4c8" d="M-9 0Q-3 -49 -9 -95L-30 -125L-6 -104L-4 -153L4 -103L28 -131L5 -91Q2 -47 11 0L1 -3Z"/>
    <path fill="none" strokeWidth="2" d="M-6 -15L1 -17M6 -37L0 -36M-5 -58L1 -59M-6 -81L-1 -81"/>
  </g>;
}
function Mushroom({x,y,k}){
  return <g transform={`translate(${x} ${y}) scale(${k})`}>
    <path fill="#f0d9ac" d="M-9 0Q-3 -7 -6 -26L4 -29Q3 -16 10 -4Q6 3 -9 0Z"/>
    <ellipse fill="#34452a" rx="15" ry="2.9" opacity=".23" stroke="none"/>
    <ellipse fill="#ebb777" cx="-1" cy="-22" rx="23" ry="5"/>
    <path fill="none" strokeWidth=".7" d="M-10 -22L-17 -19M8 -23L15 -19M0 -14Q-1 -9 -3 -7"/>
    <path fill="#c56440" d="M-25 -20C-25 -35 -14 -49 -3 -48Q12 -50 24 -26Q28 -17 13 -20Q-4 -23 -25 -20Z"/>
    <path fill="#f5e5c0" stroke="none" d="M-11 -39q9 -8 10 0q-3 6 -10 0M7 -30q-2 -7 5 -4q6 8 -5 4M-17 -26q-4 -6 5 -6q6 7 -5 6"/>
  </g>;
}
function Cliff({x,y,k}){
  return <g transform={`translate(${x} ${y}) scale(${k})`}>
    <ellipse rx="102" ry="6" cy="3" fill="#894e36" stroke="none" opacity=".33"/>
    <path fill="#ba6948" d="M-93 1Q-77 -19 -69 -47L-57 -52L-48 -60L-45 -90L-49 -95L-42 -115L-35 -119Q-38 -135 -33 -143L29 -145L41 -136L43 -100L52 -94L55 -44L91 0Q4 8 -93 1Z"/>
    <path fill="#df8d57" d="M-93 1Q-77 -19 -69 -47L-57 -52L-48 -60L-45 -90L-49 -95L-42 -115L-35 -119Q-38 -135 -33 -143L16 -144L12 -114L5 -110L8 -77L-1 -56L-3 -26L-22 -2Q-60 3 -93 1Z"/>
    <path fill="#984b36" opacity=".5" stroke="none" d="M15 -136L27 -131L23 -105L31 -93L18 -69L16 -48L28 -38L5 -39L11 -74Z"/>
    <path fill="none" stroke="#984b36" d="M-29 -134L-32 -121M-22 -70L-23 -84M-12 -65L-9 -99L-6 -103M32 -88L35 -68M-58 -32L-48 -36M-54 -24L-32 -30L-30 -39"/>
    <path fill="none" d="M-41 -108L5 -110M15 -113L42 -109M-47 -68L-13 -72M14 -81L51 -77M-59 -46L-17 -48M-34 -112L-32 -91"/>
  </g>;
}
function Ridge({v}){
  return <g transform={`translate(${[0,22,46][v]} 0)`}>
    <path fill="#839da1" d="M-80 290L18 155L41 173L65 144Q84 130 92 110L104 103Q117 74 129 66L145 78L149 89L173 110L182 128L202 148L233 126L249 147L262 151L318 207L355 164L379 132L390 129L409 100L433 112L470 149L510 135L700 307Z"/>
    <path fill="#e9eee1" d="M65 144Q84 130 92 110L104 103Q117 74 129 66L145 78L149 89L173 110L182 128L202 148L175 136L159 123L165 143L148 126L138 130L130 114L114 129L106 118L95 134L88 130ZM355 164L379 132L390 129L409 100L433 112L470 149L436 137L439 150L405 132L391 145L389 136Z"/>
    <path fill="none" stroke="#546e78" d="M128 76L121 95L110 105M133 83L137 98L155 111M155 147L166 162M88 144L70 168M234 136L201 178M408 114L391 131"/>
    <path fill="#65848a" stroke="none" d="M65 237L130 114L114 191L139 169L111 222ZM315 231L405 132L380 194L412 175L388 226Z"/>
  </g>;
}
function Distance({biome:b,variant:v}){
  const water=b==='coast'||b==='lake';
  const snow=b==='snow';
  return <>
    {(snow||b==='alpine'||b==='lake'&&v===2)&&<Ridge v={v}/>}
    {b==='canyon'?<>
      <path fill="#ce9076" d="M-2 181L38 178Q55 174 54 152L60 136Q91 129 121 135L126 151L131 149Q130 170 144 176L185 183L199 179L232 192L243 184L262 176L270 148Q307 151 339 144L349 181L400 162V320H-2Z"/>
      <path fill="none" stroke="#ac7053" d="M61 145Q87 140 121 143M69 150L66 162L69 169M85 163L92 151M276 154L318 153M270 167L281 165"/>
      {[[[12,252,1.35],[350,258,.8]],[[95,255,.88],[273,265,1.35],[395,269,1.6]],[[8,240,.62],[166,261,.48],[347,261,1.15]]][v].map(([x,y,k])=><Cliff key={x} x={x} y={y} k={k}/>)}
    </>:b==='coast'?<>
      <g stroke="#415450">
        {v!==1&&<g transform={v===2?'translate(-25 -32) scale(1 1.15)':undefined}>
          <path fill="#80999a" d="M-2 225V163Q19 156 43 168L54 188L60 186L69 202Q77 204 80 209Q118 213 137 222L156 225Z"/>
          <path fill="#84915d" d="M-2 157Q20 155 32 163L44 165L49 176Q31 168 20 171L12 166L-2 168Z"/>
          <path fill="none" d="M19 178L24 195L31 200M43 188L47 202L54 206M4 213Q39 208 57 217M88 221L76 217"/>
        </g>}
        {v!==0&&<g transform={v===1?'translate(0 24) scale(1 .9)':undefined}>
          <path fill="#789598" d="M392 226V151L372 158L341 159L334 164L330 182L319 184L310 205L276 214L265 226Z"/>
          <path fill="#879761" d="M392 150Q377 157 359 157Q341 154 334 161L331 171L348 166L364 168L373 164L392 164Z"/>
          <path fill="none" d="M349 175L345 189L341 191L339 203M379 177Q371 189 372 197M327 191L321 208L303 213M356 218L361 211L372 210"/>
        </g>}
        <path fill="#728783" d="M189 224L198 218L202 218L204 210L215 209L223 221L235 224Z"/>
      </g>
      {v===1&&<g fill="#efeacf"><path d="M62 218L68 211L65 167Z M69 171L96 210L69 210Z"/><path fill="#95573e" d="M55 215H101L93 222H62Z"/></g>}
    </>:<>
      <path fill={snow?'#acbec9':b==='grove'?'#c79d50':'#809c83'} d={['M-2 164Q99 211 202 176T392 193V327H-2Z','M-2 200Q145 118 252 191T392 182V320H-2Z','M-2 181Q110 114 207 184Q300 225 392 148V320H-2Z'][v]}/>
      {(b==='meadow'||b==='grove')&&<g fill={b==='meadow'?'#73905d':'#c2843e'} stroke="none">
        {repeat(13,i=><path transform={`translate(${i*36-16} ${212+(i*7)%8}) scale(${.56+(i*13%7)*.13})`} d="M-32 0Q-38 -16 -24 -17Q-19 -32 -4 -25Q10 -34 17 -18Q33 -19 34 0Z"/>)}
      </g>}
      {b!=='meadow'&&b!=='grove'&&<g fill={snow?'#809ba7':'#54786b'} stroke="none">
        {repeat(31,i=><path transform={`translate(${i*14-12} 225) scale(1 ${.24+((i*7+v*5)%17)/27})`} d="M-17 1Q-6 -26 -9 -32L-15 -29Q-8 -40 -5 -57L-9 -53Q-2 -76 0 -93Q4 -68 10 -54L6 -58Q9 -37 14 -30L8 -32Q13 -9 19 2Z"/>)}
      </g>}
      <path fill={snow?'#c6d9df':b==='grove'?'#b68b46':'#72915e'} d={`M-2 209Q${90+v*90} ${240-v*26} 392 201V330H-2Z`}/>
    </>}
    {water&&<g>
      <path fill={b==='lake'?'#76afb3':'#65a7bc'} d="M-2 223Q171 221 392 223V320H-2Z"/>
      <path fill="none" stroke="#deebe0" strokeWidth="1.7" d="M8 237Q34 239 71 236M123 230H151M232 241L253 240M298 231H357M169 249H195M55 260H91M358 257H381M215 234H224"/>
      <g fill="none" stroke="#d5e8d9" opacity=".77" className="journey-ripple">
        <path d="M27 232l11 1 6 -1M67 245q13 -3 29 0M212 249q17 -3 39 0M262 235l20 -1M152 239l25 1M303 244l24 -1"/>
      </g>
      <path fill="#e9edcf" stroke="none" d="M0 259Q80 246 185 260T390 253L390 255Q295 277 185 262Q80 248 0 261Z"/>
    </g>}
  </>;
}

// The middle distance is kept above the shelter footprint.
function Landmark({biome:b,variant:v}){
  if(b==='lake'&&v===2)return <g fill="#a8784b">
    <path d="M275 229L334 228L382 264L296 267Z"/>
    <path fill="none" d="M281 237L345 236M286 245L354 243M291 254L368 253"/>
    {[ [275,231],[334,229],[295,263],[377,259] ].map(([x,y])=><g key={x} transform={`translate(${x} ${y})`}><path d="M-3 4L-4 -15H4L3 4Z"/><ellipse cy="-15" rx="4" ry="2" fill="#e3b878"/></g>)}
  </g>;
  if(b==='forest'&&v===2)return <g>
    <path d="M32 260L74 248L109 277L69 296Z" fill="#ab794c"/>
    <path d="M42 271L83 256M51 280L93 264M60 288L101 271M40 265L83 251" fill="none"/>
    <path fill="#826145" d="M34 263L32 241L36 240L39 261ZM66 296L63 272L67 271L71 294ZM103 277L102 253L107 252L108 276ZM71 250L70 230L74 230L76 249Z"/>
    <path d="M34 245Q47 269 65 276M73 235Q81 253 104 257" fill="none"/>
  </g>;
  if(b==='coast'&&v===2)return <g transform="translate(353 163)">
    <path fill="#efeacf" d="M-14 0L-8 -56L8 -56L15 0Z"/>
    <path fill="#c56041" d="M-11 -22L-9 -35H10L12 -22ZM-12 -54V-69L0 -79L12 -69V-54Z"/>
    <path fill="#f7d069" d="M-9 -57V-68H9V-57Z"/><path d="M0 -68V-57M-15 -54H15M-4 0V-12Q0 -17 4 -12V0" fill="#5d5547"/>
  </g>;
  if(b==='coast'&&v===0)return <g>
    <path fill="#e9cd92" d="M-4 263Q31 227 89 265Q39 252 -4 281Z"/>
    {repeat(6,i=><path fill="#9b994e" transform={`translate(${6+i*9} ${257+i%3*3}) scale(${.4+i%3*.23})`} d="M0 0Q-4 -20 -14 -26Q-5 -24 1 -16L1 -38L5 -14L13 -29L7 0"/>)}
  </g>;
  if(b==='meadow'&&v===2)return <g transform="translate(295 220)">
    <path fill="#efdbb1" d="M-17 3L-9 -51L10 -51L16 3Z"/>
    <path fill="#b96143" d="M-17 -49Q-3 -78 16 -50Z"/>
    <path fill="#755741" d="M-5 2V-11Q-2 -16 4 -12V2Z"/>
    <g transform="translate(0 -43)"><g className="journey-mill">{repeat(4,i=><path transform={`rotate(${i*90+30})`} fill="#efc58c" d="M0 0L-1 -44L-9 -43L-7 -13L0 -13Z"/>)}
      <circle r="3" fill="#774c36"/></g></g>
  </g>;
  if(b==='grove'&&v===2||b==='snow'&&v===1||b==='alpine'&&v===0)return <g transform={`translate(${b==='snow'?133:270} 236)`}>
    <ellipse rx="38" ry="5" cy="3" fill="#463322" opacity=".23" stroke="none"/>
    <path fill="#9e6947" d="M-30 2V-27H26V2Z"/>
    <path fill={b==='snow'?'#f3efe1':'#b55c39'} d="M-37 -25L-23 -47L17 -49L34 -26Z"/>
    <path fill="#f1c46c" d="M-23 -18H-12V-7H-23ZM9 -18H20V-7H9Z"/>
    <path fill="#655341" d="M-6 2V-17H4V2Z"/>
  </g>;
  if(b==='alpine'&&v===2||b==='snow'&&v===2)return <g transform="translate(49 278)" fill="#887257">
    <path d="M-30 1Q-29 -11 -16 -11Q-20 -19 -8 -21Q-15 -34 2 -33Q13 -33 8 -22Q25 -21 18 -11Q29 -9 30 0Z"/>
    <path fill="none" d="M-16 -11L18 -11M-8 -21L8 -22"/>
    <path fill="#dd9348" d="M-2 -33L-4 -76H-1L0 -72L33 -64L1 -56L1 -33Z"/>
  </g>;
  if(b==='mushroom'&&v===2)return <g transform="translate(196 250) scale(.85)">
    <path fill="#b78861" d="M-42 0Q-19 -30 -28 -55H29Q20 -19 42 0Z"/>
    <path fill="#844435" d="M-60 -43Q-50 -98 -12 -91Q28 -109 61 -51Q68 -36 34 -43Q-4 -49 -60 -43Z"/>
    <path fill="#f6d6a9" stroke="none" d="M-27 -67q0 -17 11 -10q8 12 -11 10M8 -78q9 -12 14 2q-5 12 -14 -2M31 -53q3 -12 11 -5q3 9 -11 5"/>
    <path fill="#5f4635" d="M-20 0V-18Q-10 -36 1 -18V0Z"/><circle cx="15" cy="-20" r="7" fill="#fad679"/>
  </g>;
  return null;
}

// Small groups at the edges keep the centre clear for the character and props.
function Verges({biome:b,variant:v}){
  const sand=b==='coast'||b==='canyon', snow=b==='snow', autumn=b==='grove';
  const moss=b==='mushroom';
  const grass=autumn?'#bd8c3e':moss?'#537d51':'#78954e';
  return <>
    <g stroke="none" opacity=".21" fill={snow?'#7799b4':sand?'#ad6137':'#465c33'}>
      <path d="M0 296Q34 288 77 299L60 301Q88 302 123 311Q61 308 44 317L67 320Q43 320 0 335ZM390 273Q358 285 319 278L335 285L281 291Q355 296 390 311Z"/>
      <path d="M390 573Q357 560 328 573L353 577Q312 579 300 593Q331 586 390 602ZM0 634Q21 619 70 633L40 636Q65 638 92 648Q24 641 0 667Z"/>
    </g>
    {[[5,325,1.2],[373,300,.9],[20,644,1],[383,587,1.24]].map(([x,y,k],i)=>
      <g key={x} transform={`translate(${x} ${y+((v+i)%3)*7}) scale(${i%2?-k:k} ${k})`} strokeWidth=".82">
        <ellipse fill="#392f21" opacity=".18" rx="31" ry="4" stroke="none"/>
        <path fill={sand?'#bb8157':snow?'#9dacb0':'#888571'} d="M-18 -1Q-19 -9 -13 -10L-7 -16Q2 -18 9 -13Q13 -11 14 -5L17 -2Q5 3 -18 -1Z"/>
        <path fill={snow?'#faf7ed':sand?'#efc08c':'#aeaa8e'} d="M-15 -10Q-11 -19 -5 -17Q4 -20 10 -13L6 -9L-4 -7Z"/>
        <path fill={sand?'#eac089':'#b7af98'} d="M15 -1Q21 -9 25 -4L28 0Q22 2 15 -1Z"/>
        {!sand&&!snow&&<g stroke="#354731">
          <path fill={grass} d="M-13 -1Q-21 -18 -32 -22Q-19 -25 -9 -14Q-14 -26 -7 -36Q3 -27 -2 -15Q4 -27 19 -28Q18 -17 5 -10Q17 -14 25 -11Q17 -3 1 -3Z"/>
          <path fill="none" d="M-5 -7L-7 -25M1 -10L11 -21M-9 -9L-20 -18"/>
          <path fill={autumn?'#dda143':'#9aa95b'} d="M-9 1Q-22 -1 -22 -11Q-9 -9 -7 -4Q-7 -14 -3 -17Q1 -10 0 -4Q6 -13 16 -9Q8 0 -1 2Z"/>
        </g>}
      </g>)}
    {autumn&&repeat(12,i=><path transform={`translate(${i%2?339+i*4:8+i*5} ${325+i*28}) rotate(${i*71})`} fill={i%2?'#d77739':'#eac456'} stroke="#87552e" strokeWidth=".7" d="M-7 -3Q4 -8 9 1Q3 7 -7 -3L-11 -2Z"/>)}
  </>;
}
function Clearing({biome:b,variant:v}){
  const snow=b==='snow', meadow=b==='meadow', grove=b==='grove';
  const pine=['forest','snow','mushroom','alpine'].includes(b);
  const sand=b==='coast'||b==='canyon';
  const shade=ground[b][v];
  return <>
    <path fill={shade} d={['M-2 271Q94 249 190 271T393 262V850H-2Z','M-2 260Q96 284 228 265T393 269V850H-2Z','M-2 263Q127 243 208 264Q308 284 393 259V850H-2Z'][v]}/>
    {b==='forest'&&v===2&&<path fill="#88babe" d="M-2 285Q120 247 233 272Q341 285 395 264V289Q369 310 217 279Q91 266 -2 332Z"/>}
    {b==='forest'&&v===2&&<path d="M3 301Q19 292 44 291M91 269L114 268M134 267Q177 262 211 270M275 286Q295 290 317 285" fill="none" stroke="#d9f1e4" className="journey-ripple"/>}
    <Verges biome={b} variant={v}/>
    <Landmark biome={b} variant={v}/>
    {pine&&[[[24,307,1.62],[74,272,.72],[362,285,1.16],[397,327,1.97]],[[5,304,2.13],[52,282,1.36],[333,270,.75],[377,313,1.92]],[[7,261,.95],[47,252,.55],[327,267,1.03],[390,301,1.6]]][v].map(([x,y,k],i)=>
      <Pine key={x} x={x} y={y} k={k*(b==='alpine'&&v!==1?.54:1)} snow={snow} color={b==='mushroom'?(i%2?'#3f6456':'#58775d'):i%2?'#526a4c':'#627d54'}/>)}
    {(grove||meadow)&&[[[21,300,1.38],[78,266,.73],[374,281,1.04]],[[4,290,1.04],[323,259,.61],[377,293,1.42]],[[48,272,.62],[356,271,.76]]][v].map(([x,y,k])=>
      grove?<Birch key={x} x={x} y={y} k={k}/>:<Pine key={x} x={x} y={y} k={k*.49}/>)}
    {b==='lake'&&<g>
      {v!==1&&<Pine x={v?7:368} y={290} k={1.42}/>}
      {repeat(v===1?17:7,i=><g transform={`translate(${i%2?390-i*5:i*5} ${277+i%4*4}) rotate(${i*19%30-15})`}>
        <path fill="#79834b" d="M0 0Q-11 -13 -10 -35L1 -8L9 -30L3 0Z"/>
        <path d={`M1 0V-${36+i%3*8}`}/><rect fill="#81583d" x="-1" y={-45-i%3*8} width="4" height="14" rx="2"/>
      </g>)}
    </g>}
    {b==='mushroom'&&repeat(8,i=><Mushroom x={i%2?392-i*8:i*10+7} y={288+(i*19)%47} k={(i%3===0?1.54:.66)*(v===1?1.36:v===2?.72:1)}/>)}
    {snow&&<path fill="#eef4ef" stroke="#95aab0" d="M-2 339Q32 301 93 322Q41 324 -2 359M392 291Q338 263 301 287Q356 278 392 307M-4 662Q18 623 94 636Q40 642 -4 689M394 583Q347 563 323 588Q369 573 394 606"/>}
    {b==='canyon'&&<g transform={`translate(${v===1?354:33} 302) scale(${v===2?.7:1})`} fill="#778959">
      <path d="M-6 0L-7 -24Q-26 -24 -24 -49Q-20 -57 -16 -50Q-16 -33 -7 -34L-7 -69Q0 -81 6 -69L6 -46Q15 -44 15 -61Q20 -69 24 -61Q26 -32 6 -36L7 0Z"/>
      <path fill="#d66442" d="M-3 -71Q-15 -78 -6 -82Q-2 -91 4 -83Q12 -80 5 -73Z"/>
    </g>}
    {meadow&&repeat(32,i=><g transform={`translate(${(i*113+i*i*7)%390} ${221+(i*i*13+i*7)%41})`}>
      <path d="M0 0L1 -7" stroke="#536342"/>
      <path fill={v===1?'#e2aeb7':i%3?'#f6ebc7':'#e5b052'} stroke="#5f5836" strokeWidth=".7" d="M0 -6Q-7 -9 -2 -11Q2 -16 3 -11Q9 -7 0 -6Z"/>
    </g>)}
    {repeat(17,i=>{
      const x=(i%2?390:0)+(i%2?-1:1)*(7+(i*37+v*13)%56),y=i<8?293+(i*19)%54:546+(i*43)%179;
      return <g transform={`translate(${x} ${y}) scale(${i<8?.72:1})`}>
        {snow?<path fill="none" stroke="#a0b6c3" d="M-8 0Q-3 -4 9 -1M5 3L13 2"/>:sand?
          b==='coast'&&v===1&&i%3===0?<path fill="#f6dfbc" d="M0 0Q-15 -6 -9 -11Q-5 -15 0 -12Q8 -16 10 -8L4 0ZM0 0L-5 -9M3 -1L5 -8"/>:
          <path stroke="#98734f" fill="#cc9964" d="M-8 1L-5 -4L2 -5L7 0ZM10 3H15"/>:
          <g className="journey-grass"><path fill={grove?'#b28144':'#75854a'} stroke="#465235" d="M-7 0L-13 -7L-4 -3L-6 -13L0 -4L7 -9L5 -3L12 -4L7 0"/>
            {(meadow||b==='alpine'&&v===0)&&<><path d="M0 -3L-2 -17"/><path fill={v===1?'#e6a2a1':i%3?'#efeacf':'#e8b542'} d="M-2 -17C-12 -19 -7 -25 -3 -22Q0 -29 3 -22Q10 -18 3 -16Q2 -10 -2 -17Z"/></>}
          </g>}
      </g>;
    })}
  </>;
}

export function JourneyBackdrop({camp,phase='day',motion=true,atmosphere=true}){
  const {biome:b,variant:v}=camp;
  const flakes=b==='snow', leaves=b==='grove', dark=phase==='night';
  const flies=dark&&['lake','meadow','forest','mushroom'].includes(b);
  const birds=atmosphere&&!dark&&!flakes&&<g className="journey-birds" fill="none" stroke="#34483c" strokeWidth="2.4" strokeLinecap="round">
        <path d="M59 137Q68 134 75 143Q78 133 90 131M105 118Q113 117 117 123Q121 115 129 116M109 156Q115 154 119 161Q124 152 130 152"/>
      </g>;
  const air=atmosphere&&(flakes||leaves||flies)&&<svg className="journey-air" viewBox="0 0 390 844" preserveAspectRatio="none">
      {repeat(flakes?58:flies?15:9,i=><g transform={`translate(${(i*137+v*57)%390} ${flies?233+(i*41)%348:(i*127)%820-80})`}>
        <g className={flies?'journey-fly':'journey-fall'} style={{animationDelay:-i*1.73+'s',animationDuration:(flies?3+i%4:6+i%7)+'s'}}>
          {leaves?<path fill={i%2?'#da893f':'#efbd50'} stroke="#755332" d="M0 0Q-9 -2 -8 -11Q3 -9 0 0L3 4Z"/>:
            <circle r={flies?2:i%3*.6+1} fill={flies?'#fff596':'#fff'}/>}
        </g>
      </g>)}
    </svg>;
  if(camp.plate)return <div className="journey-view" data-live={motion&&atmosphere} style={{height:'100%'}}>
    <CampBackdrop plateUrl={stylePlate} id={camp.plate} label={camp.name} phase={phase} paused={!motion}
      skyContent={birds} foreground={air}/>
  </div>;
  return <div className="camp-backdrop journey-view" role="img" aria-label={camp.name} data-phase={phase} data-weather="clear" data-live={motion&&atmosphere}>
    <Sky horizon={['snow','alpine'].includes(b)?192:b==='coast'?342:269} phase={phase} weather="clear">
      {birds}
    </Sky>
    <svg className="camp-backdrop-base" viewBox="0 0 390 844" preserveAspectRatio="none" stroke="#343529" strokeWidth="1.1" strokeLinejoin="round" strokeLinecap="round">
      <Distance {...camp}/><Clearing {...camp}/>
    </svg>
    {air}
  </div>;
}
