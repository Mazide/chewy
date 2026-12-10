"""Body choreography for Chewy's standing poses, using the camp SVG geometry."""

import cmath
from dataclasses import dataclass
import math

from extra_tracks import new_clip, set_track


@dataclass(frozen=True)
class Step:
    x: float = 0
    lift: float = 0
    roll: float = 0       # Degrees around the outside toe.
    knee: float = 0        # Horizontal bend in artboard coordinates.
    knee_lift: float = 0


@dataclass(frozen=True)
class Pose:
    frame: int
    hip: tuple = (0, 0)
    lean: float = 0        # Torso rotation about the waist, in degrees.
    height: float = 1      # Torso foreshortening.
    head: float = 0        # Rotation relative to torso, in degrees.
    nod: float = 0         # Forward nod, foreshortened about the neck.
    lids: float = 1
    gaze: tuple = (0, 0)
    elbows: tuple = (0, 0) # Independent vertical offsets, hands stay on hips.
    left: Step = Step()
    right: Step = Step()


# Each clip starts from the shared SVG pose and returns to it. A planted foot
# keeps a fixed toe pivot even while the heel rises and falls.
GESTURES = {
    "Tiptoe": (False, [
        Pose(0),
        Pose(8, hip=(0, 7), height=.99, lids=.82, left=Step(knee=-5), right=Step(knee=5)),
        Pose(16, hip=(-2, -11), head=-1, gaze=(-3, -2), elbows=(-4, 0),
             left=Step(roll=-15), right=Step(roll=8)),
        Pose(24, hip=(0, -20), head=-2, gaze=(-5, -2), elbows=(-6, -3),
             left=Step(roll=-17), right=Step(roll=17)),
        Pose(34, hip=(3, -20), head=1, gaze=(5, -2), elbows=(-4, -5),
             left=Step(roll=-16), right=Step(roll=18)),
        Pose(42, hip=(2, -13), gaze=(3, 0), left=Step(roll=-12), right=Step(roll=14)),
        Pose(50, hip=(0, 3), height=.994, left=Step(knee=-3), right=Step(knee=3)),
        Pose(58),
    ]),
    "Hop": (False, [
        Pose(0),
        Pose(6, hip=(0, 17), height=.974, elbows=(4, 4), left=Step(knee=-9), right=Step(knee=9)),
        Pose(10, hip=(0, 49), height=.945, nod=.08, lids=.55, elbows=(10, 10),
             left=Step(knee=-26), right=Step(knee=26)),
        Pose(14, hip=(0, 5), height=.99, elbows=(-6, -6), left=Step(roll=-8), right=Step(roll=8)),
        Pose(19, hip=(0, -20), height=.991, elbows=(-16, -16), head=-1,
             left=Step(x=5, lift=70, roll=-8, knee=-30, knee_lift=26),
             right=Step(x=-5, lift=70, roll=8, knee=30, knee_lift=26)),
        Pose(23, hip=(0, -12), elbows=(-11, -11),
             left=Step(lift=43, roll=-4, knee=-18), right=Step(lift=43, roll=4, knee=18)),
        Pose(27, hip=(0, 15), elbows=(4, 4), left=Step(roll=-4, knee=-8), right=Step(roll=4, knee=8)),
        Pose(31, hip=(0, 39), height=.968, nod=.04, lids=.72, elbows=(8, 8),
             left=Step(knee=-21), right=Step(knee=21)),
        Pose(38, hip=(0, -4), elbows=(-2, -2)), Pose(44),
    ]),
    "SwayDance": (True, [
        Pose(0),
        Pose(6, hip=(-11, 9), lean=2.4, head=-3, elbows=(-8, 6),
             left=Step(knee=-11), right=Step(roll=8, knee=4)),
        Pose(12, hip=(-21, 0), lean=4, height=.985, head=-5, gaze=(4, 0), elbows=(-15, 10),
             left=Step(knee=-6), right=Step(x=-3, lift=8, roll=15, knee=11)),
        Pose(18, hip=(-14, 12), lean=1.4, head=-1, elbows=(-7, 5),
             left=Step(knee=-15), right=Step(roll=5, knee=8)),
        Pose(24, hip=(0, -3), height=.994, head=-1, elbows=(2, -2)),
        Pose(30, hip=(11, 9), lean=-2, head=3, elbows=(6, -8),
             left=Step(roll=-8, knee=-4), right=Step(knee=11)),
        Pose(36, hip=(19, 0), lean=-3.2, height=.985, head=5, gaze=(-4, 0), elbows=(10, -15),
             left=Step(x=3, lift=8, roll=-15, knee=-11), right=Step(knee=6)),
        Pose(42, hip=(12, 12), lean=-1.4, head=1, elbows=(5, -7),
             left=Step(roll=-5, knee=-8), right=Step(knee=15)),
        Pose(48),
    ]),
    "Bow": (False, [
        Pose(0), Pose(7, hip=(-1, -4), head=-1.2, gaze=(2, 0)),
        Pose(17, hip=(-6, 8), lean=2.4, height=.96, head=3, nod=.11,
             lids=.86, gaze=(2, 4), elbows=(3, 3), left=Step(knee=-6), right=Step(knee=5)),
        Pose(28, hip=(-9, 19), lean=5.2, height=.89, head=8, nod=.13,
             lids=.14, gaze=(0, 5), elbows=(7, 7), left=Step(knee=-8), right=Step(knee=8)),
        Pose(37, hip=(-9, 19), lean=5.2, height=.89, head=8, nod=.13,
             lids=.14, gaze=(0, 5), elbows=(7, 7), left=Step(knee=-8), right=Step(knee=8)),
        Pose(46, hip=(-4, 6), lean=1.8, height=.964, head=3, nod=.08, lids=.8, gaze=(0, 2)),
        Pose(54, hip=(0, -3), head=-1), Pose(62),
    ]),
    "March": (True, [
        Pose(0),
        Pose(4, hip=(7, 5), lean=-1, head=.5, elbows=(-5, 5),
             left=Step(x=3, lift=23, roll=-3, knee=-13), right=Step(knee=4)),
        Pose(10, hip=(15, -5), lean=-2.6, head=2, elbows=(-16, 13),
             left=Step(x=18, lift=102, roll=-8, knee=-31, knee_lift=39), right=Step(knee=4)),
        Pose(15, hip=(9, 1), lean=-1.3, head=1, elbows=(-8, 7),
             left=Step(x=9, lift=50, roll=-3, knee=-16, knee_lift=19)),
        Pose(20, hip=(0, 7), height=.99, left=Step(knee=-6), right=Step(knee=6)),
        Pose(24, hip=(-7, 5), lean=1, head=-.5, elbows=(5, -5),
             right=Step(x=-3, lift=23, roll=3, knee=13), left=Step(knee=-4)),
        Pose(30, hip=(-15, -5), lean=2.6, head=-2, elbows=(13, -16),
             right=Step(x=-18, lift=102, roll=8, knee=31, knee_lift=39), left=Step(knee=-4)),
        Pose(35, hip=(-9, 1), lean=1.3, head=-1, elbows=(7, -8),
             right=Step(x=-9, lift=50, roll=3, knee=16, knee_lift=19)),
        Pose(40),
    ]),
}


