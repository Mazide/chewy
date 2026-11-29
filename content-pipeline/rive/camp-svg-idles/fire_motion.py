"""Campfire combustion: overlapping rooted sheets and a tip shed by a rising sheet."""
from dataclasses import dataclass
from math import cos, exp, pi, sin, tau


@dataclass(frozen=True)
class Sheet:
    x: float
    y: float
    width: float
    height: float
    cycles: int
    offset: float
    lean: float
    sustained: float = 0


def sheets(stage):
    if stage == 1:
        return (Sheet(167,173,8,33,4,.09,-.13),
                Sheet(171,169,12,45,3,.52,.13,.52))
    return (Sheet(145,194,18,77,3,.07,-.17),
            Sheet(169,176,19,85,4,.54,.18),
            Sheet(154,186,27,113,3,.26,.05,.58),
            Sheet(161,181,18,99,3,.76,-.09))


def flame_shape(rive, name, spec, hot):
    # Curved tapered strip; its two edges travel with different phase below.
    x,y=spec.x,spec.y
    w,h=spec.width,spec.height
    def pt(u,v):
        return f'{x+u*w:.3f} {y-v*h:.3f}'
    d=(f'M{pt(-.70,.03)} C{pt(-1.30,.22)} {pt(-.89,.37)} {pt(-.46,.54)} '
       f'C{pt(-.02,.72)} {pt(-.22,.88)} {pt(-.12,1)} '
       f'C{pt(.13,.90)} {pt(.60,.76)} {pt(.49,.61)} '
       f'C{pt(.39,.48)} {pt(1.18,.34)} {pt(.91,.18)} '
       f'Q{pt(.66,.04)} {pt(.16,0)} Q{pt(-.27,-.05)} {pt(-.70,.03)} Z')
    return rive.path(name,d,'FFD05B' if hot else 'F57D25',0)


def build(rive,stage):
    small=stage==1
    # Draw the return edge explicitly so the flame keeps its full base when
    # placed on a different arrangement of logs.
    bed=rive.path('Burning edge',
        ('M158 166 Q157 161 158 158 Q162 164 165 162 Q170 151 176 151 '
         'Q175 157 180 156 C184 163 182 171 178 173 '
         'C175 176 172 174 169 176 C163 181 157 176 158 166 Z'
         if small else
         'M129 193 Q129 176 140 164 Q144 169 145 172 Q155 148 163 143 '
         'Q165 153 168 156 Q178 142 184 143 C189 154 188 163 187 172 '
         'C187 180 190 185 184 191 C178 198 170 193 165 198 '
         'C159 205 152 201 148 205 C140 212 127 208 129 193 Z'),
        'EF7023',0)
    kernel=rive.path('Hot seam',
        ('M162 169 Q163 163 166 162 Q167 168 170 164 L175 158 '
         'Q181 167 175 171 Q171 171 168 174 Q162 177 162 169 Z'
         if small else
         'M134 192 Q135 182 144 174 Q144 183 149 181 Q156 164 163 159 '
         'Q164 169 167 167 L178 154 C185 170 180 183 175 187 '
         'C171 191 167 188 163 193 C157 200 151 195 147 200 '
         'C140 205 133 201 134 192 Z'),'FFBC45',0)
    outer=[]; inner=[]
    for i,s in enumerate(sheets(stage)):
        outer.append(flame_shape(rive,f'Rising sheet {i+1}',s,False))
        inner.append(flame_shape(rive,f'Hot ribbon {i+1}',s,True))
    layers=[bed,*outer,kernel,*inner]
    if not small:
        layers.append(rive.path('Released tip',
            'M0 0 C-4 -3 -4 -8 -1 -13 Q2 -17 1 -21 C6 -15 7 -9 4 -5 Q3 -2 0 0 Z','FFA33B',0))
    return rive.group('flame',layers)


def smooth(a,b,x):
    v=max(0,min(1,(x-a)/(b-a)))
    return v*v*(3-2*v)


def envelope(p):
    # Fast ignition, a period of stretching, then a neck that burns through.
    return smooth(.00,.38,p)*(1-smooth(.60,1,p))


def flow(s,hot,x,y,t):
    p=(s.cycles*t/tau+s.offset-(.07 if hot else 0))%1
    h=max(0,min(1.10,(s.y-y)/s.height))
    u=(x-s.x)/s.width
    pulse=envelope(p)
    alive=s.sustained+(1-s.sustained)*pulse
    length=(.65+.35*alive)*(.58 if hot else 1)
    # Keep a broad foot at the fuel while the crest narrows and curls.
    crest=smooth(.12,.80,h)
    width_loss=(.10+.30*crest)*(1-s.sustained)*(1-sin(pi*p)**2)
    width=(1-width_loss)*(.62 if hot else 1)
    # A travelling constriction moves up each side, then the spent sheet folds inward.
    neck=1-.40*crest*pulse*exp(-((h-(1.60*p-.22))/.17)**2)
    wave=sin(tau*(p+.3*pulse-.88*h))+ .34*sin(tau*(2*p-1.3*h))
    bend=s.height*alive*(s.lean*h*h + .11*h*wave)
    tip_roll=s.width*.63*alive*smooth(.65,1,h)*sin(tau*p+2*s.lean)
    px=s.x+u*s.width*width*neck+bend+tip_roll
    py=s.y-h*s.height*length+u*s.width*width*(-.55)*(1-h)**2
    return px-x,py-y


def animate_sheets(anim,by_name,specs,deform):
    for j,s in enumerate(specs):
        for prefix,hot in [('Rising sheet',False),('Hot ribbon',True)]:
            shape=by_name[f'{prefix} {j+1}']
            deform(anim,shape,lambda x,y,t:flow(s,hot,x,y,t),54,position_tol=.8,angle_tol=.045)


def animate(rive,anim,group,stage,deform,cycle):
    by_name={n.get('name'):n for n in group.findall('Shape')}
    animate_sheets(anim,by_name,sheets(stage),deform)
    for name in ('Burning edge','Hot seam'):
        shape=by_name[name]
        root=175 if stage==1 else 208
        def roll(x,y,t):
            h=max(0,min(1,(root-y)/(24 if stage==1 else 64)))
            a=3*t+.14*x-2*h
            return 3*h*sin(a),-5*h*cos(a)
        deform(anim,shape,roll,36)
    if stage==2:
        tip=by_name['Released tip']
        s=sheets(stage)[2]
        # Once per master loop a crest pinches off, retains its upward speed
        # and shrinks away. Launch uses the same sampled crest as its parent.
        launch=(1+.55-s.offset)/s.cycles
        lx,ly=s.x-.12*s.width,s.y-s.height
        ox,oy=flow(s,False,lx,ly,launch*tau)
        def age(t): return (t/tau-launch)%1
        def progress(t): return min(age(t)/.16,1)
        cycle(anim,tip,'opacity',lambda t:smooth(0,.025,age(t))*(1-smooth(.09,.16,age(t))),96)
        cycle(anim,tip,'x',lambda t:lx+ox+11*sin(pi*progress(t))*.75,96)
        cycle(anim,tip,'y',lambda t:ly+oy+4-12*progress(t),96)
        for axis,peak in [('scaleX',.74),('scaleY',.59)]:
            cycle(anim,tip,axis,lambda t:.03+peak*sin(pi*progress(t))**.80,96)
