"""Animate the water sheet, breaking crest and spray on the rocky coast."""
from math import cos, sin, tau
import xml.etree.ElementTree as ET

import author
from author import rive

SHORE = [(65, 447), (160, 448), (205, 448), (273, 453), (350, 452),
         (442, 453), (505, 448), (552, 444)]


def smooth(value):
    u = author.clamp(value)
    return u*u*(3 - 2*u)


def shoreline(x):
    for (ax, ay), (bx, by) in zip(SHORE, SHORE[1:]):
        if x <= bx:
            return ay + (by - ay)*author.clamp((x - ax)/(bx - ax))
    return SHORE[-1][1]


def surf_clock(phase, rainy):
    return (4 if rainy else 3)*phase/tau


def swash_field(x, y, phase, rainy, wet_sand=False):
    # The crest reaches the left side first. Pin both ends where the shore
    # disappears into grass, and the offshore edge where flat water begins.
    taper = smooth((x - 66)/58) * smooth((550 - x)/56)
    depth = smooth((y - shoreline(x) + 7)/13)
    timing = surf_clock(phase, rainy) - .17*(x - 70)/480 + .024*sin(x/61)
    if wet_sand:
        timing -= .13
    p = timing % 1
    surge = smooth((p - .17)/.33) * (1 - smooth((p - .50)/.49))
    strength = (18 if rainy else 13)*(1 + .13*cos(phase + x/160))
    height = strength*surge - 3.8
    if wet_sand:
        return 0, taper*depth*(height*.42 + (2 if rainy else 0))
    sweep = 2.7*surge + 1.3*sin(tau*p + x/51)
    return taper*depth*sweep, taper*depth*height


def animate_shore(anim, layers, rainy):
    author.deform(anim, layers['swash'],
                  lambda x,y,t: swash_field(x,y,t,rainy), 168, position_tol=.20)
    author.deform(anim, layers['wet-sand'],
                  lambda x,y,t: swash_field(x,y,t,rainy,wet_sand=True), 144, position_tol=.23)
    fringe = layers['swash'].find("Node[@name='foam-fringe']")
    lace = layers['swash'].find("Node[@name='foam-lace']")
    # The advancing edge whitens first. Broken strands persist in the backwash.
    author.cycle(anim, fringe, 'opacity', lambda t: .62 + .38*(.5-.5*cos(tau*(surf_clock(t,rainy)-.06))), 120)
    author.cycle(anim, lace, 'opacity', lambda t: .22 + .71*(.5-.5*cos(tau*(surf_clock(t,rainy)-.24))), 120)


def animate_headland(anim, layers, rainy):
    def phase_at_rock(t):
        return surf_clock(t, rainy) % 1

    def impact(t):
        p = phase_at_rock(t)
        return smooth((p-.19)/.15)*(1-smooth((p-.34)/.26))

    crest = layers['incoming-crest']
    # The ridge runs into the rock and disappears in the breaking foam.
    author.cycle(anim, crest, 'x', lambda t: 318 + 46*smooth(((phase_at_rock(t)+.52)%1)/.82), 216)
    author.cycle(anim, crest, 'opacity', lambda t: smooth(((phase_at_rock(t)+.52)%1)/.18) *
                 (1-smooth((((phase_at_rock(t)+.52)%1)-.70)/.15)), 216)

    splash = layers['rock-splash']
    def jet(x, y, t):
        height = max(0, -y)
        front = impact(t)
        # The impinging water fans sideways; the taller prongs accelerate
        # upward and break free while the foot stays against the rock.
        lift = .16 + front*(1.12 if rainy else .82)
        return front*.20*x*min(1,height/8), height*(1-lift)
    author.deform(anim, splash, jet, 192, position_tol=.15)
    author.cycle(anim, splash, 'opacity', lambda t: .56 + .44*impact(t), 156)

    specs = [('spray-left', .30, -14, 12), ('spray-high', .315, 6, 22), ('spray-right', .35, 17, 14)]
    for name, launch, travel, height in specs:
        drop = layers[name]
        ox, oy = float(drop.get('x')), float(drop.get('y'))
        def age(t):
            return author.clamp((phase_at_rock(t) - launch)/.20)
        author.cycle(anim, drop, 'x', lambda t: ox + travel*age(t), 192)
        author.cycle(anim, drop, 'y', lambda t: oy - (height*(1.24 if rainy else 1))*4*age(t)*(1-age(t)), 192)
        author.cycle(anim, drop, 'opacity', lambda t: smooth(age(t)/.15)*(1-smooth((age(t)-.64)/.36)), 192)


def build():
    svg = ET.parse(author.SOURCE / 'backgrounds/details/04-coast.svg').getroot()
    layers = {node.get('id'): author.translated_layer(node, svg)
              for node in svg if node.tag.endswith('}g')}
    author.FRAMES = rive.DURATION = 16*60
    rive.STAGES = ['Surf', 'Squall']
    def animate(anim, stage):
        animate_shore(anim, layers, stage == 1)
        animate_headland(anim, layers, stage == 1)
    rive.project('coastdetails', 'CoastDetails', 600, 1297.07, list(layers.values()), animate)


if __name__ == '__main__':
    build()
