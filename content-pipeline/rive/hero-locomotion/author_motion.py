"""Regenerate ChewyMotion RML from vector landmarks. No runtime SVG or frames."""

import json
import math
import re
import subprocess
import sys
import xml.etree.ElementTree as ET
from copy import deepcopy
from itertools import pairwise
from pathlib import Path

import numpy as np
from scipy.interpolate import CubicSpline
from svgpathtools import Path as Curve
from svgpathtools import parse_path, parse_transform

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "camp-svg-idles"))
sys.path.insert(0, str(HERE.parent / "hero-vector-reference"))
from author import convert, reduced, rive
from author_vector import packed
from vector_utils import el, ellipse

root = el("Rive", version=1, kind="fragment")
board = el(
    "Artboard",
    name="ChewyMotion",
    id="0:1",
    width=3200,
    height=2300,
    styleId="0:5",
    defaultStateMachineId="0:7",
    viewModelId="0:40",
    viewModelInstanceId="0:41",
)
root.append(board)
board.append(el("LayoutComponentStyle", id="0:5", name="Chewy stage"))
machine = ET.SubElement(board, "StateMachine", name="ChewyMotion", id="0:7")
vm = ET.SubElement(
    root, "ViewModel", id="0:40", name="ChewyMotion", defaultInstanceId="0:41"
)
instance = el("ViewModelInstance", id="0:41", name="Default", exports="true")
identity = rive.identity


def animation(name, frames=1, loop=False):
    return ET.SubElement(
        board,
        "LinearAnimation",
        name=name,
        fps="60",
        duration=str(frames),
        loopValue="loop" if loop else "oneShot",
    )


def layer(name, animations, duration=0):
    prop = ET.SubElement(vm, "ViewModelPropertyNumber", name=name)
    instance.append(
        el(
            "ViewModelInstanceNumber",
            viewModelPropertyId=identity(prop),
            propertyValue=0,
        )
    )
    graph = ET.SubElement(machine, "StateMachineLayer", name=name)
    any_state = ET.SubElement(graph, "AnyState", x="0", y="-160")
    graph.append(el("ExitState", x=200, y=-160))
    entry = ET.SubElement(graph, "EntryState", x="0", y="100")
    for i, anim in enumerate(animations):
        if isinstance(anim, tuple):
            heading = ET.SubElement(vm, "ViewModelPropertyNumber", name="heading")
            instance.append(
                el(
                    "ViewModelInstanceNumber",
                    viewModelPropertyId=identity(heading),
                    propertyValue=0,
                )
            )
            state = el("BlendState1DViewModel", x=220 + i * 240, y=100)
            value = ET.SubElement(state, "BindablePropertyNumber")
            value.append(
                el(
                    "DataBindContext",
                    sourcePathIds="0:40-" + identity(heading),
                    propertyKey=636,
                )
            )
            for direction, clip in enumerate(anim):
                state.append(
                    el(
                        "BlendAnimation1D",
                        animationId=identity(clip),
                        value=100 * direction,
                    )
                )
        else:
            state = el(
                "AnimationState", animationId=identity(anim), x=220 + i * 240, y=100
            )
        graph.append(state)
        if not i:
            entry.append(el("StateTransition", stateToId=identity(state)))
        edge = el("StateTransition", stateToId=identity(state), duration=duration)
        any_state.append(edge)
        condition = ET.SubElement(edge, "TransitionViewModelCondition", opValue="equal")
        compare = ET.SubElement(condition, "TransitionPropertyViewModelComparator")
        value = ET.SubElement(compare, "BindablePropertyNumber")
        value.append(
            el(
                "DataBindContext",
                sourcePathIds="0:40-" + identity(prop),
                propertyKey=636,
            )
        )
        condition.append(el("TransitionValueNumberComparator", value=i))


def visibility(name, choices):
    animations = []
    for key in choices:
        anim = animation(name + " " + key)
        animations.append(anim)
        for other, nodes in choices.items():
            for node in nodes:
                rive.fixed(anim, node, "opacity", int(key == other))
    layer(name, animations)


