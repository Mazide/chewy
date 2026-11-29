"""Author the golden grove's transparent Rive layer from its editable SVG."""
from math import atan2, cos, pi, remainder, sin, tau
import xml.etree.ElementTree as ET

import author
from author import rive

SECONDS = 16
FPS = 60
RELEASE = 1.35
# Time and cubic controls for each successive glide, bounce, and skid.
GLIDES = [
    (2.3, (175, 189), (220, 207), (229, 230)),
    (3.6, (241, 260), (191, 270), (209, 294)),
    (4.8, (226, 317), (278, 309), (302, 340)),
    (5.8, (323, 366), (306, 375), (337, 393)),
    (7.1, (377, 416), (414, 426), (433, 459)),
    (7.85, (444, 478), (441, 488), (448, 500)),
    (8.16, (450, 496), (453, 495), (455, 501)),
    (8.49, (456, 501), (458, 501), (458, 501)),
    (10.3, (458, 501), (458, 501), (458, 501)),
    (11.4, (458, 501), (464, 505), (470, 507)),
]


def gust(x, seconds):
    # The woody base is fixed. A gust arrives progressively later at the tip.
    length = author.clamp((x - 48) / 113)
    phase = tau * seconds / SECONDS
    beat = max(0, 1 - abs(seconds - 1.1 - .18 * length) / .8)
    angle = sin(3 * phase - .5 * length) + .32 * sin(7 * phase - length) - 2.6 * beat**2
    return .8 * length**2 * angle, 3.2 * length**1.6 * angle


def branch_motion(anim, branch):
    stems = {'low-leaf': (134, 211), 'high-leaf': (118, 177), 'tip-leaf': (161, 192)}
    for part in branch:
        stem = stems.get(part.get('name'))
        def flex(x, y, phase):
            seconds = phase / tau * SECONDS
            dx, dy = gust(x, seconds)
            if stem:
                u, v = x - stem[0], y - stem[1]
                flutter = .11 * sin(6 * phase - stem[0] * .07) + .06 * sin(13 * phase)
                dx -= v * flutter
                dy += u * flutter
            return dx, dy
        author.deform(anim, part, flex, 160, position_tol=.15)


def leaf_position(seconds):
    dx, dy = gust(160, min(seconds, RELEASE))
    start = (160 + dx, 201 + dy)
    if seconds <= RELEASE or seconds >= 14:
        dx, dy = gust(160, seconds)
        return 160 + dx, 201 + dy
    start_time = RELEASE
    for end_time, a, b, end in GLIDES:
        if seconds <= end_time:
            u = (seconds - start_time) / (end_time - start_time)
            v = 1 - u
            return tuple(v**3*s + 3*v*v*u*p + 3*v*u*u*q + u**3*e
                         for s, p, q, e in zip(start, a, b, end))
        start_time, start = end_time, end
    return start


def falling_leaf(anim, leaf):
    tracks = {prop: [] for prop in ('x', 'y', 'scaleY', 'rotation', 'opacity')}
    for frame in range(0, rive.DURATION + 1, 2):
        seconds = frame / FPS
        x, y = leaf_position(seconds)
        u = author.clamp((seconds - RELEASE) / (7.85 - RELEASE))
        # Roll about the midrib in flight, then lie nearly flat on the ground.
        lift = sin(pi * u) ** .72
        roll = 1 - .56*u + lift * (.87*sin(u*tau*3.3 + .3) - .28)
        yaw = lift * (.8*sin(u*tau*2.6) + .3*sin(u*tau*4.7)) - .15*u
        if seconds >= 14:
            roll, yaw = 1, 0
        opacity = 1 - author.clamp((seconds - 11.15)/.48) + author.clamp((seconds - 15.15)/.6)
        for prop, value in zip(tracks, (x, y, roll, yaw, opacity)):
            tracks[prop].append((frame, value))
    for prop, samples in tracks.items():
        rive.keys(anim, leaf, prop, author.reduced(samples, .12 if prop in ('x','y') else .008))


