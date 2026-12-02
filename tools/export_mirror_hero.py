"""Read the native shop's trail outfit and camp prop from their original Rive files."""
from pathlib import Path
import json
import math
import xml.etree.ElementTree as ET

rigs = Path(__file__).resolve().parents[1] / "content-pipeline/rive"


def svg_group(node):
    if node.tag == "Shape":
        geometry = node.find("PointsPath")
        vertices = list(geometry)

        def point(v, handle=""):
            x, y = float(v.get("x", 0)), float(v.get("y", 0))
            if handle:
                distance = float(v.get(handle + "Distance", 0))
                angle = float(v.get(handle + "Rotation", 0))
                x += distance * math.cos(angle)
                y += distance * math.sin(angle)
            return f"{x:.3f} {y:.3f}"

        closed = geometry.get("isClosed") == "true"
        d = ["M" + point(vertices[0])]
        for a, b in zip(vertices, vertices[1:] + (vertices[:1] if closed else [])):
            d.append(f"C{point(a, 'out')} {point(b, 'in')} {point(b)}")
        if closed:
            d.append("Z")
        el = ET.Element("path", d=" ".join(d), fill="none", stroke="none")
        for paint in ["Fill", "Stroke"]:
            color = node.find(paint + "/SolidColor")
            if color is not None:
                el.set(paint.lower(), "#" + color.get("colorValue")[2:])
        if node.find("Stroke") is not None:
            el.set("stroke-width", node.find("Stroke").get("thickness"))
        return el
    el = ET.Element("g")
    for child in reversed(node):
        if child.tag in ("Node", "Shape"):
            el.append(svg_group(child))
    return el


wardrobe = ET.parse(rigs / "hero-wardrobe/scene.rml")
actions = ET.parse(rigs / "hero-actions/scene.rml")
pieces = {key: ET.tostring(svg_group(tree.find(f".//Node[@name='{name}']")), encoding="unicode")
          for key, tree, name in [("top", wardrobe, "Trail top"), ("bottom", wardrobe, "Trail trousers"),
                                  ("shoes", wardrobe, "Trail boots"), ("stick", actions, "Marshmallow stick")]}
print(json.dumps(pieces))