def prepare(svg, section):
    obj = ET.fromstring(svg)
    node = obj.find(f".//g[@data-layer='{section}']")
    for defs in list(node.iter("defs")):
        node.remove(defs)
    if section == "bottom":
        # Separate the trailing leg so its outline disappears behind the shin
        # instead of crossing the near trouser leg at mid-stride.
        if node[0].tag == "path":
            segments = list(parse_path(node[0].get("d")))
            b = segments[7].end
            far = el("path", d=Curve(*segments[5:8]).d() + "Z")
            node[0].set(
                "d",
                Curve(*segments[:5]).d()
                + f"L{b.real} {b.imag} "
                + "Q"
                + Curve(*segments[8:]).d().split("Q", 1)[1]
                + "Z",
            )
            node.insert(0, far)
        else:
            near = node[0][1]
            node[0].remove(near)
            node.insert(2, near)
    if section == "top":
        # The still drawing hides a pointed seam behind the upper arm.
        # Pull it underneath the shoulder before the sleeve starts swinging.
        node[2].set(
            "d",
            re.sub(
                r"L[.0-9]+ [.0-9]+Q[.0-9]+ [.0-9]+ ([.0-9]+ [.0-9]+)Z$",
                r"L295 646Q313 613 \1Z",
                node[2].get("d"),
            ),
        )
    for item in node.iter():
        if item.tag == "circle":
            item.tag = "ellipse"
            item.set("rx", item.get("r"))
            item.set("ry", item.get("r"))
        if item.tag == "rect":
            x, y, w, h = [float(item.get(k)) for k in ("x", "y", "width", "height")]
            item.tag = "path"
            item.set("d", f"M{x} {y}h{w}v{h}h{-w}Z")
        if item.tag == "path" and section in ("bottom", "top"):
            # Extra anchors on long trouser contours let the knee bend smoothly.
            segments = []
            for seg in parse_path(item.get("d")):
                if (
                    section == "bottom"
                    and abs(seg.end.imag - seg.start.imag) > 140
                    and seg.start.imag > 900
                ) or (
                    section == "top"
                    and item in (node[0], node[{7: 5, 8: 6, 12: 9}[len(node)]])
                ):
                    segments.extend(seg.cropped(i / 4, (i + 1) / 4) for i in range(4))
                else:
                    segments.append(seg)
            for a, b in pairwise(segments):
                if abs(a.end - b.start) < 1e-5:
                    b.start = a.end
            if abs(segments[-1].end - segments[0].start) < 1e-5:
                segments[-1].end = segments[0].start
            item.set("d", Curve(*segments).d())
    parent = {c: p for p in obj.iter() for c in p}
    matrix = np.eye(3)
    p = node
    while p in parent:
        p = parent[p]
        if p.get("transform"):
            matrix = parse_transform(p.get("transform")) @ matrix
    return convert(node, matrix, section, {"stroke": "#24241b", "stroke-width": "7"})


def vertices(node):
    return list(node.iter("CubicDetachedVertex"))


front, turn, back = (
    animation("Front"),
    animation("Look right", 40),
    animation("Look ahead", 40),
)
layer("view", [front, turn, back])


def artwork(source, section, name):
    poses = [prepare(svg, section) for svg in source]
    master = poses[0]
    master.set("name", name)
    points = [vertices(p) for p in poses]
    assert len(set(map(len, points))) == 1, (name, list(map(len, points)))
    for row in zip(*points):
        for prop in (
            "x",
            "y",
            "inDistance",
            "outDistance",
            "inRotation",
            "outRotation",
        ):
            angles = prop.endswith("Rotation")
            values = [float(v.get(prop)) for v in row]
            if angles:
                values = list(np.unwrap(values))
            tol = 0.015 if angles else 0.45
            if max(values) - min(values) < tol:
                continue
            keys = reduced([(4 * i, v) for i, v in enumerate(values)], tol)
            rive.fixed(front, row[0], prop, values[0])
            rive.keys(turn, row[0], prop, keys)
            rive.keys(back, row[0], prop, [(40 - f, v) for f, v in reversed(keys)])
    return master


