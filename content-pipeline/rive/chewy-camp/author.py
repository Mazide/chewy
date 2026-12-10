"""Prepare a new Rive project from Chewy's layered SVG and existing gesture rig."""
import argparse
from itertools import count
import math
from pathlib import Path
import shutil
import xml.etree.ElementTree as ET

from fontTools.pens.recordingPen import RecordingPen
from fontTools.svgLib.path import parse_path

from animation import apply_animations

HERE = Path(__file__).resolve().parent
SVG = HERE.parents[1] / "art-review/camp-svg-v1/chewy/chewy.svg"
RIG = HERE.parent / "hero-vector-reference/chewy/scene.rml"
NS = "{http://www.w3.org/2000/svg}"


def number(element, field, value):
    # Preserve the author's original values if conversion only rounded a handle.
    if not math.isclose(float(element.get(field, "0")), value, abs_tol=1e-6):
        element.set(field, f"{value:.9g}")


def read_contour(d):
    pen = RecordingPen()
    parse_path(d, pen)
    vertices = []
    closed = False
    for op, points in pen.value:
        if op == "moveTo" and not vertices:
            vertices.append([points[0]] * 3)
        elif op in ("curveTo", "lineTo"):
            start = vertices[-1][0]
            end = points[-1]
            vertices[-1][2] = points[0] if op == "curveTo" else start
            vertices.append([end, points[1] if op == "curveTo" else end, end])
        elif op == "closePath":
            closed = True
            if vertices[0][0] == vertices[-1][0]:
                vertices[0][1] = vertices.pop()[1]
        elif op != "endPath":
            raise ValueError(f"Expected one cubic or straight contour per path, got {op}")
    return vertices, closed


def update_path(path, drawing, new_id):
    coords, closed = read_contour(drawing.attrib["d"])
    vertices = [n for n in path if n.tag.endswith("Vertex")]
    if path.get("id") in ("9:14015", "9:14027"):
        # The continuous sleeves use keyed contours instead of the pilot's skin.
        for skin in path.findall("Skin"):
            path.remove(skin)
        for vertex in vertices:
            for weight in vertex.findall("CubicWeight"):
                vertex.remove(weight)
    if len(vertices) != len(coords):
        if path.find("Skin") is not None:
            raise ValueError(f"Keep the bound vertices of {path.get('id')}, or rebind its skin.")
        for vertex in vertices:
            path.remove(vertex)
        vertices = [ET.SubElement(path, "CubicDetachedVertex", id=new_id()) for _ in coords]
    path.set("isClosed", str(closed).lower())
    for vertex, ((x, y), inc, out) in zip(vertices, coords):
        number(vertex, "x", x)
        number(vertex, "y", y)
        for side, (cx, cy) in (("in", inc), ("out", out)):
            dx, dy = cx - x, cy - y
            if vertex.tag == "StraightVertex" and math.hypot(dx, dy) > 1e-6:
                vertex.tag = "CubicDetachedVertex"
            if vertex.tag == "CubicDetachedVertex":
                number(vertex, side + "Distance", math.hypot(dx, dy))
                if math.hypot(dx, dy) > 1e-6:
                    number(vertex, side + "Rotation", math.atan2(dy, dx))


def apply_svg(root, artwork):
    by_id = {n.get("id"): n for n in root.iter() if n.get("id")}
    drawing_ids = {n.get("data-rive-id") for n in artwork.iter() if n.get("data-rive-id")}
    namespace = max(int(i.split(":")[0]) for i in set(by_id) | drawing_ids) + 1
    sequence = count(1)

    def new_id():
        return f"{namespace}:{next(sequence)}"

    geometries = {"path": "PointsPath", "ellipse": "Ellipse", "rect": "Rectangle"}

    def apply_group(group, parent):
        group_id = group.attrib["data-rive-id"]
        shape = by_id.get(group_id)
        drawings = [child for child in group if child.tag.removeprefix(NS) in geometries]
        if shape is None:
            is_node = group.get("data-rive-node") == "true"
            if len(drawings) != (0 if is_node else 1):
                raise ValueError(f"Invalid geometry count on layer {group_id}")
            shape = ET.Element("Node" if is_node else "Shape", id=group_id, name=group.attrib["id"])
            # A Rive sibling list is painted from back to front in reverse order.
            parent.insert(0, shape)
            by_id[group_id] = shape
        if "opacity" in group.attrib:
            shape.set("opacity", group.attrib["opacity"])
        if drawings:
            (drawing,) = drawings
            kind = drawing.tag.removeprefix(NS)
            geo_id = drawing.attrib["data-rive-id"]
            geo = shape.find(f"*[@id='{geo_id}']")
            if geo is None:
                geo = ET.SubElement(shape, geometries[kind], id=geo_id)
            if geo.tag != geometries[kind]:
                raise ValueError(f"Shape {group_id} has incompatible geometry")
            if kind == "path":
                update_path(geo, drawing, new_id)
            else:
                for axis, name, radius in (("x", "width", "rx"), ("y", "height", "ry")):
                    if kind == "ellipse":
                        size = 2 * float(drawing.attrib[radius])
                        center = float(drawing.get("c" + axis, "0"))
                    else:
                        size = float(drawing.attrib[name])
                        center = float(drawing.get(axis, "0")) + size / 2
                    number(geo, name, size)
                    number(geo, axis, center)
                if kind == "rect":
                    for corner in ("TL", "TR", "BL", "BR"):
                        number(geo, "cornerRadius" + corner, float(drawing.get("rx", "0")))
            for tag in ("Fill", "Stroke"):
                color = drawing.get(tag.lower(), "none")
                paint = shape.find(tag)
                if color == "none":
                    if paint is not None:
                        shape.remove(paint)
                    continue
                if paint is None:
                    paint = ET.SubElement(shape, tag, id=new_id())
                    ET.SubElement(paint, "SolidColor", id=new_id())
                paint.find("SolidColor").set("colorValue", "FF" + color.removeprefix("#").upper())
                if tag == "Stroke":
                    number(paint, "thickness", float(drawing.get("stroke-width", "1")))
                    paint.set("cap", drawing.get("stroke-linecap", "butt"))
                    paint.set("join", drawing.get("stroke-linejoin", "miter"))
        for child in group.findall(NS + "g"):
            apply_group(child, shape)
        # For newly drawn contours the SVG order defines their place among the
        # existing siblings. Keep constraints, skins and non-SVG rig nodes intact.
        siblings = [by_id[g.attrib["data-rive-id"]] for g in group.findall(NS + "g")]
        slots = [i for i, node in enumerate(shape) if node in siblings]
        if len(slots) != len(siblings):
            raise ValueError(f"SVG hierarchy differs from the rig at {group_id}")
        for i, node in zip(slots, reversed(siblings)):
            shape[i] = node

    for group in artwork.findall(NS + "g"):
        apply_group(group, root.find("Artboard"))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, help="new directory for the editable project")
    args = parser.parse_args()
    root = ET.parse(RIG).getroot()
    apply_svg(root, ET.parse(SVG).getroot())
    from motion_cloth import apply_cloth
    apply_cloth(root)
    apply_animations(root)
    ET.indent(root, space="  ")
    args.output.mkdir(parents=True, exist_ok=False)
    ET.ElementTree(root).write(args.output / "scene.rml", encoding="utf-8")
    shutil.copy(HERE / "rive.yaml", args.output)


if __name__ == "__main__":
    main()
