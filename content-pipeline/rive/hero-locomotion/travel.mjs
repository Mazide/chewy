// The walk covers 300 units during 30 frames of support. The bounding
// stride has two 24-frame steps, including a short flight after push-off.
const start=86;
const stopFrame=gait=>start+(gait===2?4*24:7*30);
export const endFrame=(gait=2)=>stopFrame(gait)+74;
export function crossing(frame,gait=2){
  const stop=stopFrame(gait);
  const elapsed=Math.max(0,Math.min(frame-start,stop-start));
  const speed=Math.min(1,elapsed/14);
  const distance=elapsed<14?elapsed*speed/2:elapsed-7;
  const after=Math.max(0,Math.min(frame-stop,14));
  const travel=distance+after*(1-after/28);
  return {
    view:frame<36?0:frame<stop+20?1:2,
    gait:frame>=start&&frame<stop?gait:0,
    travelX:Math.round(90+travel*(gait===2?22:10)),
    travelY:Math.round(25+travel*(gait===2?1:28/30)),
  };
}

export function heading(view,remaining){
  if(!view)return 0;
  const t=Math.max(0,Math.min(1,(40-remaining-11)/28));
  const blend=t*t*(3-2*t);
  return Math.round(100*(view===1?blend:1-blend));
}

// The CLI advances one 60 Hz tick per data command, even if it sets the same
// value. Account for these ticks once, in both the preview and MP4 recorder.
export function commandClock(){
  let previous={},debt=0;
  return (values,frames)=>{
    const commands=[];
    for(const [key,value] of Object.entries(values)){
      if(previous[key]!==value)commands.push('data '+key+'='+value);
    }
    const left=frames-commands.length-debt;
    debt=Math.max(0,-left);
    if(left>0)commands.push('advance '+left);
    previous={...values};
    return commands;
  };
}