def _position(node):
    return complex(float(node.get("x", 0)), float(node.get("y", 0)))


def _handle(vertex, direction):
    return _position(vertex) + cmath.rect(float(vertex.get(direction+"Distance", 0)),
                                           float(vertex.get(direction+"Rotation", 0)))


def _write_curve_vertex(vertex, point, incoming, outgoing):
    vertex.attrib.update(x=str(point.real), y=str(point.imag))
    for direction, handle in (("in", incoming), ("out", outgoing)):
        vector = handle - point
        vertex.set(direction+"Distance", str(abs(vector)))
        vertex.set(direction+"Rotation", str(cmath.phase(vector)))


def _split_knees(path, add):
    # Subdivide the authored cubics exactly. This adds a knee to each edge of
    # each leg while preserving the source silhouette in every standing clip.
    vertices = list(path)
    for index in (1, 3, 5, 7):
        v, w = vertices[index:index+2]
        p, a, b, q = _position(v), _handle(v, "out"), _handle(w, "in"), _position(w)
        pa, ab, bq = (p+a)/2, (a+b)/2, (b+q)/2
        mid_in, mid_out = (pa+ab)/2, (ab+bq)/2
        knee = add(path, "CubicDetachedVertex")
        path.remove(knee)
        path.insert(list(path).index(w), knee)
        _write_curve_vertex(v, p, _handle(v, "in"), pa)
        _write_curve_vertex(w, q, bq, _handle(w, "out"))
        _write_curve_vertex(knee, (mid_in+mid_out)/2, mid_in, mid_out)


def _sole_outline(path):
    # A rounded toe rolls onto a different point of the outline as the heel
    # rises. The cubic sampling error is well below the width of the ink.
    vertices = list(path)
    outline = []
    for v, w in zip(vertices, vertices[1:] + vertices[:1]):
        p, a, b, q = _position(v), _handle(v, "out"), _handle(w, "in"), _position(w)
        for i in range(32):
            t = i / 32
            u = 1 - t
            outline.append(u**3*p + 3*u*u*t*a + 3*u*t*t*b + t**3*q)
    return outline


def _boot_transform(step, toe, outline):
    rotation = cmath.rect(1, math.radians(step.roll))
    # Coordinates relative to the toe keep the keyed translation small and
    # independent of angular interpolation between poses.
    rolled_floor = max((point * rotation).imag for point in outline)
    pivot = toe + complex(step.x, -step.lift - rolled_floor)
    return rotation, pivot