bones = {}


def chain(parent, names, x, y, lengths, angle):
    for i, (name, length) in enumerate(zip(names, lengths)):
        bone = (
            el("Bone", name=name, length=length)
            if i
            else el("RootBone", name=name, x=x, y=y, length=length, rotation=angle)
        )
        parent.append(bone)
        bones[name] = (bone, x, y, angle)
        parent = bone
        x += length * math.cos(angle)
        y += length * math.sin(angle)


def bind(node, names, weight, along=False):
    for path in node.iter("PointsPath"):
        for i, v in enumerate(list(path)):
            x, y = float(v.get("x")), float(v.get("y"))

            def influence(side, v=v, i=i, x=x, y=y):
                a, d = float(v.get(side + "Rotation")), float(v.get(side + "Distance"))
                if along:
                    return packed(weight(i + (1 if side == "out" else -1) / 3))
                return packed(weight(x + d * math.cos(a), y + d * math.sin(a)))

            pv, pi = packed(weight(i) if along else weight(x, y))
            iv, ii = influence("in")
            ov, oi = influence("out")
            v.append(
                el(
                    "CubicWeight",
                    values=pv,
                    indices=pi,
                    inValues=iv,
                    inIndices=ii,
                    outValues=ov,
                    outIndices=oi,
                )
            )
        skin = ET.SubElement(path, "Skin", name="Cloth binding", tx="0", ty="0")
        for name in names:
            b, x, y, a = bones[name]
            skin.append(
                el(
                    "Tendon",
                    boneId=identity(b),
                    name=name + " bind",
                    tx=x,
                    ty=y,
                    xx=math.cos(a),
                    xy=math.sin(a),
                    yx=-math.sin(a),
                    yy=math.cos(a),
                )
            )


def ramp(v):
    return min(1, max(0, v))


def trouser_weights(i, near):
    # Match the inner and outer knee landmarks at the same curve fraction.
    j = i - 1 if near else i
    u = min(j, 9 - j)
    leg = ramp((u + 0.05) / 1.26)
    knee = ramp((u - 1.14) / 0.69)
    shin = ramp((u - 2.1) / 0.72)
    foot = ramp((u - 3.06) / 0.78)
    weights = [0] * 9
    side = 1 if near else 5
    weights[0] = 1 - leg
    weights[side : side + 4] = [leg - knee, shin - foot, foot, knee - shin]
    return weights


def leg_weights(x, y, influence=1):
    w = [0] * 9
    side = 1 if x < 395 else 5
    leg = influence * ramp((y - 1110) / 115)
    knee = influence * ramp((y - 1225) / 72)
    shin = influence * ramp((y - 1335) / 74)
    foot = influence * ramp((y - 1420) / 90)
    w[0] = 1 - leg
    w[side : side + 4] = [leg - knee, shin - foot, foot, knee - shin]
    return w


art = json.loads(subprocess.check_output(["node", str(HERE / "art.cjs")]))
actor = el("Node", name="Ground", x=55, y=96)
placement = el("Node", name="Travel")
board.insert(1, placement)
placement.append(actor)
for axis, key in [("x", 13), ("y", 14)]:
    prop = el("ViewModelPropertyNumber", name="travel" + axis.upper())
    vm.append(prop)
    instance.append(
        el(
            "ViewModelInstanceNumber",
            viewModelPropertyId=identity(prop),
            propertyValue=0,
        )
    )
    placement.append(
        el("DataBindContext", sourcePathIds="0:40-" + identity(prop), propertyKey=key)
    )
