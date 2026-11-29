"""Build the first background idle from the same editable lake SVG as the gallery."""
from math import atan2, cos, exp, pi, sin, tau
import xml.etree.ElementTree as ET
import numpy as np

import author
from author import rive


def bend(x,y,t,lag):
    # A gust reaches the upper leaves later. Below the cattail head the
    # deflection saturates, keeping the head together as it follows the stalk.
    h=max(0,min(1,(454-y)/115))
    u=t-lag-.70*h
    dx=h**1.7*(10*sin(u)+4*sin(2*u-.5))
    return dx, h*dx*.045


def event(anim,target,start,duration,tracks):
    # Animal motion is sampled only during the visit. Opacity is zero at its
    # ends so the animal can reset offscreen between visits.
    frames=range(0,duration+1,2)
    for prop,fn in tracks.items():
        samples=[(start+f,fn(f/duration)) for f in frames]
        samples=[(0,samples[0][1]),*samples,(rive.DURATION,samples[-1][1])]
        rive.keys(anim,target,prop,author.reduced(samples,.004))


def wildlife(anim,layers):
    fish=layers['fish']
    # Ballistic flight. The long axis follows velocity at emergence and entry.
    event(anim,fish,108,68,{
        'x':lambda p:278+85*p,'y':lambda p:425-49*4*p*(1-p),
        'rotation':lambda p:atan2(-196*(1-2*p),85),
        'opacity':lambda p:min(1,14*p,14*(1-p))})
    tail=fish.find("Shape[@name='tail']")
    event(anim,tail,108,68,{'scaleY':lambda p:.78+.22*cos(tau*3*p)})
    for name,x,start,duration in [('entry-ring',278,104,70),('landing-ring',363,171,110)]:
        ring=layers[name]
        ring.set('x',str(x));ring.set('y','425')
        event(anim,ring,start,duration,{
            'scaleX':lambda p:.35+1.4*p,'scaleY':lambda p:.55+.6*p,
            'opacity':lambda p:min(1,8*p)*(1-p)**1.4})
    bird=layers['bird']
    event(anim,bird,432,254,{
        'x':lambda p:-22+647*p,'y':lambda p:164-55*sin(pi*p)+9*sin(tau*2*p),
        'rotation':lambda p:atan2(-55*pi*cos(pi*p)+18*pi*2*cos(tau*2*p),647),
        'opacity':lambda p:min(1,20*p,20*(1-p))})
    wing=bird.find("Shape[@name='flight-wing']")
    # Brief glides between clusters of wingbeats.
    event(anim,wing,432,254,{'scaleY':lambda p:.56+(.42+.42*cos(tau*2*p))*sin(tau*14*p)})


def floating_leaves(anim, layers):
    for name, phase, arrival in [('water-lily', 0, 3.55), ('frog-pad', 1.3, 4.35)]:
        leaf = layers[name]
        x, y = float(leaf.get('x')), float(leaf.get('y'))
        # The shock from the fish reaches the flower first, then the near pad.
        def swell(t):
            elapsed = t / tau * 16 - arrival
            return 0 if elapsed < 0 else exp(-2.5 * elapsed) * sin(7.2 * elapsed)

        author.cycle(anim, leaf, 'x', lambda t: x + 2.8 * sin(2*t + phase), 80)
        author.cycle(anim, leaf, 'y', lambda t: y + 1.1 * sin(4*t + phase) + 2.7 * swell(t), 240)
        author.cycle(anim, leaf, 'rotation', lambda t: .036 * sin(4*t + phase - .8) + .08 * swell(t), 240)


def frog_motion(anim, pad):
    frog = pad.find("Node[@name='frog']")
    throat = frog.find("Shape[@name='frog-throat']")
    # Expand the loose skin down and forward. Its upper seam stays on the jaw.
    def inflate(x, y, t):
        seconds = t / tau * 16
        pressure = 0
        for onset, duration in [(0.9, .94), (2, .73), (11.55, 1.1), (12.88, .85)]:
            u = (seconds - onset) / duration
            if 0 < u < 1:
                pressure = sin(pi * u) ** 1.45
        free_skin = author.clamp((y + 10) / 6)
        return -4.8 * free_skin * pressure, 6.1 * free_skin * pressure
    author.deform(anim, throat, inflate, 320, position_tol=.10)

    eye = frog.find("Node[@name='frog-eye']")
    # Close quickly, reopen more slowly. Keep the lower eyelid in place.
    blink = [(0, 1)]
    for onset in (35, 283, 655, 890):
        blink.extend([(onset, 1), (onset + 4, .13), (onset + 7, .13), (onset + 15, 1)])
    blink.append((rive.DURATION, 1))
    rive.keys(anim, eye, 'scaleY', blink)
    rive.keys(anim, eye, 'y', [(frame, -17 * (1 - opening)) for frame, opening in blink])


def build(terrain_only=False):
    svg=ET.parse(author.SOURCE/'backgrounds/01-lake.svg').getroot()
    layers={n.get('id'):author.translated_layer(n, svg)
            for n in svg if n.tag.endswith('}g')}
    author.FRAMES=rive.DURATION=960
    rive.STAGES=['Breeze']
    def animate(anim,_):
        wildlife(anim,layers)
        floating_leaves(anim, layers)
        frog_motion(anim, layers['frog-pad'])
        for j,reed in enumerate(reversed(list(layers['reeds']))):
            author.deform(anim,reed,lambda x,y,t:bend(x,y,2*t,.16*j),96,
                          position_tol=.16,angle_tol=.009)
        for j,glint in enumerate(reversed(layers['ripples'].findall('Shape'))):
            points=list(glint.iter('CubicDetachedVertex'))
            xs=[float(v.get('x')) for v in points]
            cx=(min(xs)+max(xs))/2
            def wave(x,y,t):
                u=4*t+j*1.46
                return (8*sin(u)+.27*(x-cx)*cos(u),1.6*sin(u+(x-cx)/38))
            author.deform(anim,glint,wave,96,position_tol=.18)
            author.cycle(anim,glint,'opacity',lambda t:.20+.64*(.5+.5*cos(4*t+j*1.46)),96)
    board = 'LakeTerrain' if terrain_only else 'Lake'
    if terrain_only:
        del layers['sky']
    rive.project(board.lower(), board, 600, 1297.07, list(layers.values()), animate)


if __name__=='__main__':
    build()
    build(terrain_only=True)
