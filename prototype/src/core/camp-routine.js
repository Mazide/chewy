// A routine may only use what is already built. It never grants progress.
// `stage` is one stage for the whole camp, as the stories set it, or the stage of each piece, as the
// app keeps them: {shelter, fire, supplies, garden}. The same rule decides chewy/chewy/Logic/CampRoutine.swift.
export function activities(phase,stage,shelter){
  const level=typeof stage==='number'?{shelter:stage,fire:stage,supplies:stage,garden:stage}:stage;
  const ready=level.shelter===2, fire=level.fire>0, stocked=level.supplies>0, grown=level.garden===2;
  const rest=ready&&(shelter==='hammock'?'rest':shelter==='tent'?(phase==='night'?'sleep':'peek'):null);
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