chain(actor, ["Spine", "Neck"], 408, 1030, [445, 235], -math.pi / 2)
blink = el("Bone", name="Eyelids", length=20)
bones["Neck"][0].set("length", "0")
gaze = el("Bone", name="Gaze", length=235)
bones["Neck"][0].append(gaze)
gaze.append(blink)
bones["Eyelids"] = (blink, 408, 350, -math.pi / 2)
# The tips follow a beat behind the skull, with the hairline pinned.
hair = el("Bone", name="Tufts", length=390)
bones["Neck"][0].append(hair)
bones["Tufts"] = (hair, 408, 585, -math.pi / 2)
legs = ["Spine"]
for side, x in [("Near", 312), ("Far", 507)]:
    names = [side + " " + key for key in ("hip", "knee", "ankle")]
    legs.extend([*names, side + " kneecap"])
    chain(actor, names, x, 1080, [213, 229, 125], math.pi / 2)

    # The middle contour turns at half the knee angle, preserving its width
    # even at maximum flexion. The kneecap shares the shin's pivot.
    joint = el("Bone", name=side + " kneecap", length=45)
    bones[names[0]][0].append(joint)
    bones[side + " kneecap"] = (joint, x, 1293, math.pi / 2)

arms = ["Spine"]
for side, sx, ex in [("Near", 286, 166), ("Far", 507, 643)]:
    names = [side + " shoulder", side + " elbow"]
    arms.extend(names)
    chain(
        actor, names, sx, 656, [math.hypot(ex - sx, 141), 130], math.atan2(141, ex - sx)
    )


def sleeve(i):
    # Both sleeve edges run across the elbow. Interpolate along the seam
    # rather than by image height so the same vertices flex in both views.
    k = min(i, 20 - i)
    arm = ramp(k / 2.5)
    wrist = ramp((k - 1.2) / 6.6)
    return [1 - arm, arm - wrist, wrist]


def fist(x, y):
    return [0, 0, 1]


def bind_shirt(top):
    for part in top:
        n = int(part.get("name").split()[-1])
        if 3 <= n <= {7: 4, 8: 5, 12: 8}[len(top)]:
            bind(part, ["Spine"], lambda x, y: [1])
        elif n == {7: 7, 8: 8, 12: 11}[len(top)]:
            # The tiny inner crease belongs to the resting sleeve.
            part.set("opacity", "0")
            continue
        elif n <= 2:
            bind(part, ["Spine", *arms[3:]], sleeve if n == 1 else fist, along=n == 1)
        elif n == 12:
            for path in part.findall("PointsPath"):
                x = float(path[0].get("x"))
                # Cuffs share a shape but are attached to opposite wrists.
                wrapper = el("Shape")
                wrapper.append(path)
                bind(wrapper, ["Spine", *(arms[1:3] if x < 410 else arms[3:])], fist)
        else:
            main = n == {7: 6, 8: 7, 12: 10}[len(top)]
            bind(part, ["Spine", *arms[1:3]], sleeve if main else fist, along=main)


tops, bottoms, kits, far_arms = [], [], {}, []
for name, source in art["outfits"].items():
    top = artwork(source, "top", name + " shirt")
    bottom = artwork(source, "bottom", name + " trousers and shoes")
    bind_shirt(top)

    if name == "winter":
        # The far cuff must pass behind the abdomen with its sleeve.
        cuffs = top[0]
        far = cuffs.findall("PointsPath")[1]
        cuffs.remove(far)
        cuff = el("Shape", name="Far cuff")
        cuff.append(far)
        cuff.extend(
            deepcopy(paint) for paint in cuffs if paint.tag in ("Fill", "Stroke")
        )
        top.insert(len(top) - 2, cuff)
    # Shoes are rigid, including their toes when they extend across the midline.
    for i, part in enumerate(bottom):
        if i == 0 or i == (3 if name == "summer" else 2):
            bind(part, ["Near ankle" if not i else "Far ankle"], lambda x, y: [1])
        else:
            if name == "ranger" and i == 1:
                # The patch and button sit on the thigh, above the knee.
                for panel in part:
                    if panel.tag == "Node":
                        bind(panel, ["Near hip"], lambda x, y: [1])
                    else:
                        bind(panel, ["Spine"], lambda x, y: [1])
            elif name != "summer" and i in (3, 4):
                bind(
                    part,
                    legs,
                    lambda j, near=i == 3: trouser_weights(j, near),
                    along=True,
                )
            else:
                if name == "summer" and i == 1:
                    # Limit the pull on the shared shorts seam as the legs cross.
                    bind(part, legs, lambda x, y: leg_weights(x, y, 0.32))
                    continue
                bind(part, legs, leg_weights)
    tops.append(top)
    bottoms.append(bottom)
    behind = el("Node", name=name + " far sleeve")
    for part in list(top):
        if part.get("name") in ("Far cuff", "top 1", "top 2"):
            top.remove(part)
            behind.append(part)
    far_arms.append(behind)
    kits[name] = [top, bottom, behind]
