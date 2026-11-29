"""Build the meadow's dandelion, seed flights and sheltered rain pose."""
from math import cos, exp, radians, sin, tau
import xml.etree.ElementTree as ET

import author
from author import rive

SECONDS = 16
FPS = 60
ROOT_Y = 492
PUFF_Y = 417
# Release time, time aloft, sideways speed, upward drift and resting angle.
SEEDS = [
    ('seed-high', 1.65, 9.0, 53, 160, -12),
    ('seed-east', 2.30, 8.6, 47, 107, 78),
    ('seed-near', 3.12, 9.2, 41, 137, 35),
]


def smooth(value):
    u = author.clamp(value)
    return u*u*(3 - 2*u)


def wind(s, wet):
    phase = tau * s / SECONDS
    breeze = .07*sin(2*phase) + .045*sin(5*phase)
    # A single sustained push, then a small rebound as the stalk unloads.
    push = smooth((s - .55)/1.45) * (1 - smooth((s - 3.05)/1.2))
    rebound = max(0, 1 - abs(s - 4.72)/.62)**2
    if wet:
        return .12 + .6*breeze + .13*push
    return breeze + .43*push - .11*rebound


def bend(y, tip_y, angle):
    length = ROOT_Y - tip_y
    h = author.clamp((ROOT_Y - y) / length)
    return .5*length*h*h*angle, length*h**3*angle*angle/6


def plant_motion(anim, stem, head, wet, response):
    x, y = float(head.get('x')), float(head.get('y'))
    def angle(phase):
        return response*wind(phase / tau * SECONDS, wet)
    author.deform(anim, stem, lambda _, py, phase: bend(py, y, angle(phase)), 120, position_tol=.12)
    author.cycle(anim, head, 'x', lambda phase: x + bend(y, y, angle(phase))[0], 160)
    author.cycle(anim, head, 'y', lambda phase: y + bend(y, y, angle(phase))[1], 160)
    author.cycle(anim, head, 'rotation', angle, 160)


def socket(s, offset, wet):
    angle = wind(s, wet)
    dx, dy = bend(PUFF_Y, PUFF_Y, angle)
    x, y = offset
    return (145 + dx + x*cos(angle) - y*sin(angle),
            PUFF_Y + dy + x*sin(angle) + y*cos(angle), angle)


def seed_motion(anim, seed, release, duration, speed, rise, rest_angle, wet):
    offset = float(seed.get('x')) - 145, float(seed.get('y')) - PUFF_Y
    start_x, start_y, start_angle = socket(release, offset, wet)
    tracks = {k: [] for k in ('x', 'y', 'rotation', 'scaleX', 'scaleY', 'opacity')}
    for frame in range(0, rive.DURATION + 1, 2):
        s = frame / FPS
        age = s - release
        scale = opacity = 1
        if not wet and 0 < age < duration:
            catch = smooth(age/1.25)
            # Air catches the canopy first. The weighted seed swings below it,
            # then gradually sinks as the updraft weakens.
            drift = age - .65*(1 - exp(-age/.65))
            x = start_x + speed*drift + catch*4*sin(1.8*age + release)
            y = start_y - rise*(1 - exp(-age/1.8))**1.5
            y += catch*(10*sin(1.38*age + release) + 3*sin(2.4*age)) + 4*max(0, age - 4)
            suspended = .28 + .31*sin(2.1*age + release) + .12*sin(.85*age)
            angle = start_angle*(1 - catch) + catch*(suspended - radians(rest_angle))
            scale = 1 - .24*smooth(age/duration)
            opacity = 1 - smooth((age - duration + 1.2)/1.2)
        else:
            x, y, angle = socket(s, offset, wet)
            if not wet and age >= duration:
                opacity = smooth((s - 14.1)/1.2)
        for k, value in zip(tracks, (x, y, angle, scale, scale, opacity)):
            tracks[k].append((frame, value))
    for k, samples in tracks.items():
        if wet and k in ('scaleX', 'scaleY', 'opacity'):
            # Explicit rest values also restore seeds when rain interrupts flight.
            samples = samples[:1]
        rive.keys(anim, seed, k, author.reduced(samples, .09 if k in ('x', 'y') else .006))


def build():
    svg = ET.parse(author.SOURCE / 'backgrounds/details/03-meadow.svg').getroot()
    layers = {n.get('id'): author.translated_layer(n, svg) for n in svg if n.tag.endswith('}g')}
    author.FRAMES = rive.DURATION = SECONDS*FPS
    rive.STAGES = ['Breeze', 'Drizzle']
    def animate(anim, stage):
        wet = stage == 1
        plant_motion(anim, layers['tall-stem'], layers['puff'], wet, 1)
        plant_motion(anim, layers['short-stem'], layers['golden-flower'], wet, .63)
        author.deform(anim, layers['rosette'],
                      lambda _, y, phase: bend(y, 461, .38*wind(phase/tau*SECONDS, wet)), 96)
        for name, release, duration, speed, rise, angle in SEEDS:
            seed_motion(anim, layers[name], release, duration, speed, rise, angle, wet)
    rive.project('meadowdetails', 'MeadowDetails', 600, 1297.07, list(layers.values()), animate)


if __name__ == '__main__':
    build()
