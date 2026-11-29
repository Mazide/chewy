"""Hand-posed oil-wick flames. Coordinates are relative to the burner lip."""
from math import atan2, remainder, tau

# Tip lean, tip height, belly lean, half-width, shoulder height, glass illumination.
# Unevenly spaced beats give the draught an attack, a hesitation and a recovery.
LOW = [
 (0,   -1,29, 0, 7, 9,.64), (.14, -5,34,-1,6,12,.79),
 (.23,-10,26,-3, 8, 7,.55), (.31, -3,21,-2,9, 6,.41),
 (.45,  5,33, 2, 6,11,.75), (.53,  8,30, 1,6, 9,.68),
 (.69,  1,38, 1, 5,13,.90), (.80, -4,27,-1,8, 7,.54),
 (.91,  3,25, 1, 8, 8,.51),
]
BRIGHT = [
 (0,   1,49, 0,13,21,.79), (.10,  6,54, 1,12,26,.89),
 (.20, 11,45, 4,14,19,.69), (.28,  6,39, 3,15,14,.57),
 (.39, -2,52, 0,12,28,.87), (.51,-10,56,-3,11,30,.96),
 (.59,-13,46,-4,14,18,.72), (.70, -4,43,-1,15,17,.66),
 (.82,  5,55, 1,12,26,.91), (.92,  2,47, 0,13,20,.76),
]


def pose(stage,phase):
    keys=LOW if stage==1 else BRIGHT
    t=phase%1
    i=next((j-1 for j,k in enumerate(keys) if k[0]>t),len(keys)-1)
    a,b,c,d=(keys[(i+j)%len(keys)] for j in (-1,0,1,2))
    u=(t-b[0])/((c[0]-b[0])%1)
    return tuple(.5*(2*y+(-x+z)*u+(2*x-5*y+4*z-w)*u*u+
                        (-x+3*y-3*z+w)*u*u*u) for x,y,z,w in zip(a[1:],b[1:],c[1:],d[1:]))


def contour(stage,phase,inner):
    # The hot inner zone responds less to air than the tapered outer tip.
    tip,h,shift,w,shoulder,_=pose(stage,phase-(.026 if inner else 0))
    if inner:
        tip*=.44;h*=.59;shift*=.52;w*=.57;shoulder*=.47
    def pt(x,y):return complex(150+x,201-y)
    root=pt(-2,0);left=pt(shift-w,.32*h);neck=pt(.56*tip-.25*w,.67*h)
    crest=pt(tip,h);fold=pt(.45*tip+.49*w,.48*h)
    shoulder_tip=pt(.72*w+shift,shoulder);right=pt(shift+w,.24*h)
    return [
        (root,pt(-.63*w,1),pt(shift-1.07*w,.20*h),left),
        (left,pt(shift-w,.49*h),pt(.48*tip-.61*w,.55*h),neck),
        (neck,pt(.71*tip+.04*w,.79*h),pt(tip+.10*w,.93*h),crest),
        (crest,pt(tip+.63*w,.86*h),pt(.56*tip+.72*w,.63*h),fold),
        (fold,pt(.50*tip+.44*w,.40*h),pt(.72*w+shift,shoulder-2.2),shoulder_tip),
        (shoulder_tip,pt(shift+1.02*w,shoulder-2),pt(shift+1.11*w,.32*h),right),
        (right,pt(shift+.88*w,.11*h),pt(4,0),root),
    ]


def build(rive,stage):
    shapes=[]
    for inner in (False,True):
        cs=contour(stage,0,inner)
        def xy(p):return f'{p.real:.4f} {p.imag:.4f}'
        d='M'+xy(cs[0][0])+' '+ ' '.join('C'+' '.join(xy(p) for p in c[1:]) for c in cs)+' Z'
        colors=('F88C27','FFD061') if stage==1 else ('FFCD50','FFF3C4')
        shapes.append(rive.path('Luminous core' if inner else 'Wick flame',d,colors[inner],0))
    return rive.group('flame',shapes)


def animate(rive,anim,group,stage,frames,reduced):
    samples=range(0,frames+1,3)
    for inner,shape in enumerate(reversed(group.findall('Shape'))):
        poses=[contour(stage,(f%frames)/frames,inner) for f in samples]
        for i,vertex in enumerate(shape.iter('CubicDetachedVertex')):
            tracks={}
            for f,cs in zip(samples,poses):
                p=cs[i][0]
                values={'x':p.real,'y':p.imag}
                for side,tangent in [('in',cs[i-1][2]-p),('out',cs[i][1]-p)]:
                    prop=side+'Rotation'
                    previous=tracks.get(prop,[(0,float(vertex.get(prop)))])[-1][1]
                    values[prop]=previous+remainder(atan2(tangent.imag,tangent.real)-previous,tau)
                    values[side+'Distance']=abs(tangent)
                for k,v in values.items():tracks.setdefault(k,[]).append((f,v))
            for prop,keys in tracks.items():
                tolerance=.016 if prop.endswith('Rotation') else .16
                if max(v for _,v in keys)-min(v for _,v in keys)>tolerance:
                    rive.keys(anim,vertex,prop,reduced(keys,tolerance))