visibility("outfit", kits)

head = artwork(art["outfits"]["classic"], "head", "Face and hair")
# Eye paths have their own local blink pivot, while gaze lives in the view layer.
eyes = next(n for n in head.findall("Node") if n.get("name") == "head 4")
hats = {"none": []}
for name, source in art["hats"].items():
    hat = artwork(source, "hat", name)
    hats[name] = [hat]
    bind(hat, ["Neck"], lambda x, y: [1])
    actor.insert(0, hat)
visibility("hat", hats)
for part in head:
    if part.get("name") == "head 3":

        def hair_weight(x, y):
            w = 0.92 * ramp((277 - y) / 160) + 0.38 * ramp((y - 345) / 130)
            return [1 - w, w]

        bind(part, ["Neck", "Tufts"], hair_weight)
    else:
        bind(part, ["Eyelids" if part is eyes else "Neck"], lambda x, y: [1])
actor.extend(tops + [head] + bottoms + far_arms)
# A soft contact patch belongs to the character, independent of the location.
for width, height, opacity in [(536, 56, 0.16), (620, 76, 0.09), (702, 96, 0.055)]:
    patch = ellipse("Ground contact", 419, 1741, width, height, "100D09")
    patch.set("opacity", str(opacity))
    actor.append(patch)

idle = animation("Breathe", 216, True)
walk = (animation("Approach", 60, True), animation("Stride", 60, True))
bound = animation("Bound", 48, True)
layer("gait", [idle, walk, bound], 235)


def cycle(target, prop, rest, approach, step):
    for anim, n, fn in [
        (idle, 216, rest),
        (walk[0], 60, approach),
        (walk[1], 60, step),
    ]:
        key_cycle(target, prop, anim, n, fn)


def key_cycle(target, prop, anim, n, fn):
    # Contact, passing, lift and recoil. Derivatives preserve momentum at
    # each key and keep the loop tangent continuous across the seam.
    frames = [round(i * n / 12) for i in range(13)]
    if n == 60 and target.endswith(("hip", "knee", "ankle")):
        frames = sorted([*frames, 27, 57])
    values = [fn(i * math.tau / n) for i in frames]
    obj = el("KeyedObject", objectId=identity(bones[target][0]))
    anim.append(obj)
    lane = ET.SubElement(obj, "KeyedProperty", property=prop)

    def slope(i, frames=frames, n=n, fn=fn):
        a = frames[i] * math.tau / n
        return (fn(a + 0.001) - fn(a - 0.001)) / 0.002

    for i, (f, y) in enumerate(zip(frames, values)):
        key = el("KeyFrameDouble", frame=f, value=round(y, 6))
        lane.append(key)
        if i == len(frames) - 1 or abs(values[i + 1] - y) < 0.00001:
            continue
        scale = (frames[i + 1] - f) * math.tau / (3 * n * (values[i + 1] - y))
        key.set("interpolationType", "cubic")
        key.append(
            el(
                "CubicEaseInterpolator",
                x1=0.333333,
                x2=0.666667,
                y1=ramp(slope(i) * scale),
                y2=1 - ramp(slope(i + 1) * scale),
            )
        )


sin, cos, half = math.sin, math.cos, math.pi / 2


# Original walk poses, one full left/right cycle in radians.
def track(*samples):
    curve = CubicSpline(
        np.linspace(0, math.tau, len(samples) + 1),
        [*samples, samples[0]],
        bc_type="periodic",
    )
    return lambda t: float(curve(t))


