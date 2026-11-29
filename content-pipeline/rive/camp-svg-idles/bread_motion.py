"""Dough pockets expand against the stone and vent through a loose crust edge."""
from math import exp, sin, tau


def ease(a,b,p):
    u=max(0,min(1,(p-a)/(b-a)))
    return u*u*(3-2*u)


def puff(p):
    return ease(.04,.52,p)*(1-ease(.55,.83,p))


def edge_lift(t):
    p=t/tau
    return ease(.09,.50,p)*(1-ease(.53,.81,p))


def skin(stage,x,y,t):
    if stage==2:
        lift=edge_lift(t)*exp(-((x-417)/48)**2-((y-233)/50)**2)
        return -3.3*lift,-13*lift
    dy=0
    for cx,cy,phase in ((240,219,.04),(335,251,.49)):
        dy-=9*puff((t/tau+phase)%1)*exp(-((x-cx)/32)**2-((y-cy)/25)**2)
    return 0,dy


def is_crust(fill):
    # The warm trace contains crumb, crust, and char. The neutral fills belong
    # to the slate and its contact shadow and must stay behind the moving bread.
    r,g,b=bytes.fromhex(fill[1:])
    return r-g>=10 and r-b>=24


def effects(rive,stage):
    if stage==0:
        return [rive.path('Ember crack','M340 369 L349 374 L357 371 L353 377 L347 378 Z','CF7840',0)]
    if stage==2:
        return [rive.path('Escaping steam','M0 0 C7 -3 11 -8 8 -15 C5 -22 7 -26 12 -32 Q7 -24 11 -18 C17 -9 10 -2 0 0 Z','C1B49C',0)]
    pockets=[]
    for j,(x,y) in enumerate(((240,222),(335,254))):
        # A low dome has a lit crown and a crease on the side facing the slate.
        dome=rive.path('Dough pocket','M-13 0 C-10 -2 -7 -11 0 -12 C7 -13 12 -7 14 -2 Q7 2 -3 2 Q-10 2 -13 0 Z','F6E6C6',0)
        rim=rive.path('Pocket crease','M-10 1 Q4 3 13 -3 Q8 4 -2 4 Q-8 4 -10 1 Z','D7B77F',0)
        pockets.append(rive.group(f'Pocket {j+1}',[dome,rim],x=x,y=y))
    return pockets


def animate(anim,target,name,cycle):
    if name=='Ember crack':
        cycle(anim,target,'opacity',lambda t:.24+.39*(.5+.5*sin(2*t))**2)
    elif name.startswith('Pocket '):
        phase=.04 if name=='Pocket 1' else .49
        swell=lambda t:puff((t/tau+phase)%1)
        for prop,fn in [('scaleY',lambda a:.08+1.05*a),('scaleX',lambda a:.45+.65*a),('opacity',lambda a:.88*a)]:
            cycle(anim,target,prop,lambda t:fn(swell(t)),48)
    elif name=='Escaping steam':
        age=lambda t:ease(.48,.92,t/tau)
        cycle(anim,target,'opacity',lambda t:.64*sin(age(t)*tau/2)**1.3,48)
        cycle(anim,target,'x',lambda t:421+14*age(t),48)
        cycle(anim,target,'y',lambda t:242-43*age(t),48)
        cycle(anim,target,'scaleX',lambda t:.4+.9*age(t),48)
        cycle(anim,target,'scaleY',lambda t:.38+.80*age(t),48)
