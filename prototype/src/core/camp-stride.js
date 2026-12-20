// Joint positions in the 506 × 1060 master. The planted foot moves back
// relative to the pelvis while the other follows a smooth arc past it.
export function strideFrame(t,steps,dx,dy,width){
  const beat=t*steps;
  const fraction=beat%1;
  const turn=Math.sin(Math.min(1,Math.min(beat,steps-beat)*1.45)*Math.PI/2);
  const horizontal=Math.min(120,Math.abs(dx)*506/(width*steps));
  const depth=Math.min(50,Math.abs(dy)*506/(width*steps));
  const sign=Math.sign(dx||1);
  const rise=Math.sin(Math.PI*fraction)**2;
  const swing=fraction*fraction*(3-2*fraction);
  const facing=sign*turn;
  const lean=turn*(.35+.65*Math.min(1,horizontal/76));
  const legs=[-1,1].map((side,i)=>{
    const lifting=Math.floor(beat)%2===i;
    const travel=(lifting?2*swing-fraction-.5:.5-fraction)*turn;
    const lift=(lifting?rise*(43+depth*.25):0)*turn;
    const shift=travel*horizontal*sign-side*lean*38;
    const footY=travel*depth*Math.sign(dy)-lift;
    const bend=lift*.87*sign;
    return {
      kneeX:shift*.54+bend,kneeY:footY*.45,shift,footY,
      boot:`translate(${shift}px,${footY}px) rotate(${lifting?sign*rise*10*turn:0}deg)`,
      arm:travel*sign*31,
    };
  });
  return {legs,turn,facing,rise,lean};
}

// One continuous contour through the knee avoids an open seam on bent legs.
export function legContour({kneeX,kneeY,shift,footY},i,cut){
  const shorts=cut==='shorts',cargo=cut==='cargo';
  const w=shorts?21:cargo?33:23;
  const h=shorts?717:664;
  const hip=i?326:186;
  const knee=(i?345:167)+kneeX;
  const y=(shorts?812:786)+kneeY;
  const ankle=(i?361:150)+shift;
  const end=(shorts?968:907)+footY;
  return `M${hip-w} ${h} L${knee-w} ${y-14} Q${knee-w} ${y} ${knee-w+(ankle-knee)*.12} ${y+14} L${ankle-w} ${end} L${ankle+w} ${end} L${knee+w+(ankle-knee)*.12} ${y+14} Q${knee+w} ${y} ${knee+w} ${y-14} L${hip+w} ${h}Z`;
}
