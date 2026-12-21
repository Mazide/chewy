// A routine may only use what is already built. It never grants progress.
// `stage` is one stage for the whole camp, as the stories set it, or the stage of each piece, as the
// app keeps them: {shelter, fire, supplies, garden}. The same rule decides chewy/chewy/Logic/CampRoutine.swift.
const levels=stage=>typeof stage==='number'?{shelter:stage,fire:stage,supplies:stage,garden:stage}:stage;
const inside=(phase,shelter)=>shelter==='hammock'?'rest':shelter==='tent'?(phase==='night'?'sleep':'peek'):null;

export function activities(phase,stage,shelter){
  const level=levels(stage);
  const ready=level.shelter===2, fire=level.fire>0, stocked=level.supplies>0, grown=level.garden===2;
  const rest=ready&&inside(phase,shelter);
  return ({
    morning:['water',stocked&&'stock','pet',rest],
    day:['pet',!grown&&'water',stocked&&'stock',rest,grown&&'water'],
    evening:[fire&&'warm','pet',stocked&&'stock',rest],
    night:[fire&&'warm',rest,'pet'],
  })[phase].filter(Boolean);
}

export function nextActivity(phase,stage,shelter,previous){
  const options=activities(phase,stage,shelter);
  return options[(options.indexOf(previous)+1)%options.length];
}

// A tap on a piece asks Chewy for its activity at any time of day, but, as the routine, only for what is
// built: the garden can always be watered, the fire must burn, the supplies must hold something, the
// tent or the hammock must be finished. The story's own taps are review controls and skip this.
export function chosenActivity(piece,phase,stage,shelter){
  const level=levels(stage);
  if(piece==='garden')return 'water';
  if(piece==='pet')return 'pet';
  if(piece==='fire')return level.fire>0?'warm':null;
  if(piece==='supplies')return level.supplies>0?'stock':null;
  if(piece==='shelter')return level.shelter===2?inside(phase,shelter):null;
  return null;
}