# Long reach, quick passing pose, then a small toe-up before landing.
bounce = track(8, 28, 11, -17, -25, -13, 8, 28, 11, -17, -25, -13)
arm_arc = track(0.9, 1, 0.81, 0.28, -0.35, -0.77, -0.9, -1, -0.81, -0.28, 0.35, 0.77)
shoe_height = track(0, 0, 0, 0, 0, 0, 0, 0.47, 1.04, 1.02, 0.78, 0.39)
shoe_angle = track(0, 0, 0, 0, 0, 0, 0, 0.25, 0.39, 0.13, -0.21, -0.32)
reach = track(1, 2 / 3, 1 / 3, 0, -1 / 3, -2 / 3, -1, -1.07, -0.88, -0.31, 0.76, 1.15)
fold = track(0.015, 0.15, 0.18, 0.09, 0.04, 0.02, 0.05, 0.52, 0.83, 0.65, 0.2, 0.03)


cycle(
    "Spine",
    "y",
    lambda t: 1030 - 9 * sin(t),
    lambda t: 1034 + 0.85 * bounce(t),
    lambda t: 1034 + bounce(t),
)
cycle(
    "Spine",
    "x",
    lambda t: 408 + 5 * sin(t),
    lambda t: 408 - 27 * sin(t - 0.17),
    lambda t: 445 - 18 * sin(t),
)
cycle(
    "Spine",
    "rotation",
    lambda t: -half + 0.009 * sin(t),
    lambda t: -half + 0.032 * sin(t - 0.32),
    lambda t: -half - 0.034 + 0.024 * sin(t - 0.32),
)
cycle(
    "Neck",
    "rotation",
    lambda t: 0.029 * sin(t - 0.8),
    lambda t: -0.052 * sin(t - 0.22) + 0.024 * cos(2 * t - 2),
    lambda t: 0.245 - 0.026 * sin(t - 0.4) + 0.013 * sin(2 * t - 1.4),
)


cycle(
    "Tufts",
    "rotation",
    lambda t: 0.009 * sin(2 * t),
    lambda t: 0.026 * sin(2 * t - 1.8),
    lambda t: 0.035 * sin(2 * t - 1.9),
)
cycle(
    "Tufts",
    "scaleX",
    lambda t: 1 + 0.007 * sin(2 * t),
    lambda t: 1 + 0.028 * cos(2 * t - 1),
    lambda t: 1 + 0.033 * cos(2 * t - 1.3),
)


# The planted shoe follows the inverse of the travel path exactly.
def stride(t):
    phase = (t / math.tau) % 1
    if phase <= 0.5:
        return 1 - 4 * phase, 0
    return reach(t), max(0, shoe_height(t))


