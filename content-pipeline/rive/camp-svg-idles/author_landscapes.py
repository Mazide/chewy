"""Author the mountain, desert, beach and conifer detail layers as editable Rive art."""
import argparse
from math import cos, pi, sin, tau
import xml.etree.ElementTree as ET

import author
from author import rive

SECONDS = 16
FPS = 60


def smooth(value):
    u = author.clamp(value)
    return u*u*(3 - 2*u)


def window(s, start, end, attack, release):
    return smooth((s-start)/attack) * smooth((end-s)/release)


def channel(anim, node, prop, sample, *, step=3):
    """Sample in seconds. Constant tracks restore the idle values on weather changes."""
    values = []
    for frame in range(0, rive.DURATION + 1, step):
        value = sample(frame/FPS)
        values.append((frame, value))
    tolerance = .09 if prop in ('x', 'y') else .004
    reduced = author.reduced(values, tolerance)
    if len(reduced) == 2 and abs(reduced[0][1] - reduced[1][1]) < 1e-8:
        reduced = reduced[:1]
    rive.keys(anim, node, prop, reduced)


def named(node, name):
    return next(child for child in node if child.get('name') == name)


def alpine(anim, layers, rainy):
    for key, lag, reach in [('high-mist',0,16), ('low-mist',1.2,24)]:
        mist = layers[key]
        author.deform(anim, mist, lambda x,y,t:
                      (reach*sin(t+lag+x/190), (2.2 if rainy else 1.3)*sin(2*t+x/45+lag)),
                      96, position_tol=.20)
        channel(anim, mist, 'opacity', lambda s: (.64 if rainy else .34) + .15*cos(tau*s/SECONDS+lag))


def desert(anim, layers, rainy):
    weed, shadow, dust = (layers[n] for n in ('tumbleweed','weed-shadow','sand-drift'))
    def distance(s):
        return (.31*smooth((s-.3)/4) + .44*smooth((s-4.9)/4.6) + .25*smooth((s-10.1)/5.3))
    def center_x(s):
        if rainy:
            return 462 + 1.2*sin(2*tau*s/SECONDS)
        return (148 + 674*distance(s)) % 674 - 37
    def ground(s):
        return 474 + 2.3*sin((center_x(s)-111)/63)
    def lift(s):
        if rainy:
            return 0
        height = 0
        for start, duration, amplitude in [(2.1,.75,8), (6.7,.78,13), (7.7,.56,6), (12.9,.72,8)]:
            u = author.clamp((s-start)/duration)
            height += amplitude*4*u*(1-u)
        return height + 1.5*abs(sin(12*tau*distance(s)))
    def visible(s):
        x = center_x(s)
        return smooth((x+20)/48)*smooth((622-x)/50)
    channel(anim, weed, 'x', center_x, step=2)
    channel(anim, weed, 'y', lambda s: ground(s)-18-lift(s))
    # One full crossing spans six turns. Rotation stops whenever the gust stalls.
    channel(anim, weed, 'rotation', lambda s: .055*sin(tau*s/SECONDS*3) if rainy else 6*tau*distance(s))
    channel(anim, weed, 'opacity', visible, step=2)
    channel(anim, shadow, 'x', center_x, step=2)
    channel(anim, shadow, 'y', ground)
    channel(anim, shadow, 'scaleX', lambda s: 1-lift(s)*.019)
    channel(anim, shadow, 'opacity', lambda s: visible(s)*(.66-.026*lift(s)), step=2)
    channel(anim, dust, 'x', lambda s: center_x(s)-21-1.3*lift(s), step=2)
    channel(anim, dust, 'y', lambda s: ground(s)-1-.15*lift(s))
    channel(anim, dust, 'opacity', lambda s: 0 if rainy else visible(s) *
            (window(s,1.2,4,.5,.8)+window(s,5.7,9,.5,.65)+window(s,11.8,14.8,.75,.7)), step=2)
    author.deform(anim, layers['saltbush'], lambda x,y,t:
                  (author.clamp((474-y)/22)**2*(2 if rainy else 4)*sin(3*t-x/57),0),
                  96, position_tol=.14)


