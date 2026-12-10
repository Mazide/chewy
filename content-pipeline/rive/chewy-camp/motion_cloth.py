"""Animate two open SVG sleeve contours and carry their cuffs with the hands."""

from itertools import count
import cmath
import math
from xml.etree import ElementTree as ET


# Interior landmarks of each sleeve, in the video's 506 x 1060 coordinates.
# Along the outside of the arm, across the cuff, then back along the inside.
# Both ends stay attached to the very same shoulder and underarm in the SVG.
LEFT = {
    40: ((137,383),(39,427),(31,477),(88,517),(102,482),(71,465),(90,439)),
    41: ((142,382),(63,404),(30,429),(31,451),(55,458),(80,445),(105,430)),
    42: ((144,381),(85,401),(54,414),(38,427),(30,442),(34,451),(131,422)),
    43: ((149,378),(73,388),(61,369),(80,338),(57,319),(28,383),(54,422)),
    45: ((150,374),(94,365),(72,344),(96,287),(69,269),(42,335),(62,378)),
    48: ((157,368),(107,359),(83,340),(110,269),(80,251),(40,332),(72,386)),
    72: ((157,370),(107,361),(84,344),(110,273),(80,255),(41,337),(72,390)),
    82: ((154,369),(107,360),(83,342),(107,274),(80,255),(40,340),(70,389)),
    84: ((152,371),(100,373),(78,362),(108,294),(80,276),(40,354),(63,394)),
    86: ((156,374),(100,384),(78,379),(114,325),(88,304),(42,375),(56,411)),
    88: ((150,390),(100,427),(89,440),(124,388),(100,370),(45,445),(60,472)),
    90: ((187,374),(170,394),(154,414),(138,425),(122,403),(55,479),(73,502)),
    92: ((164,390),(112,433),(80,471),(69,507),(95,512),(148,456),(152,440)),
    93: ((155,395),(91,461),(82,521),(167,478),(155,452),(108,477),(136,459)),
    94: ((150,398),(86,478),(90,524),(188,493),(173,461),(125,489),(143,456)),
    96: ((161,385),(102,468),(86,522),(196,510),(179,480),(130,500),(141,466)),
    98: ((163,383),(115,455),(104,528),(214,532),(207,498),(148,506),(152,465)),
    102: ((166,380),(132,455),(126,527),(241,546),(236,510),(165,510),(165,471)),
    120: ((175,380),(140,453),(128,524),(238,545),(234,507),(159,506),(164,459)),
}

RIGHT = {
    84: ((383,389),(472,449),(480,494),(404,558),(391,525),(441,486),(419,448)),
    86: ((381,389),(469,449),(477,504),(391,561),(381,528),(433,488),(413,447)),
    88: ((373,388),(449,453),(461,504),(374,554),(370,522),(416,492),(396,448)),
    90: ((365,383),(434,457),(449,504),(358,561),(355,525),(407,506),(390,458)),
    92: ((365,382),(422,452),(439,515),(340,560),(341,524),(396,509),(383,450)),
    94: ((361,381),(405,453),(424,518),(319,554),(327,521),(378,509),(373,456)),
    96: ((361,381),(395,451),(409,530),(303,547),(315,513),(369,512),(361,458)),
    98: ((360,381),(388,448),(397,528),(282,527),(298,491),(355,502),(354,451)),
    102: ((357,379),(382,446),(382,514),(261,500),(275,466),(345,483),(348,449)),
    120: ((358,380),(383,448),(383,521),(260,512),(273,477),(345,489),(347,450)),
}

# A folded forearm hides the cuff against the upper sleeve in these poses.
# The hand remains at the observed wrist while the temporary silhouette follows
# the outside of the whole bent elbow. Angles point from the wrist to the fingers.
FOLDED_WRISTS = {
    41: (81,458,-12), 42: (71,416,-48), 43: (69,329,-64),
    86: (100,313,-62), 88: (111,374,-61), 90: (133,411,-55),
    92: (151,431,-40), 93: (165,454,-35), 94: (177,476,-32),
}


