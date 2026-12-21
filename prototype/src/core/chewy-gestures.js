// Landmarks in the 506 × 1060 master. Mirror the arm across the shirt centre.
// Each arm holds elbow x/y, wrist x/y, palm rotation from downward, and finger extension.
const hip=[463,483,399,550,65,0];
const release=[463,479,426,544,17,.35];
const out=[489,468,554,458,-92,.55];
const up=[477,428,501,312,-172,1];
const tucked=[405,513,327,407,145,0];
const ready=[447,512,458,389,178,0];
const cheer=[454,476,478,329,194,0];
const belly=[437,496,325,540,91,.52];
const reach=[445,257,512,113,195,0];
// Time, expression, shoulder lift, torso tilt, right arm, optional left arm.
const rest=[0,'idle',0,0,hip];
export const gestures={
  greet:{label:'Приветствие',peak:960,frames:[
    rest,[300,'curious',-6,2,release,hip],[490,'returning',0,-1,out,hip],
    [750,'returning',9,-4,up,hip],[970,'returning',6,-3,[480,430,545,324,-149,1],hip],
    [1210,'returning',9,-4,[478,425,483,303,-194,1],hip],
    [1440,'returning',6,-3,[480,431,540,324,-151,1],hip],
    [1700,'returning',4,-2,up,hip],[2020,'content',0,0,out,hip],
    [2250,'idle',-4,1,release,hip],[2570,'idle',0,0,hip],
  ]},
  meal:{label:'Радость после еды',peak:1020,frames:[
    rest,[220,'surprised',-5,0,[462,510,355,486,106,0]],
    [480,'surprised',-22,-2,tucked],[615,'surprised',-26,-2,tucked],
    [730,'surprised',-9,-1,[431,505,453,390,181,0],ready],
    [880,'happy',19,2,[457,454,492,301,198,0],cheer],
    [1080,'happy',7,1,cheer],[1270,'happy',13,-1,[464,464,488,311,196,0]],
    [1540,'happy',2,0,ready],[1930,'content',-8,1,belly],
    [2390,'content',0,0,belly],[2670,'content',-4,0,belly],[3080,'idle',0,0,hip],
  ]},
  stretch:{label:'Потягивание',peak:1810,frames:[
    rest,[460,'sleepy',-16,3,[460,505,361,471,120,0]],
    [850,'sleepy',-25,4,ready],[1090,'sleepy',-18,4,ready],
    [1440,'content',10,-1,[489,355,542,206,199,0],[470,378,509,235,190,0]],
    [1860,'content',28,-5,reach,[449,277,510,126,190,0]],
    [2230,'content',25,-4,reach],[2610,'content',24,3,[449,271,521,127,197,0],reach],
    [3030,'content',8,1,[493,369,535,235,203,0]],
    [3350,'content',-6,0,ready],[3650,'idle',-9,0,[460,506,361,485,115,0]],
    [4050,'idle',0,0,hip],
  ]},
};
export function duration(key){return gestures[key].frames.at(-1)[0]}

// Shape-preserving cubic interpolation keeps the wrist moving through passing poses.
function interpolate(rows,i,t,k){
  const a=rows[i],b=rows[i+1],gap=b[0]-a[0];
  const slope=j=>{
    if(j<=0||j>=rows.length-1)return 0;
    const prev=rows[j-1],cur=rows[j],next=rows[j+1];
    const v=(cur[k]-prev[k])/(cur[0]-prev[0]),w=(next[k]-cur[k])/(next[0]-cur[0]);
    return v*w>0?2*v*w/(v+w):0;
  };
  return a[k]+(b[k]-a[k])*t*t*(3-2*t)+gap*t*(1-t)*((1-t)*slope(i)-t*slope(i+1));
}
const tracks=Object.fromEntries(Object.entries(gestures).map(([key,{frames}])=>[
  key,frames.map(([ms,,lift,tilt,right,left=right])=>[ms,lift,tilt,...right,...left])
]));
export function sampleGesture(key,ms){
  const rows=tracks[key],frames=gestures[key].frames;
  const time=Math.max(0,Math.min(ms,duration(key)));
  const i=rows.findIndex((r,j)=>j>0&&r[0]>=time)-1;
  const t=(time-rows[i][0])/(rows[i+1][0]-rows[i][0]);
  const values=rows[i].map((_,k)=>interpolate(rows,i,t,k));
  return {lift:values[1],tilt:values[2],right:values.slice(3,9),left:values.slice(9),
    from:frames[i][1],to:frames[i+1][1],progress:t};
}