def beach(anim, layers, rainy):
    def surf(s):
        p = (s / (SECONDS/2)) % 1
        return window(p,.10,.86,.28,.47)
    def water(x,y,t):
        s = SECONDS*t/tau
        taper = smooth((x-159)/94)*smooth((558-x)/69)
        # Pin the rear of the shallow sheet in the sea and move the foam lip.
        sea_edge = max(430, 449 - .066*(x-170))
        depth = smooth((y-sea_edge+4)/10)
        reach = (22 if rainy else 16)*surf(s-(x-410)/1400)
        return taper*2.5*sin(2*t+x/60), taper*depth*(reach-2.5)
    author.deform(anim,layers['beach-wash'],water,144,position_tol=.16)
    author.deform(anim,layers['lagoon-ripple'],
                  lambda x,y,t:(12*sin(2*t+x/83),3*sin(2*t+x/68)),96,position_tol=.15)

    crab = layers['hermit']
    parts, shell = named(crab,'walking-parts'), named(crab,'spiral-shell')
    def excursion(s):
        p = (s/8) % 1
        return smooth(p/.19) - smooth((p-.69)/.24)
    def hidden(s):
        return window((s/8)%1,.17,.79,.16,.14) if rainy else window((s/8)%1,.23,.68,.14,.10)
    def gait(s):
        p = (s/8) % 1
        return window(p,0,.21,.02,.04) + window(p,.67,.96,.05,.06)
    channel(anim, crab, 'x', lambda s: 406+35*excursion(s))
    channel(anim, crab, 'y', lambda s: 462-7*excursion(s))
    channel(anim, shell,'y',lambda s: .7*gait(s)*sin(tau*3*s) + hidden(s))
    channel(anim, shell,'rotation',lambda s: .045*gait(s)*sin(tau*1.5*s) - .06*hidden(s))
    channel(anim, parts,'x',lambda s: -14*hidden(s))
    channel(anim, parts,'y',lambda s: -4*hidden(s))
    channel(anim, parts,'scaleX',lambda s: 1-.62*hidden(s))
    channel(anim, parts,'opacity',lambda s: 1-smooth((hidden(s)-.65)/.35))
    for name, side in [('front-legs',1),('rear-legs',-1)]:
        # Each foot plants while the opposite pair lifts and reaches forward.
        def step(x,y,t):
            s = SECONDS*t/tau
            stride = side*sin(tau*2*s)
            weight = smooth((y+5)/8)*gait(s)
            direction = 1 if (s/8)%1 < .5 else -1
            return 3.6*stride*weight*direction, -2.5*max(0,side*cos(tau*2*s))*weight
        author.deform(anim,named(parts,name),step,320,position_tol=.12)


def conifers(anim, layers, rainy):
    def branch(x,t):
        flexibility = smooth((x-114)/59)
        return flexibility*((6 if rainy else 4)*sin(2*t)+2*sin(5*t-.4))
    author.deform(anim,layers['spruce-twig'],lambda x,y,t:(.56*branch(x,t),branch(x,t)),112,position_tol=.12)
    cone = layers['cone']
    def hinge(s):
        return branch(153,tau*s/SECONDS)
    def swing(s):
        t=tau*s/SECONDS
        return (.21 if rainy else .14)*sin(2*t-.5) + .075*sin(5*t-.9)
    channel(anim,cone,'x',lambda s:153+.56*hinge(s))
    channel(anim,cone,'y',lambda s:303+hinge(s))
    channel(anim,cone,'rotation',swing)

    bird = layers['woodpecker']
    head = named(bird,'drumming-head')
    starts = (1.1, 7.6) if rainy else (1.1, 6.15, 11.45)
    def peck(s):
        pulse = 0
        for start in starts:
            for n in range(5 if rainy else 7):
                dt = s-start-.19*n
                pulse = max(pulse, window(dt,0,.17,.10,.055))
        return pulse
    channel(anim,head,'x',lambda s:-7.6+7.8*peck(s),step=1)
    channel(anim,head,'y',lambda s:-.6+1.25*peck(s),step=1)
    channel(anim,head,'rotation',lambda s:-.065+.10*peck(s),step=1)
    author.deform(anim,named(bird,'braced-body'),
                  lambda x,y,t:(1.6*peck(SECONDS*t/tau)*smooth((6-y)/20),0),
                  480,position_tol=.14)
    chip = layers['bark-chip']
    def chip_age(s):
        return min(1, min((s-start-.48)%SECONDS for start in starts)/.62)
    channel(anim,chip,'x',lambda s:565-19*chip_age(s))
    channel(anim,chip,'y',lambda s:355-7*sin(pi*chip_age(s))+24*chip_age(s)**2)
    channel(anim,chip,'rotation',lambda s:3.4*chip_age(s))
    channel(anim,chip,'opacity',lambda s:window(chip_age(s),0,1,.10,.24))
    drop = layers['cone-drop']
    def drip(s):
        return (s % 4)/4
    def fall(s):
        return smooth((drip(s)-.50)/.32)
    channel(anim,drop,'x',lambda s:153+.56*hinge(s)-35*sin(swing(s)))
    channel(anim,drop,'y',lambda s:303+hinge(s)+35*cos(swing(s))+66*fall(s))
    channel(anim,drop,'scaleY',lambda s:.55+1.15*fall(s))
    channel(anim,drop,'opacity',lambda s:window(drip(s),.23,.84,.22,.09) if rainy else 0)


SCENES = {
    'alpine': ('05-alpine', 'AlpineDetails', ['Thermal','LowCloud'], alpine),
    'desert': ('06-desert', 'DesertDetails', ['Gust','WetSand'], desert),
    'beach': ('07-beach', 'BeachDetails', ['Lagoon','HighWash'], beach),
    'conifers': ('08-conifers', 'ConifersDetails', ['Drumming','Rainfall'], conifers),
}


def build(scene):
    stem, board, poses, motion = SCENES[scene]
    svg = ET.parse(author.SOURCE / 'backgrounds/details' / (stem+'.svg')).getroot()
    layers = {node.get('id'):author.translated_layer(node,svg)
              for node in svg if node.tag.endswith('}g')}
    author.FRAMES = rive.DURATION = SECONDS*FPS
    rive.STAGES = poses
    def animate(anim, stage):
        motion(anim,layers,stage == 1)
    rive.project(board.lower(),board,600,1297.07,list(layers.values()),animate)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('scene', choices=SCENES)
    build(parser.parse_args().scene)
