"""Build each cooking fire between the logs of its own traced scene.

Authoring dependencies for cropping traced SVG paths: skia-pathops and fonttools.
Flame roots and foreground contours use native 600-unit SVG coordinates.
"""
import xml.etree.ElementTree as ET

from dataclasses import replace
from math import tau
from fire_motion import Sheet, flame_shape, animate_sheets, envelope

# Native SVG coordinates. Each row follows a pocket in this particular fuel
# bed. The first two pockets ignite during kindling; the others join later.
POCKETS = {
    'tripod-pot': (
        Sheet(268,453,54,125,4,.16,-.25,.62), Sheet(310,463,43,97,3,.67,.19),
        Sheet(343,476,37,128,4,.42,.22), Sheet(242,452,31,103,3,.84,-.24)),
    'kettle-fire': (
        Sheet(283,437,58,125,4,.49,-.14,.62), Sheet(311,418,37,110,3,.02,.10),
        Sheet(331,413,37,116,4,.73,.22), Sheet(258,450,33,102,3,.27,-.27)),
    'vegetable-spit': (
        Sheet(291,402,51,143,3,.19,-.08,.62), Sheet(331,410,39,110,4,.68,.13),
        Sheet(261,391,28,98,4,.93,-.29), Sheet(357,400,35,140,3,.41,.18)),
    'flatbread-hearth': (
        Sheet(334,403,36,94,3,.37,-.28), Sheet(373,405,49,112,4,.86,.22,.62),
        Sheet(393,387,29,92,3,.12,.30), Sheet(306,387,28,90,4,.63,-.32)),
}

# Foreground faces of the actual logs, redrawn above the emitting pockets.
LOG_FACES = {
    'tripod-pot': [(232,449),(244,439),(253,436),(266,442),(277,451),(291,456),
                   (309,464),(332,478),(354,490),(377,498),(378,530),(230,530)],
    'kettle-fire': [(215,493),(241,476),(263,455),(277,445),(291,433),(308,425),
                    (322,410),(337,401),(354,382),(363,379),(380,385),(375,423),(238,544)],
    'vegetable-spit': [(199,374),(225,383),(249,391),(275,402),(304,409),(328,418),
                       (353,427),(369,431),(365,469),(199,447)],
    'flatbread-hearth': [(252,354),(268,355),(283,368),(300,382),(317,394),
                         (332,411),(349,422),(366,444),(386,456),(358,491),(249,395)],
}


# Lines of exposed charcoal connect the flame roots across the fuel. Each
# stage follows the same grain, with the longer crack lighting at full burn.
COALS = {
    'tripod-pot': (
        'M254 452 Q271 454 286 464 L299 470 L283 468 Q268 459 254 456 Z',
        'M299 470 L312 467 L322 474 L337 476 L351 485 L331 480 L319 479 L312 472 Z'),
    'kettle-fire': (
        'M259 464 Q271 451 282 446 L293 433 L306 426 L296 437 L286 449 L273 453 Z',
        'M307 428 L317 414 L328 411 L337 398 L344 394 L335 410 L324 417 Z'),
    'vegetable-spit': (
        'M253 382 Q269 385 280 391 L297 397 L307 396 L299 403 Q275 397 253 385 Z',
        'M304 402 L318 398 L330 402 L346 395 L361 390 L350 398 L330 408 L316 404 Z'),
    'flatbread-hearth': (
        'M306 382 L320 387 L332 397 L347 400 L351 406 L331 402 L320 394 Z',
        'M346 393 L360 387 L375 388 L392 381 L407 379 L390 387 L375 393 L361 392 Z'),
}


def sheets_for(slug,stage):
    pockets=POCKETS[slug]
    if stage==2:
        return pockets
    return tuple(replace(s,width=s.width*.72,height=s.height*.65)
                 for s in pockets[:2])


def build(rive,slug,stage):
    specs=sheets_for(slug,stage)
    layers=[rive.path(f'Coals {j+1}',d,'EA7935',0)
            for j,d in enumerate(COALS[slug][:stage])]
    for hot in (False,True):
        for j,s in enumerate(specs):
            name=('Hot ribbon' if hot else 'Rising sheet')+f' {j+1}'
            layers.append(flame_shape(rive,name,s,hot))
    return rive.group('Fire in log gaps',layers)


def animate(anim,group,slug,stage,deform,cycle):
    shapes={n.get('name'):n for n in group.findall('Shape')}
    specs=sheets_for(slug,stage)
    animate_sheets(anim,shapes,specs,deform)
    for j in range(stage):
        spec=specs[j]
        cycle(anim,shapes[f'Coals {j+1}'],'opacity',
              lambda t:.65+.17*envelope((spec.cycles*t/tau+spec.offset)%1),54)


# Silhouettes in front of the tallest tips (the source is transparent around
# the metal). This also lets the side flames rise alongside the hanging bowl.
VESSELS = {
    'tripod-pot': [(231,348),(372,348),(366,393),(323,423),(271,423),(234,397)],
    'kettle-fire': [(220,285),(390,285),(390,345),(372,364),(245,364),(221,347)],
}

# Windows cover the food and foreground lip but exclude the traced flames.
FOREGROUND = {
    'tripod-pot': [(233,295),(363,295),(365,348),(231,348)],
    'vegetable-spit': [(154,105),(439,110),(432,282),(352,290),(330,271),(154,251)],
    'flatbread-hearth': [(56,122),(544,122),(544,225),(538,252),(228,343),(53,277)],
}


def crop_layers(svg,points):
    import pathops
    from fontTools.pens.svgPathPen import SVGPathPen
    from fontTools.pens.transformPen import TransformPen
    from fontTools.svgLib.path import parse_path
    from svgpathtools import parse_transform

    clip = pathops.Path()
    clip.moveTo(*points[0])
    for pt in points[1:]:
        clip.lineTo(*pt)
    clip.close()
    for node in svg:
        if not node.get('d'):
            continue
        m = parse_transform(node.get('transform') or '')
        path = pathops.Path()
        pen = TransformPen(path.getPen(), (m[0,0],m[1,0],m[0,1],m[1,1],m[0,2],m[1,2]))
        parse_path(node.get('d'),pen)
        left,top,right,bottom = path.bounds
        l,t,r,b = clip.bounds
        if right<l or left>r or bottom<t or top>b:
            continue
        result = pathops.op(path,clip,pathops.PathOp.INTERSECTION)
        if len(result):
            pen = SVGPathPen(None)
            result.draw(pen)
            yield ET.Element('path',d=pen.getCommands(),fill=node.get('fill'))
