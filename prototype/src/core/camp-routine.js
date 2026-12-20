// A routine may only use what is already built. It never grants progress.
export function activities(phase,stage,shelter){
  const ready=stage===2, fire=stage>0;
  const rest=ready&&(shelter==='hammock'?'rest':shelter==='tent'?(phase==='night'?'sleep':'peek'):null);
  return ({
    morning:['water',fire&&'stock','pet',rest],
    day:['pet',stage<2&&'water',fire&&'stock',rest,stage===2&&'water'],
    evening:[fire&&'warm','pet',fire&&'stock',rest],
    night:[fire&&'warm',rest,'pet'],
  })[phase].filter(Boolean);
}

export function nextActivity(phase,stage,shelter,previous){
  const options=activities(phase,stage,shelter);
  return options[(options.indexOf(previous)+1)%options.length];
}