def animate_side(side, offset):
    sign = 1 if side == "Near" else -1
    shoulder = side + " shoulder"
    rest = bones[shoulder][3]

    def swing(t):
        return arm_arc(t + offset)

    cycle(
        shoulder,
        "rotation",
        lambda t: rest + 0.012 * sin(t),
        lambda t: half + sign * 0.34 + 0.105 * swing(t),
        lambda t: half + sign * 0.06 + 0.49 * swing(t) - 0.10 * max(0, -swing(t)),
    )
    cycle(
        shoulder,
        "y",
        lambda t: 656 - 7 * sin(t),
        lambda t: 686 + 0.86 * bounce(t - 0.12),
        lambda t: 707 + 0.97 * bounce(t - 0.06),
    )
    cycle(
        side + " elbow",
        "rotation",
        lambda t: 0,
        lambda t: sign * 0.98 + 0.10 * cos(t + offset - 1.1),
        lambda t: (
            sign * 1.48
            + 0.08 * sin(t + offset - 0.35)
            - 0.09
            - 0.07 * max(0, -swing(t)) ** 2
        ),
    )

    sx = bones[shoulder][1]
    cycle(
        shoulder,
        "x",
        lambda t: sx,
        lambda t: sx - 20 * sin(t - 0.2),
        lambda t: sx + 32 - 12 * sin(t - 0.12) - sign * 23 * cos(t - 0.31),
    )

    def leg(t, diagonal):
        travel, lift = stride(t + offset)
        # In projection the boots begin at different lateral offsets in each view.
        center = (420 + 5 * sign) if diagonal else (408 - 109 * sign - sign * 24 * lift)
        bind_x = (
            (258 if sign == 1 else 548) if diagonal else (225 if sign == 1 else 593)
        )
        hip_x = bones[side + " hip"][1]
        dx = center - bind_x + ((150 * travel) if diagonal else -13 * sin(t))
        dy = (14 if diagonal else 23) * travel - (100 if diagonal else 104) * lift
        knee = fold(t + offset) if diagonal else 0.05 + 0.22 * lift
        roll = shoe_angle(t + offset) if diagonal and lift > 0 else sign * 0.25 * lift
        tilt = roll + (0.20 if diagonal and sign == -1 else 0)
        heel = 218
        if diagonal:
            # Rock around the toe on push-off and the heel on landing.
            dy -= max(96 * roll, -36 * roll) * (1 - min(lift, 1))
        # Keep the belt above the standing ankle as the other foot lifts.
        shift = 37 + 67 * sign - 18 * sin(t) if diagonal else -24 * sin(t - 0.17)
        dx -= shift
        dx += (bind_x - hip_x) * (1 - cos(tilt)) + heel * sin(tilt)
        # Solve the two-link chain for the projected stride. Position the hip
        # so the same foot remains planted while the pelvis rocks above it.
        a = 213 + 229 * cos(knee)
        b = 229 * sin(knee)
        angle = -math.asin(dx / math.hypot(a, b)) - math.atan2(b, a)
        shin = angle + knee
        x = hip_x + shift
        y = (
            1080
            + dy
            + 442
            - 213 * cos(angle)
            - 229 * cos(shin)
            - (bind_x - hip_x) * sin(tilt)
            + heel * (1 - cos(tilt))
        )
        return half + angle, knee, tilt - shin, x, y, knee / 2

    for index, (part, prop, rest_angle) in enumerate(
        [
            ("hip", "rotation", half),
            ("knee", "rotation", 0),
            ("ankle", "rotation", 0),
            ("hip", "x", bones[side + " hip"][1]),
            ("hip", "y", 1080),
            ("kneecap", "rotation", 0),
        ]
    ):
        cycle(
            side + " " + part,
            prop,
            lambda t, value=rest_angle: value,
            lambda t, i=index: leg(t, False)[i],
            lambda t, i=index: leg(t, True)[i],
        )


animate_side("Near", 0)
animate_side("Far", math.pi)


# Keep the trailing heel up while the thigh already swings forward.
# Absolute angles let the lower leg lag independently of the upper leg.
rise = track(0, 26, 19, -5, -39, -58, 0, 26, 19, -5, -39, -58)
thigh = track(
    -0.34, -0.37, -0.25, -0.02, 0.18, 0.25, 0.24, 0.13, -0.05, -0.31, -0.55, -0.52
)
calf = track(-0.24, 0.08, 0.39, 0.60, 0.7, 0.96, 1.23, 1.31, 1.21, 0.92, 0.42, -0.17)
boot = track(-0.1, 0, 0, 0.12, 0.38, 0.55, 0.59, 0.64, 0.68, 0.55, 0.32, -0.16)
# Compress the stance leg before the toe leaves the ground.
# Each boot has a different projected sole and ankle offset.
near_settle = track(-3, -43, -39, -14, -5, -2, 0, 0, 0, -8, -9, -7)
far_settle = track(3, -33, -16, 14, -5, -2, 0, 0, 0, 0, 12, 0)
plant = track(0, 10, 15, 11, 3, 0, 0, 0, 0, 0, 0, 0)
pendulum = track(
    0.4, 0.46, 0.38, 0.20, -0.04, -0.28, -0.4, -0.46, -0.38, -0.2, 0.04, 0.28
)


def running(target, prop, fn):
    key_cycle(target, prop, bound, 48, fn)