def _open_curve(points, cuff=(4, 5)):
    """Return tangent handles, with corners at the two ends of the cuff seam."""
    def unit(z):
        return z / abs(z) if z else 0j

    vertices = []
    for i, point in enumerate(points):
        prev = point - points[max(0, i - 1)]
        following = points[min(len(points) - 1, i + 1)] - point
        tangent = unit(unit(prev) + unit(following))
        incoming = -tangent * min(abs(prev) * .37, abs(following) * .63) if following else -prev * .3
        outgoing = tangent * min(abs(following) * .37, abs(prev) * .63) if prev else following * .3
        if cuff and i == cuff[0]:
            incoming = -prev * .32
            outgoing = following * .33
        if cuff and i == cuff[1]:
            incoming = -prev * .33
            outgoing = following * .32
        vertices.append((point, incoming, outgoing))
    return vertices


def _angle(raw, previous):
    return previous + (raw - previous + math.pi) % math.tau - math.pi


def apply_cloth(root):
    board = root.find("Artboard")
    gesture = board.find("LinearAnimation[@name='ReferenceGesture']")
    rest = board.find("LinearAnimation[@name='Rest']")
    by_id = {e.get("id"): e for e in root.iter() if e.get("id")}
    namespace = 1 + max(int(i.split(":")[0]) for i in by_id)
    seq = count(1)

    def add(parent, tag, **attrs):
        return ET.SubElement(parent, tag, id=f"{namespace}:{next(seq)}",
                             **{key: str(value) for key, value in attrs.items()})

    def remove_tracks(ids):
        for anim in (rest, gesture):
            for item in list(anim):
                if item.get("objectId") in ids:
                    anim.remove(item)

    def key(target, prop, frames, values):
        if max(values) - min(values) < .00001:
            return
        for anim, times, vals in ((rest, [0], values[:1]), (gesture, frames, values)):
            keyed = anim.find(f"KeyedObject[@objectId='{target.get('id')}']")
            if keyed is None:
                keyed = add(anim, "KeyedObject", objectId=target.get("id"))
            track = add(keyed, "KeyedProperty", property=prop)
            for t, value in zip(times, vals):
                add(track, "KeyFrameDouble", frame=t, value=f"{value:.7f}", interpolationType="linear")

    def show(target, switches):
        target.set("opacity", str(switches[0][1]))
        for clip, changes in ((rest, switches[:1]), (gesture, switches)):
            keyed = add(clip, "KeyedObject", objectId=target.get("id"))
            prop = add(keyed, "KeyedProperty", property="opacity")
            for frame, active in changes:
                add(prop, "KeyFrameDouble", frame=frame, value=active, interpolationType="hold")

    def folded_cloth(sleeve, anchor, rest_wrist, initial, poses, anchors):
        # Under severe foreshortening the reference overlaps one length of
        # sleeve with the other. Two paths form one silhouette: ink underneath
        # both fabric fills. Neither cap draws a line across the elbow.
        upper = by_id["5:10"]
        group = add(upper, "Node", name="Folded left sleeve")
        rules = add(group, "DrawRules")
        target = add(rules, "DrawTarget", drawableId="190:1", placementValue="before")
        rules.set("drawTargetId", target.get("id"))
        switches = [(0, 0), (39, 1), (45, 0), (86, 1), (97, 0)]
        show(group, switches)
        show(sleeve, [(t, 1 - active) for t, active in switches])
        # The bezier ribbon joins the real Rive hand socket. Its two cuff
        # endpoints never lerp away from a rotating hand between video frames.
        elbow_at = {
            38:(64,475), 40:(48,461), 41:(43,447), 42:(44,432),
            43:(45,389), 45:(58,355), 84:(60,365), 86:(57,388),
            88:(62,452), 90:(74,484), 92:(85,495), 93:(94,506),
            94:(101,514), 96:(105,520), 98:(121,524),
        }
        pose_rows = {}
        for (frame, _), (x, y, angle) in zip(poses.items(), anchors):
            if frame not in elbow_at:
                continue
            elbow = complex(*elbow_at[frame]) + complex(1, 6.5)
            shoulder, underarm = initial[0][0], initial[-1][0]
            mid = (shoulder + underarm) / 2
            d = (elbow - mid) / abs(elbow - mid)
            n = 1j*d
            radius = 20
            outer, end, inner = elbow + n*radius, elbow + d*radius, elbow - n*radius
            # The upper shoulder edge stays on the same anatomical side as
            # the arm swings past vertical; its fabric rolls outward from the neck.
            bicep = _open_curve([shoulder, shoulder*.5+outer*.5+n*11, outer, end, inner,
                                 underarm*.5+inner*.5+n*4, underarm], cuff=None)
            # The cuff runs a little under the hand outline; the skin covers
            # the end of the material, exactly as in the original PNG.
            a, b = (initial[i][0] - rest_wrist + complex(2, .8) for i in (4, 5))
            e = (elbow - complex(x, y)) * cmath.rect(1, -angle)
            c = (a+b)/2
            forward = (c-e)/abs(c-e)
            across = 1j*forward
            if (across.conjugate()*(a-b)).real < 0:
                across = -across
            fore = _open_curve([a, e + across*radius, e - forward*radius,
                                e - across*radius, b], cuff=None)
            pose_rows[frame] = (bicep, fore)
        frames = list(pose_rows)
        # Rive siblings draw in reverse order. The open shoulder seam receives
        # no stroke; the foreground cuff closes underneath the hand.
        for paint in ("Fill", "Stroke"):
            for index, name in enumerate(("Upper arm", "Forearm")):
                parent = group
                if index == 1:
                    parent = add(group, "Node", name="Cuff " + paint.lower())
                    add(parent, "TranslationConstraint", targetId=anchor.get("id"))
                    add(parent, "RotationConstraint", targetId=anchor.get("id"))
                shape = add(parent, "Shape", name=f"{name} {paint.lower()}")
                path = add(shape, "PointsPath", isClosed=str(index == 1).lower())
                curves = [row[index] for row in pose_rows.values()]
                for vs in zip(*curves):
                    coord, inc, out = vs[0]
                    vertex = add(path, "CubicDetachedVertex", x=coord.real, y=coord.imag,
                                 inDistance=abs(inc), inRotation=cmath.phase(inc),
                                 outDistance=abs(out), outRotation=cmath.phase(out))
                    for prop, vals in (("x", [v[0].real for v in vs]),
                                       ("y", [v[0].imag for v in vs])):
                        key(vertex, prop, frames, vals)
                    for j, handle in ((1, "in"), (2, "out")):
                        distances = [abs(v[j]) for v in vs]
                        angles = [cmath.phase(vs[0][j])]
                        for v in vs[1:]:
                            angles.append(_angle(cmath.phase(v[j]), angles[-1]) if abs(v[j]) else angles[-1])
                        key(vertex, handle+"Distance", frames, distances)
                        key(vertex, handle+"Rotation", frames, angles)
                color = sleeve.find(paint + "/SolidColor").get("colorValue")
                # Overpainting erases the inner half of a centred stroke.
                style = add(shape, paint, **({"thickness": 6.5, "cap":"round", "join":"round"}
                                             if paint == "Stroke" else {}))
                add(style, "SolidColor", colorValue=color)

    # The old two separate bone-local shapes had visible elbow caps.
    for bone, segment in (("94:1012", "94:1066"), ("94:1013", "94:1091")):
        piece = by_id[segment]
        remove_tracks({e.get("id") for e in piece.iter()})
        by_id[bone].remove(piece)

    for side, samples, sleeve_id, arm_id, fore_id, wrist_id in (
        ("left", LEFT, "9:14026", "94:1012", "94:1013", "94:1014"),
        ("right", RIGHT, "9:14014", "94:1262", "94:1263", "94:1264"),
    ):
        sleeve, arm, fore, wrist = (by_id[i] for i in (sleeve_id, arm_id, fore_id, wrist_id))
        remove_tracks({sleeve_id, arm_id, fore_id, wrist_id})
        rules = sleeve.find("DrawRules")
        # At the watch pose the sleeve covers both the shirt fill and the body
        # side ink. Hands are naturally in front of the ungrouped SVG clothing.
        by_id["94:1159"].set("placementValue", "after")
        for draw in rules.findall("DrawTarget"):
            if draw.get("placementValue") == "before":
                draw.set("drawableId", "190:1")
        vertices = [v for v in sleeve.find("PointsPath") if v.tag.endswith("Vertex")]
        if len(vertices) != 9:
            raise ValueError(f"{side} sleeve needs the nine open SVG landmarks")
        def polar(v, name):
            return cmath.rect(float(v.get(name + "Distance", 0)), float(v.get(name + "Rotation", 0)))
        initial = [(complex(float(v.get("x")), float(v.get("y"))), polar(v, "in"), polar(v, "out"))
                   for v in vertices]
        # Unchanged first keys are exact copies of the authored SVG, including
        # its curve handles. Positions below are in upper-body local space.
        poses = {0: initial, (38 if side == "left" else 82): initial}
        for frame, points in samples.items():
            landmarks = [initial[0][0], *(complex(x + 1, y + 6.5) for x, y in points), initial[-1][0]]
            poses[frame] = _open_curve(landmarks)

        frames = list(poses)
        for i, vertex in enumerate(vertices):
            curves = [pose[i] for pose in poses.values()]
            key(vertex, "x", frames, [v[0].real for v in curves])
            key(vertex, "y", frames, [v[0].imag for v in curves])
            for index, name in ((1, "in"), (2, "out")):
                distances = [abs(v[index]) for v in curves]
                angles = [float(vertex.get(name + "Rotation", 0))]
                for curve, distance in zip(curves[1:], distances[1:]):
                    angles.append(_angle(cmath.phase(curve[index]), angles[-1]) if distance else angles[-1])
                key(vertex, name + "Distance", frames, distances)
                key(vertex, name + "Rotation", frames, angles)

        # Place the bones on the elbow reference and the centre of the *same*
        # cuff as the cloth. The source has perspective shortening in the pose
        # at the watch; allowing the projected bone lengths to change preserves it.
        shoulder = complex(float(arm.get("x")), float(arm.get("y")))
        upper_angle = float(arm.get("rotation"))
        fore_angle = float(fore.get("rotation"))
        rest_hand_angle = upper_angle + fore_angle + float(wrist.get("rotation"))
        rest_elbow = shoulder + cmath.rect(float(arm.get("length")), upper_angle)
        rest_wrist = rest_elbow + cmath.rect(float(wrist.get("x")), upper_angle + fore_angle)
        rest_cuff = (initial[4][0] + initial[5][0]) / 2
        seam = cmath.phase(initial[5][0] - initial[4][0])
        anchor = add(by_id["5:10"], "Node", name=f"{side.title()} cuff attachment",
                     x=rest_wrist.real, y=rest_wrist.imag, rotation=rest_hand_angle)
        add(wrist, "TranslationConstraint", targetId=anchor.get("id"))
        add(wrist, "RotationConstraint", targetId=anchor.get("id"))
        anchors = []
        values = []
        for frame, pose in poses.items():
            contour = [vertex[0] for vertex in pose]
            rotation = cmath.phase(contour[5] - contour[4]) - seam
            cuff = (contour[4] + contour[5]) / 2
            hand = cuff + (rest_wrist - rest_cuff) * cmath.rect(1, rotation)
            if side == "left" and frame in FOLDED_WRISTS:
                x, y, heading = FOLDED_WRISTS[frame]
                hand = complex(x + 1, y + 6.5)
                rotation = math.radians(heading - 27)
            rotation = _angle(rotation + rest_hand_angle, anchors[-1][2] if anchors else rest_hand_angle)
            anchors.append((hand.real, hand.imag, rotation))
            elbow = rest_elbow if pose is initial else (contour[2] + contour[3] + contour[6] + contour[7]) / 4
            upper_angle = _angle(cmath.phase(elbow - shoulder), upper_angle)
            fore_angle = _angle(cmath.phase(hand - elbow) - upper_angle, fore_angle)
            wrist_angle = _angle(rotation - upper_angle - fore_angle,
                                 values[-1][4] if values else float(wrist.get("rotation")))
            values.append((upper_angle, abs(elbow - shoulder), fore_angle, abs(hand - elbow), wrist_angle))
        for i, prop in enumerate(("x", "y", "rotation")):
            key(anchor, prop, frames, [a[i] for a in anchors])
        for node, prop, column in ((arm, "rotation", 0), (arm, "length", 1),
                                   (fore, "rotation", 2), (fore, "length", 3),
                                   (wrist, "x", 3), (wrist, "rotation", 4)):
            key(node, prop, frames, [v[column] for v in values])

        if side == "left":
            folded_cloth(sleeve, anchor, rest_wrist, initial, poses, anchors)

    # Mutually exclusive drawings share a socket. Hold keys prevent two hand
    # outlines from showing during a change of grip.
    for poses in (
        [(0, "94:1015"), (41, "191:1"), (45, "94:1141"), (86, "191:1"), (98, "191:2")],
        [(0, "94:1265"), (92, "191:3")],
    ):
        for uid in dict.fromkeys(uid for _, uid in poses):
            remove_tracks({uid})
            show(by_id[uid], [(frame, int(uid == active)) for frame, active in poses])
    return root
