"""Trace solid silhouettes for the ground plane of the camp fitting.

Run with the camp tracing environment (Pillow, NumPy, fontTools, vtracer,
rsvg-convert). The 100-unit square matches the fitted Rive frame on each axis.
"""
import io
import json
from pathlib import Path
import subprocess
import tempfile
import xml.etree.ElementTree as ET

import numpy as np
from PIL import Image, ImageFilter
from scipy.ndimage import label
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.svgLib.path import parse_path
from fontTools.misc.transform import Transform
import vtracer

from artboard_crops import ARTBOARD_CROPS

PIPELINE = Path(__file__).resolve().parents[2]
ART = PIPELINE / 'art-review/camp-svg-v1'
PROTOTYPE = PIPELINE.parent / 'prototype'
# Flame, drifting smoke and glow do not cast solid silhouettes. The rigid gear
# over the fire keeps its original frame throughout the animation.
FIXED = {'campfire', 'lantern', 'firefly-jar', 'paper-lantern', 'kettle-fire', 'tripod-pot'}
EFFECTS = {'smoke', 'flame', 'fireflies', 'light-halos', 'jar-aura', 'glass-warmth'}


def trace(mask, tmp, resolution=120):
    mask.resize((resolution, resolution), Image.Resampling.LANCZOS).point(
        lambda v: 0 if v >= 110 else 255).save(tmp/'mask.png')
    vtracer.convert_image_to_svg_py(str(tmp/'mask.png'), str(tmp/'trace.svg'),
        colormode='binary', mode='polygon', filter_speckle=2, corner_threshold=55, length_threshold=1.5)
    pen = SVGPathPen(None, ntos=lambda v: f'{v:.1f}'.rstrip('0').rstrip('.') or '0')
    for path in ET.parse(tmp/'trace.svg').getroot():
        dx, dy = map(float, path.get('transform', 'translate(0,0)')[10:-1].split(','))
        transform = Transform().scale(100/resolution).translate(dx, dy)
        parse_path(path.get('d'), TransformPen(pen, transform))
    return pen.getCommands()


def solid_art(file, crop):
    svg = ET.parse(file).getroot()
    _, _, width, height = crop
    svg.attrib.update(viewBox=' '.join(map(str, crop)), width=str(width), height=str(height))
    for node in list(svg):
        if node.get('id') in EFFECTS:
            svg.remove(node)
    image = Image.open(io.BytesIO(subprocess.check_output(['rsvg-convert'], input=ET.tostring(svg)))).convert('RGBA')
    return image


def silhouette(file, crop, tmp, resting):
    image = solid_art(file, crop)
    slug = file.parent.name
    width, height = image.size
    if resting is not None and slug in ('vegetable-spit', 'flatbread-hearth'):
        # Keep the food and its support from this stage, and the unlit logs
        # from the rest pose. Smoke and flame should leave no mark on the ground.
        cutoff = round(height * (.48 if slug == 'vegetable-spit' else .35))
        image.paste(resting.crop((0, cutoff, width, height)), (0, cutoff))
    alpha = image.getchannel('A')
    result = {}
    if slug in ('branch-hut', 'kettle-fire'):
        # These traces include a flat grey floor patch baked into lower parts
        # of the artwork. Cut out just its visible pixels in the fitting view.
        red, green, blue, opacity = np.asarray(image, dtype=np.int16).transpose(2,0,1)
        patch = ((red > 142) & (red < 220) & (blue > 116) & (red - blue < 41)
                 & (red >= green) & (green >= blue) & (opacity > 50))
        patch[:round(.65*height)] = False
        if patch.any():
            floor = Image.fromarray(patch.astype('uint8')*255).filter(ImageFilter.MaxFilter(5))
            result['floor'] = trace(floor, tmp, 280)
            alpha.paste(0, mask=floor)
    if slug in ('kettle-fire', 'vegetable-spit'):
        # The timber support stands behind the separate pile of fuel. Project
        # it from its own feet. Both are distinct islands in the unlit artwork.
        islands, _ = label(np.asarray(alpha) > 126)
        y, x = np.nonzero(islands)
        support = islands == islands[y[0], x[0]]
        result['support'] = trace(Image.fromarray(support.astype('uint8') * 255), tmp)
        alpha.paste(0, mask=Image.fromarray(support.astype('uint8') * 255))
    result['cast'] = trace(alpha, tmp)
    return result


def main():
    shapes = {}
    with tempfile.TemporaryDirectory() as directory:
        tmp = Path(directory)
        for slug, crop in ARTBOARD_CROPS.items():
            stages = sorted((ART/slug).glob('*.svg'))
            resting = solid_art(stages[0], crop) if slug in ('vegetable-spit', 'flatbread-hearth') else None
            shapes[slug] = [silhouette(f, crop, tmp, resting) for f in (stages[:1] if slug in FIXED else stages)]
        clip = json.loads((PROTOTYPE/'src/core/camp-life.json').read_text())['hero']
        frame = Image.open(PROTOTYPE/'public'/clip['sheet'].lstrip('/')).crop(tuple(clip['crop']))
        shapes['hero'] = [{'cast': trace(frame.getchannel('A'), tmp)}]
    (PROTOTYPE/'src/core/camp-shadow-shapes.json').write_text(json.dumps(shapes, indent=2) + '\n')


if __name__ == '__main__':
    main()
