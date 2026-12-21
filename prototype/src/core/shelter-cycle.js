// Doorway landmarks on the completed artwork, normalized to 400 units wide.
// x is the centre of the visible face, sill is where the hero disappears.
export const doors={
  tent:{height:227,x:282,sill:184,width:61,
    mask:'M266 185 L263 54 Q280 154 313 181 Z'},
  tipi:{height:375,x:152,sill:349,width:101,
    mask:'M110 342 Q130 312 137 269 L159 226 Q188 286 196 350 Z'},
  wagon:{height:357,x:311,sill:199,width:95,
    mask:'M281 111 Q317 115 347 109 L337 196 L282 199 Z'},
};
export const cycleLength=11000;
function ramp(ms,a,b){
  const t=Math.max(0,Math.min(1,(ms-a)/(b-a)));
  return t*t*(3-2*t);
}
const beats=[
  [0,'sleeping',0,0],[3550,'sleeping',0,0],[4140,'sleeping',.44,-3],
  [4460,'sleeping',.39,-3],[5240,'sleepy',.93,2],[5650,'sleepy',.88,3],
  [6340,'content',1.05,-3],[7060,'curious',.96,-1],[7830,'returning',1,1],
  [8620,'content',.94,1],[9360,'sleeping',.75,4],[10200,'sleeping',0,0],
  [cycleLength,'sleeping',0,0],
];
export function shelterFrame(ms){
  const t=Math.max(0,Math.min(ms,cycleLength));
  const i=beats.findIndex(([at],i)=>i>0&&at>=t);
  const [start,from,h,x]=beats[i-1],[end,to,k,y]=beats[i];
  const u=ramp(t,start,end);
  const night=1-ramp(t,2950,5740)+ramp(t,8430,10650);
  const sleep=1-ramp(t,2900,4000)+ramp(t,10100,11000);
  return {night,sleep,rise:h+(k-h)*u,lean:x+(y-x)*u,
    breath:sleep*(1-Math.cos(t*Math.PI*4/2750))/2,
    gesture:{tilt:0,lift:0,from,to,progress:(t-start)/(end-start)}};
}

// The routine schedules by interaction type, while rendering uses the actual skin.
export const shelterRoutineType=id=>doors[id]?'tent':id;

// The grip leads the motion. On the way back the face clears the door first.
export function tentPose(ms){
  const hold=(a,b,c,d)=>ramp(ms,a,b)*(1-ramp(ms,c,d));
  const fingers=hold(3340,3730,10030,10440);
  const push=hold(3710,4730,9460,10080);
  const reach=hold(3910,5820,8700,9920);
  const forward=hold(4680,6220,8480,9520);
  const brace=hold(3860,4160,9790,10050);
  const width=68+reach*8+forward*16;
  const cx=274+reach*19+forward*8+hold(6620,7140,7380,8000)*4;
  const top=190-reach*80-forward*18+hold(5140,5530,5580,6190)*7;
  return {fingers,push,reach,forward,brace,width,cx,top};
}
