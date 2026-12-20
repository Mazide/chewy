export const poses={
  stand:'Стоит', walk:'Идёт', run:'Бежит', sit:'Сидит', squat:'Присел', bend:'Наклонился',
  reach:'Тянется', wave:'Машет рукой', stretch:'Потягивается', jump:'Прыгает',
};
export const facing={idle:0,joy:0,warm:62,water:-64,pet:52,stock:66,rest:155,peek:174,sleep:174};
export const smooth=t=>{const x=Math.min(1,Math.max(0,t));return x*x*(3-2*x)};
export const turn=(a,b,t)=>a+(((b-a+540)%360+360)%360-180)*smooth(t);
export function route(from,to,dx,dy,t,steps){
  const heading=Math.atan2(dx,dy*.65)*180/Math.PI;
  const start=typeof from==='number'?from:facing[from]??0,end=facing[to]??0;
  const distance=smooth((t-.12)/.76);
  const angle=t<.5?turn(start,heading,t/.32):turn(heading,end,(t-.68)/.32);
  return {angle,distance,cycle:distance*steps*.5,weight:smooth(t/.21)*smooth((1-t)/.21)};
}

// Lateral position, height on the drawing and distance along the line of travel.
// Project the same joint centres for all angles. Depth determines layer order.
function joints(angle,pose,cycle,weight){
  const radians=angle*Math.PI/180,s=Math.sin(radians),c=Math.cos(radians);
  const u=2*Math.PI*cycle,step=Math.sin(u),lift=Math.cos(u);
  const run=pose==='run', walking=pose==='walk'||run;
  const sit=pose==='sit',low=pose==='squat',bend=pose==='bend',jump=pose==='jump';
  const bounce=jump?Math.max(0,Math.sin(u)):0;
  const hip=(sit?919:low?827:659)+(walking?weight*(Math.abs(lift)*(run?-31:-14)+5):jump?(-158*bounce+Math.max(0,-step)*51):0);
  const tilt=bend?44:low?23:run?17:pose==='pet'?13:pose==='water'?9:walking?5*weight:0;
  const theta=tilt*Math.PI/180;
  const project=(x,y,z)=>[255+x*c+z*s,y+(x*s-z*c)*.095,z*c-x*s];
  const torso=(x,h,z=0)=>project(x,hip-h*Math.cos(theta)+z*Math.sin(theta),h*Math.sin(theta)+z*Math.cos(theta));
  const limbs=[-1,1].map(side=>{
    const phase=side*step,up=Math.max(0,side*lift);
    const stride=walking?phase*weight*(run?174:121):0;
    const stagger=-side*s*37*(walking?1-weight:1);
    const clearance=walking?weight*up*(run?137:60):0;
    const thigh=project(side*66,hip,0);
    const foot=project(side*(sit?124:low?123:walking?103-60*weight:103),955-clearance-147*bounce,
      sit?279:low?6:stride+stagger);
    const knee=project(side*(sit?110:low?128:walking?86-35*weight:86),
      sit?845:low?770:(hip+955-clearance-147*bounce)*.5-16,
      sit?126:low?152:(stride+stagger)*.49+clearance*.95+(jump?bounce*68+Math.max(0,-step)*78:0));
    const shoulder=torso(side*75,257);
    let elbow=torso(side*203,171),wrist=torso(side*143,107,34);
    if(walking){
      elbow=torso(side*(202-78*weight),171-44*weight, -stride*.55);
      wrist=torso(side*(143-27*weight),107-67*weight+Math.abs(stride)*.34,26-stride*1.27);
    }else if(sit||low){
      elbow=torso(side*133,154,70);wrist=project(side*119,knee[1]-29,sit?145:164);
    }else if(bend){
      elbow=project(side*94,605,232);wrist=project(side*99,742,241);
    }else if(pose==='wave'&&side===(s>.16?-1:1)){
      elbow=torso(211*side,300,-80);wrist=torso((260+Math.sin(u)*48)*side,436,-155);
    }else if(pose==='stretch'||jump){
      elbow=torso(side*216,323,side*85);wrist=torso(side*260,457+Math.sin(u)*11,side*138);
    }else if(pose==='reach'){
      elbow=torso(side*97,235,133);wrist=torso(side*70,251,275);
    }else if(pose==='warm'){
      elbow=torso(side*97,158,76);wrist=torso(side*73,133+Math.sin(u)*10,229);
    }else if(pose==='pet'&&side===-1){
      elbow=[379,528];wrist=[466+Math.sin(u)*15,655+Math.cos(u)*10];
    }else if(pose==='stock'&&side===-1){
      elbow=[385,512];wrist=[478,570];
    }else if(pose==='water'&&side===1){
      elbow=[137,443];wrist=[67,456];
    }
    return {side,thigh,knee,foot,shoulder,elbow,wrist};
  });
  if(s>0)limbs.reverse();
  return {s,c,hip,limbs,tilt,neck:torso(0,294)};
}

export function skeleton(angle,pose,cycle,weight=1,transition){
  const body=joints(angle,pose,cycle,weight);
  if(!transition||weight>=1)return body;
  const previous=joints(angle,transition,0,1);
  const blend=(a,b)=>a+(b-a)*weight;
  const point=(a,b)=>[blend(a[0],b[0]),blend(a[1],b[1])];
  body.tilt=blend(previous.tilt,body.tilt);
  body.neck=point(previous.neck,body.neck);
  body.limbs.forEach((limb,i)=>{
    for(const key of ['shoulder','elbow','wrist']){
      limb[key]=point(previous.limbs[i][key],limb[key]);
    }
  });
  return body;
}