running("Spine", "y", lambda t: 1062 + rise(t))
running("Spine", "x", lambda t: 449 - 13 * sin(t))
running("Spine", "rotation", lambda t: -half + 0.052 + 0.025 * sin(t - 0.5))
running(
    "Neck", "rotation", lambda t: 0.18 - 0.025 * sin(t - 0.7) + 0.025 * cos(2 * t - 1.6)
)
running("Tufts", "rotation", lambda t: 0.066 * sin(2 * t - 1.5))
running("Tufts", "scaleX", lambda t: 1 + 0.055 * cos(2 * t - 1.8))


def run_side(side, sign, offset):
    shoulder = side + " shoulder"
    sx = bones[shoulder][1]
    running(shoulder, "x", lambda t: sx + 60 - 14 * sin(t) - sign * 14 * cos(t))
    running(shoulder, "y", lambda t: 715 + 0.96 * rise(t - 0.11))
    running(shoulder, "rotation", lambda t: half + sign * 0.05 + pendulum(t + offset))
    running(
        side + " elbow",
        "rotation",
        lambda t: sign * 1.42 - 0.14 + 0.13 * sin(t + offset - 0.65),
    )

    def pose(t):
        u = t + offset
        a, b = thigh(u) - sign * 0.115, calf(u) - sign * 0.075
        tilt = boot(u) + (0.21 if sign < 0 else 0)
        x = 410 - 46 * sign - 10 * sin(t) + 60 * max(0, -cos(u)) ** 2
        x += sign * plant(u)
        settle = near_settle if sign == 1 else far_settle
        y = 1094 + rise(t) + 10 * sign + settle(u)
        return half + a, b - a, tilt - b, x, y, (b - a) / 2

    for i, (part, prop) in enumerate(
        [
            ("hip", "rotation"),
            ("knee", "rotation"),
            ("ankle", "rotation"),
            ("hip", "x"),
            ("hip", "y"),
            ("kneecap", "rotation"),
        ]
    ):
        running(side + " " + part, prop, lambda t, j=i: pose(t)[j])


run_side("Near", 1, 0)
run_side("Far", -1, math.pi)


# A glance precedes a small tilt and settles independently of breathing.
# The eye and neck offsets are separate from the walk's rotational tracks.
blinks = animation("Blink", 483, True)
for target, k in [(gaze, 1), (blink, -1)]:
    rive.keys(
        blinks,
        target,
        "rotation",
        [
            (f, k * x / 235)
            for f, x in [
                (0, 0),
                (84, 0),
                (92, 15),
                (148, 15),
                (155, 0),
                (286, 0),
                (296, -13),
                (324, -13),
                (330, 0),
                (483, 0),
            ]
        ],
    )
rive.keys(
    blinks,
    bones["Spine"][0],
    "length",
    [
        (0, 445),
        (92, 445),
        (113, 455),
        (149, 455),
        (174, 445),
        (297, 445),
        (312, 439),
        (340, 445),
        (483, 445),
    ],
)
rive.keys(
    blinks,
    blink,
    "scaleX",
    [
        (0, 1),
        (82, 1),
        (86, 0.08),
        (88, 0.08),
        (93, 1),
        (257, 1),
        (261, 0.06),
        (264, 0.06),
        (269, 1),
        (372, 1),
        (376, 0.08),
        (378, 0.08),
        (383, 1),
        (483, 1),
    ],
)
blink_layer = ET.SubElement(machine, "StateMachineLayer", name="Eyes")
blink_layer.append(el("AnyState", x=0, y=-160))
blink_layer.append(el("ExitState", x=240, y=-160))
state = el("AnimationState", x=240, y=0, animationId=identity(blinks))
ET.SubElement(blink_layer, "EntryState", x="0", y="0").append(
    el("StateTransition", stateToId=identity(state))
)
blink_layer.append(state)
vm.append(instance)
for n in root.iter():
    if n is not root:
        identity(n)
ET.indent(root)
(HERE / "scene.rml").write_text(ET.tostring(root, encoding="unicode") + "\n")
