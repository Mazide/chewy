"""Juice collects on the underside of the corn and falls onto the hot coals."""
from math import cos, pi, sin, tau

X, Y = 307, 264
FALL = 118


def ease(a,b,x):
    p=max(0,min(1,(x-a)/(b-a)))
    return p*p*(3-2*p)


def build(rive,stage):
    bead=rive.path('Vegetable juice',
                   'M0 0 C-1 3 -5 6 -5 9 C-5 15 5 15 5 9 C5 6 1 3 0 0 Z',
                   'E5A43F',1,'925A2C')
    shine=rive.path('Juice highlight','M-2 6 Q-4 10 -2 11 Q0 11 0 8 Z','FFDE7C',0)
    drop=rive.group('Juice drop',[bead,shine],x=X,y=Y)
    if stage==1:
        return [drop]
    hiss=rive.path('Steam from coals',
                   'M0 0 C3 -8 -7 -12 -5 -19 Q-4 -24 0 -27 C-5 -18 0 -15 3 -10 Q6 -4 0 0 Z',
                   'AAA494',0)
    hiss.set('x',str(X))
    hiss.set('y',str(Y+FALL))
    return [drop,hiss]


def animate(anim,obj,stage,cycle):
    def track(prop,fn):
        cycle(anim,obj,prop,lambda t:fn(t/tau),108)
    if obj.get('name')=='Steam from coals':
        age=lambda p:ease(.67,.92,p)
        track('opacity',lambda p:.66*sin(pi*age(p))**1.5)
        track('y',lambda p:Y+FALL-38*age(p))
        track('x',lambda p:X+9*age(p)**2)
        track('scaleX',lambda p:.50+.85*age(p))
        track('scaleY',lambda p:.42+.85*age(p))
        return
    if stage==1:
        swell=lambda p:.45+.16*(1-cos(tau*p))
        track('scaleX',swell)
        track('scaleY',lambda p:.45*swell(p))
        return
    # Surface tension holds the drop until its neck thins; gravity takes over.
    growth=lambda p:ease(.09,.53,p)
    fall=lambda p:min(1,max(0,(p-.52)/.16))**2
    track('opacity',lambda p:ease(.08,.13,p)*(1-ease(.66,.68,p)))
    track('y',lambda p:Y+FALL*fall(p))
    track('scaleX',lambda p:.18+.80*growth(p)-.23*ease(.48,.55,p))
    track('scaleY',lambda p:.10+.77*growth(p)+.27*ease(.48,.55,p))