def _trouser_point(point, hip, step, toe, transform):
    weight = min(1, max(0, (point.imag - 650) / 244))
    rotation, pivot = transform
    offset = pivot - toe*rotation
    ankle = point*rotation + offset
    bend = math.sin(math.pi*weight)**2
    return (point + complex(*hip))*(1-weight) + ankle*weight + complex(step.knee, -step.knee_lift)*bend


def build_body_gestures(board, add):
    placement = board.find("Node[@name='Hero placement']")
    torso = placement.find("Node[@name='Breathing upper body']")
    head = torso.find("Node[@name='Head pivot']")
    gaze = head.find(".//Node[@name='Reference gaze']")
    trousers = placement.find("Shape[@name='Blue trousers']")
    pants_path = trousers.find("PointsPath")
    _split_knees(pants_path, add)
    shoes = {}
    for side in ("Left", "Right"):
        parts = [placement.find(f"Shape[@name='{side} {part}']") for part in
                 ("wrap lower", "wrap upper", "cuff", "boot")]
        outline = _sole_outline(parts[-1].find("PointsPath"))
        toe = max(outline, key=lambda p: p.imag)
        index = list(placement).index(parts[0])
        shoe = add(placement, "Node", name=side+" footwear", x=toe.real, y=toe.imag)
        drawing = add(shoe, "Node", name=side+" boot artwork", x=-toe.real, y=-toe.imag)
        placement.remove(shoe)
        placement.insert(index, shoe)
        for part in parts:
            placement.remove(part)
            drawing.append(part)
        shoes[side] = (shoe, toe, [point - toe for point in outline])

    waist = complex(256, 604)
    pos = _position(torso)
    for name, (loop, poses) in GESTURES.items():
        clip = new_clip(board, add, name, poses[-1].frame, loop=loop)

        def track(node, prop, values):
            values = list(values)
            if max(values) - min(values) > .00001:
                timing = "cubic" if name in ("Bow", "Tiptoe") else "linear"
                set_track(clip, add, node.get("id"), prop,
                          [(p.frame, v) for p, v in zip(poses, values)], interpolation=timing)

        def torso_offset(p):
            # Affine transform about the waist. All shirt, socket and hand
            # geometry remains together, including the alternate hand drawings.
            anchor = complex(waist.real, waist.imag*p.height)
            return pos + complex(*p.hip) + waist - anchor*cmath.rect(1, math.radians(p.lean))

        track(torso, "x", (torso_offset(p).real for p in poses))
        track(torso, "y", (torso_offset(p).imag for p in poses))
        track(torso, "scaleY", (p.height for p in poses))
        track(torso, "rotation", (math.radians(p.lean) for p in poses))
        track(head, "rotation", (math.radians(p.head) for p in poses))
        track(head, "scaleY", (1-p.nod for p in poses))
        track(head, "y", (_position(head).imag + 12*p.nod for p in poses))
        track(gaze, "x", (p.gaze[0] for p in poses))
        track(gaze, "y", (p.gaze[1] for p in poses))
        for eye in ("Left eye", "Right eye"):
            track(head.find(f".//Shape[@name='{eye}']"), "scaleY", (p.lids for p in poses))

        foot_poses = {}
        for i, (side, (shoe, toe, outline)) in enumerate(shoes.items()):
            steps = [p.left if i == 0 else p.right for p in poses]
            transforms = [_boot_transform(step, toe, outline) for step in steps]
            foot_poses[side] = transforms
            track(shoe, "rotation", (cmath.phase(r) for r, _ in transforms))
            track(shoe, "x", (z.real for _, z in transforms))
            track(shoe, "y", (z.imag for _, z in transforms))
            sleeve = torso.find(f"Shape[@name='{side} sleeve']/PointsPath")
            for index, weight in ((1,.45), (2,1), (3,1), (6,.8), (7,.45)):
                vertex = sleeve[index]
                track(vertex, "y", (_position(vertex).imag + weight*p.elbows[i] for p in poses))

        for vertex in pants_path:
            side = "Left" if _position(vertex).real < 255 else "Right"
            toe = shoes[side][1]
            records = []
            for pose, transform in zip(poses, foot_poses[side]):
                step = pose.left if side == "Left" else pose.right
                points = [q + _position(trousers) for q in
                          (_position(vertex), _handle(vertex, "in"), _handle(vertex, "out"))]
                z, inc, out = (_trouser_point(p, pose.hip, step, toe, transform) - _position(trousers) for p in points)
                records.append((z, inc-z, out-z))
            track(vertex, "x", (r[0].real for r in records))
            track(vertex, "y", (r[0].imag for r in records))
            for i, direction in ((1, "in"), (2, "out")):
                track(vertex, direction+"Distance", (abs(r[i]) for r in records))
                if abs(records[0][i]) > .0001:
                    angles = [cmath.phase(records[0][i])]
                    for r in records[1:]:
                        angle = cmath.phase(r[i])
                        angles.append(angles[-1] + (angle - angles[-1] + math.pi) % math.tau - math.pi)
                    track(vertex, direction+"Rotation", angles)
