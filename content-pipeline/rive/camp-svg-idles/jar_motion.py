"""Floating lights and glass illumination for the approved firefly jar."""
from copy import copy
import math
import xml.etree.ElementTree as ET

import numpy as np
from svgpathtools import parse_transform

FLIGHT_FRAMES = 900


def glow_shape(convert, element, gradient):
    source = copy(element)
    source.set('fill', '#ffffff')
    shape = convert(source, np.identity(3), 'glow')
    cx, cy, radius = (float(element.get(k)) for k in ('cx', 'cy', 'rx'))
    fill = shape.find('Fill')
    fill.clear()
    paint = ET.SubElement(fill, 'RadialGradient', startX=str(cx), startY=str(cy),
                          endX=str(cx+radius), endY=str(cy))
    for stop in gradient:
        alpha = round(255*float(stop.get('stop-opacity')))
        ET.SubElement(paint, 'GradientStop', position=stop.get('offset'),
                      colorValue=f'{alpha:02X}'+stop.get('stop-color')[1:])
    return shape


def build(rive, convert, layer, svg):
    def part(element, index):
        fill = element.get('fill', '')
        if fill.startswith('url(#'):
            gradient = svg.find(f".//{{*}}radialGradient[@id='{fill[5:-1]}']")
            return glow_shape(convert, element, gradient)
        return convert(element, np.identity(3), f'core-{index}')

    if layer.get('id') == 'jar-aura':
        return rive.group('jar-aura', [part(layer[0], 0)])
    motes = []
    for index, mote in enumerate(layer):
        matrix = parse_transform(mote.get('transform'))
        parts = [part(element, j) for j, element in enumerate(mote)]
        motes.append(rive.group(f'mote-{index+1}', parts, x=matrix[0,2], y=matrix[1,2]))
    return rive.group(layer.get('id'), motes)


# Waypoints in jar coordinates, traced once in fifteen seconds. Each insect
# visits the upper and lower glass, with different crossings and turn radii.
ROUTES = (
    [(106,145),(150,118),(202,144),(174,183),(103,206),(113,242),(170,235),(202,196),(153,169),(91,173)],
    [(188,238),(132,224),(88,195),(110,155),(178,147),(188,119),(144,122),(142,173),(205,201)],
    [(112,228),(96,177),(151,156),(184,120),(207,143),(172,197),(195,231),(157,246)],
    [(163,124),(207,161),(182,204),(121,217),(99,241),(153,239),(169,181),(99,157),(109,125)],
)
PHASES = (0, .17, .52, .76)


def flight_pose(index, frame):
    route = ROUTES[index]
    phase = (frame / FLIGHT_FRAMES + PHASES[index]) % 1
    # Slightly vary the time spent on each arc without ever stopping at a knot.
    phase += .055*math.sin(math.tau*phase) + .017*math.sin(2*math.tau*phase)
    position = (phase % 1)*len(route)
    knot = math.floor(position)
    u = position-knot
    a,b,c,d = [complex(*route[(knot+j) % len(route)]) for j in (-1,0,1,2)]
    v0,v1 = (c-a)*.5,(d-b)*.5
    q,r = 3*(c-b)-2*v0-v1,2*(b-c)+v0+v1
    point = b + u*(v0+u*(q+u*r))
    return point.real, point.imag


def animate(anim, layer, keys, reduce_keys):
    halo = layer.get('name') == 'light-halos'
    for index, mote in enumerate(reversed(layer.findall('Node'))):
        poses = [(f, flight_pose(index,f)) for f in range(0, FLIGHT_FRAMES+1, 2)]
        for axis, prop in enumerate(('x','y')):
            keys(anim,mote,prop,reduce_keys([(f,xy[axis]) for f,xy in poses],.09))

        phase = PHASES[index]*math.tau
        samples = []
        for frame in range(0, FLIGHT_FRAMES+1, 3):
            t = math.tau*frame/FLIGHT_FRAMES
            wave = (.5+.5*math.cos((5+index)*t-phase+.55*math.sin(2*t+phase)))**2
            floor = .44 if halo else .80
            samples.append((frame, floor+(1-floor)*wave))
        keys(anim,mote,'opacity',reduce_keys(samples,.009))
