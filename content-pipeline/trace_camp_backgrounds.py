"""Trace the background plates; the lake is authored as a layered SVG by hand.

Requires Pillow, NumPy, SciPy, vtracer and fonttools.
"""
from pathlib import Path
import tempfile
import xml.etree.ElementTree as ET

import numpy as np
from PIL import Image, ImageFilter
from scipy.spatial import cKDTree
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.svgLib.path import parse_path
import vtracer

ART = Path(__file__).resolve().parent / 'art-review'
SOURCE = ART / 'in-progress/camp-backgrounds-v1'
OUTPUT = ART / 'camp-svg-v1/backgrounds'
# Last clear central sky sample before hills, trees, or water.
SKY_END = {'02-grove': .26, '03-meadow': .27, '04-coast': .28, '05-alpine': .17,
           '06-desert': .22, '07-beach': .25, '08-conifers': .29}
ET.register_namespace('', 'http://www.w3.org/2000/svg')
MARKERS = {'sky': (255,0,255), 'ground': (0,255,0)}
# Tracing blends the magenta sky marker into two narrow water highlights.
# Restore their foam pigment from the original coastal plate.
PAINT_CORRECTIONS = {'04-coast': {'#D0A7E3': '#BCDED6', '#C3ADD2': '#BEDFD7'}}


def hexcolor(rgb):
    return '#%02X%02X%02X' % tuple(int(v) for v in rgb)


def paint_gradient(rgb, name, start, end, defs, colors):
    h,w,_ = rgb.shape
    rows = np.linspace(round(start*(h-1)),round(end*(h-1)),9).astype(int)
    stops = [np.median(rgb[max(0,r-3):r+4,w//2-6:w//2+7],axis=(0,1)) for r in rows]
    ramp = np.stack([np.interp(np.arange(h),rows,np.array(stops)[:,c]) for c in range(3)],axis=1)
    mask = np.max(abs(rgb.astype(float)-ramp[:,None,:]),axis=2)<17
    if name=='ground':
        mask[:round(h*.30)]=False
    else:
        mask[round(h*.37):]=False
    colors[mask]=MARKERS[name]
    grad=ET.SubElement(defs,'linearGradient',id=name,gradientUnits='userSpaceOnUse',
                       x1='0',x2='0',y1=str(rows[0]),y2=str(rows[-1]))
    for i,color in enumerate(stops):
        ET.SubElement(grad,'stop',offset=f'{i/8:g}',attrib={'stop-color':hexcolor(color)})


def append_details(root, stem):
    details_file = OUTPUT / 'details' / f'{stem}.svg'
    if not details_file.exists():
        return
    # The standalone SVG contains the rest pose. The animated preview selects
    # the terrain view and paints the same vectors from the Rive artboard.
    ET.SubElement(root, 'view', id='terrain', viewBox=root.get('viewBox'))
    ET.SubElement(root, 'style').text = '#terrain:target ~ #background-details { display: none; }'
    art = ET.parse(details_file).getroot()
    _, _, width, height = root.get('viewBox').split()
    art.attrib.update(id='background-details', width=width, height=height, preserveAspectRatio='none')
    root.append(art)


def trace(file):
    original=Image.open(file).convert('RGB')
    im=original.resize((704,1522),Image.Resampling.LANCZOS).filter(ImageFilter.MedianFilter(3))
    rgb=np.asarray(im)
    colors=rgb.copy()
    root=ET.Element('{http://www.w3.org/2000/svg}svg',width='853',height='1844',
                    viewBox='0 0 704 1522',preserveAspectRatio='none')
    defs=ET.SubElement(root,'defs')
    paint_gradient(rgb,'sky',.005,SKY_END[file.stem],defs,colors)
    paint_gradient(rgb,'ground',.39,.995,defs,colors)
    # Count colors in coarse RGB bins and merge nearby pigments. Rare dark
    # contour inks survive even when most of a plate is a single snowfield.
    bins,counts=np.unique((colors[::2,::2]//8).reshape(-1,3),axis=0,return_counts=True)
    palette=[np.array(c,dtype=float) for c in MARKERS.values()]
    for i in np.argsort(-counts):
        c=bins[i].astype(float)*8+4
        if counts[i]<3 or len(palette)>=44:break
        if min(np.linalg.norm(v-c) for v in palette)>27:palette.append(c)
    palette=np.array(palette)
    _,labels=cKDTree(palette).query(colors.reshape(-1,3))
    flat=colors.reshape(-1,3)
    for i in range(2,len(palette)):
        selected=flat[labels==i]
        if len(selected):palette[i]=np.median(selected,axis=0)
    reduced=Image.fromarray(palette.astype('uint8')[labels].reshape(colors.shape))
    with tempfile.TemporaryDirectory() as d:
        src,dest=Path(d)/'plate.png',Path(d)/'plate.svg'
        reduced.save(src)
        vtracer.convert_image_to_svg_py(str(src),str(dest),colormode='color',hierarchical='stacked',
                mode='spline',filter_speckle=5,color_precision=8,layer_difference=1,
                corner_threshold=55,length_threshold=3,path_precision=2)
        for n in ET.parse(dest).getroot():
            if 'd' not in n.attrib:continue
            fill=n.get('fill').upper()
            r,g,b=bytes.fromhex(fill[1:])
            if min(r,b)-g>70:
                paint='url(#sky)'
            elif g-max(r,b)>65:
                paint='url(#ground)'
            else:
                paint=fill
            if paint.startswith('url'):
                # Bake the path's translation so every patch shares the same gradient.
                tx,ty=map(float,n.get('transform','translate(0,0)')[10:-1].split(','))
                pen=SVGPathPen(None,ntos=lambda v:f'{v:.2f}'.rstrip('0').rstrip('.') or '0')
                parse_path(n.get('d'),TransformPen(pen,(1,0,0,1,tx,ty)))
                ET.SubElement(root,'path',d=pen.getCommands(),fill=paint)
            else:
                n.set('fill', PAINT_CORRECTIONS.get(file.stem, {}).get(fill, paint))
                ET.SubElement(root,'path',n.attrib)
    append_details(root, file.stem)
    ET.indent(root)
    ET.ElementTree(root).write(OUTPUT/file.name.replace('.png','.svg'),encoding='utf-8',xml_declaration=True)


if __name__=='__main__':
    OUTPUT.mkdir(exist_ok=True)
    for stem in SKY_END:
        trace(SOURCE/(stem+'.png'))
