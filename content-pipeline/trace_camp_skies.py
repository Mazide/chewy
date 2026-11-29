"""Extract sky and clearing masks in final compositing order for each camp plate."""
from pathlib import Path
import subprocess
import tempfile
import xml.etree.ElementTree as ET

from PIL import Image
import vtracer

ROOT = Path(__file__).resolve().parent / 'art-review/camp-svg-v1/backgrounds'
ET.register_namespace('', 'http://www.w3.org/2000/svg')


def mask(source, dest, tmp, layer):
    root=ET.parse(source).getroot()
    details = root.find("{*}svg[@id='background-details']")
    if details is not None:
        root.remove(details)
    group = 'clearing' if layer == 'ground' else 'sky'
    explicit = root.find(f"{{*}}g[@id='{group}']")
    selected = set(explicit.iter()) if explicit is not None else set()
    for node in root.iter():
        if node.tag.split('}')[-1] not in ('g','path','ellipse'):
            continue
        if node.get('display')=='none' or node.get('opacity')=='0':
            continue
        color='#000' if node in selected or node.get('fill')==f'url(#{layer})' else '#fff'
        if node.get('fill')!='none':
            node.set('fill',color)
        if node.get('stroke','none')!='none':
            node.set('stroke',color)
    ET.ElementTree(root).write(tmp/'mask.svg',encoding='utf-8')
    subprocess.run(['rsvg-convert','-b','white','-w','640','-o',str(tmp/'mask.png'),str(tmp/'mask.svg')],check=True)
    vtracer.convert_image_to_svg_py(str(tmp/'mask.png'),str(tmp/'trace.svg'),colormode='binary',
        mode='spline',filter_speckle=4,corner_threshold=55,length_threshold=3,path_precision=2)
    result=ET.parse(tmp/'trace.svg').getroot()
    w,h=Image.open(tmp/'mask.png').size
    result.set('viewBox',f'0 0 {w} {h}')
    result.set('preserveAspectRatio','none')
    for p in result.findall('{*}path'):p.set('fill','#fff')
    ET.ElementTree(result).write(dest,encoding='utf-8',xml_declaration=True)


if __name__=='__main__':
    with tempfile.TemporaryDirectory() as tmp:
        for layer in ('sky', 'ground'):
            out = ROOT / f'{layer}-masks'
            out.mkdir(exist_ok=True)
            for file in sorted(ROOT.glob('*.svg')):
                mask(file, out / file.name, Path(tmp), layer)