# Control points are tangent at each join, including the approach to the twig.
PERCH = (146, 198)
TAKEOFF = 2.2
FLIGHT = [
    (3.6, (163, 198), (177, 154), (204, 154)),
    (5.8, (236, 154), (277, 203), (309, 180)),
    (7.7, (330, 165), (351, 123), (324, 119)),
    (10.1, (285, 113), (233, 178), (198, 173)),
    (11.8, (173, 169), (153, 149), (135, 167)),
    (13.2, (119, 183), (129, 198), PERCH),
]


def flight_strength(s):
    u = author.clamp(min((s - TAKEOFF) / .48, (FLIGHT[-1][0] - s) / .6))
    return u*u*(3 - 2*u)


def cream_position(s):
    airborne = flight_strength(s)
    dx, dy = gust(PERCH[0], s)
    start_time, start = TAKEOFF, PERCH
    if TAKEOFF < s < FLIGHT[-1][0]:
        for end_time, a, b, end in FLIGHT:
            if s <= end_time:
                u = (s - start_time) / (end_time - start_time)
                v = 1 - u
                x, y = (v**3*p + 3*v*v*u*q + 3*v*u*u*r + u**3*k
                        for p, q, r, k in zip(start, a, b, end))
                return (x + (1 - airborne)*dx,
                        y + (1 - airborne)*dy + airborne*2.8*sin(3.9*s))
            start_time, start = end_time, end
    return PERCH[0] + dx, PERCH[1] + dy


def blue_position(s):
    u = tau * s / SECONDS
    return (383 + 83*sin(u) + 9*sin(3*u),
            281 + 23*(1 - cos(u)) + 5*(1 - cos(3*u)) + 3*sin(u)**2*sin(6*u))


def butterfly_motion(anim, insect, name, position, beats):
    far = insect.find(f"Node[@name='{name}-far-wing']")
    near = insect.find(f"Node[@name='{name}-near-wing']")
    perched = name == 'cream'
    tracks = {prop: [] for prop in ('x', 'y', 'rotation', 'far', 'near')}
    heading = 0
    for frame in range(rive.DURATION + 1):
        s = frame / FPS
        u = tau * s / SECONDS
        air = flight_strength(s) if perched else 1
        x, y = position(s)
        # The body follows the tangent while each wing hinges at the thorax.
        x0, y0 = position(s - .025)
        x1, y1 = position(s + .025)
        angle = air * atan2(y1 - y0, x1 - x0)
        heading += remainder(angle - heading, tau)
        beat = cos(beats*u + .8*sin(5*u))
        far_scale = 1 - air*.35*(1 - beat)
        if perched:
            # This wing is drawn folded upwards in the SVG's perched pose.
            near_scale = (1 - air) - air*(.18 + .95*beat)/.78
        else:
            near_scale = .24 + .76*beat
        for prop, value in zip(tracks, (x, y, heading, far_scale, near_scale)):
            tracks[prop].append((frame, value))
    for prop in ('x', 'y', 'rotation'):
        rive.keys(anim, insect, prop, author.reduced(tracks[prop], .008 if prop == 'rotation' else .12))
    for wing, prop in [(far, 'far'), (near, 'near')]:
        rive.keys(anim, wing, 'scaleY', author.reduced(tracks[prop], .018))


def build():
    svg = ET.parse(author.SOURCE / 'backgrounds/details/02-grove.svg').getroot()
    layers = {node.get('id'): author.translated_layer(node, svg)
              for node in svg if node.tag.endswith('}g')}
    author.FRAMES = rive.DURATION = SECONDS * FPS
    rive.STAGES = ['Autumn']
    def animate(anim, _):
        branch_motion(anim, layers['birch-bough'])
        falling_leaf(anim, layers['falling-leaf'])
        butterfly_motion(anim, layers['cream-butterfly'], 'cream', cream_position, 74)
        butterfly_motion(anim, layers['blue-butterfly'], 'blue', blue_position, 65)
    rive.project('grovedetails', 'GroveDetails', 600, 1297.07, list(layers.values()), animate)


if __name__ == '__main__':
    build()
