"""Head acting and two hand-to-face gestures on Chewy's existing SVG rig."""
from bisect import bisect_right
import cmath
import math

from extra_tracks import new_clip, set_track
from motion_cloth import _open_curve


# Each cue is (frame, head turn, pitch, side tilt in radians, body tilt in radians).
# Positive pitch brings the chin down. Both feet remain planted in these studies.
NOD = [(0, 0, 0, 0, 0), (5, 0, -.25, -.01, 0), (10, .04, 1, .018, .007),
       (15, .03, .77, .012, .004), (22, 0, -.30, -.009, -.003),
       (29, -.03, .66, .011, .005), (34, -.02, .43, .006, .002), (45, 0, 0, 0, 0)]
SHAKE = [(0, 0, 0, 0, 0), (5, .23, -.05, .016, .003), (12, -.96, .10, -.055, -.009),
         (19, .93, .13, .058, .009), (26, -.73, .08, -.042, -.006),
         (32, .39, .04, .028, .004), (37, -.12, 0, -.007, 0), (44, 0, 0, 0, 0)]
LOOK = [(0, 0, 0, 0, 0), (10, -.08, .05, -.012, 0), (24, -1, .18, -.072, -.016),
        (39, -.91, .28, -.060, -.012), (48, -.74, .12, -.049, -.008),
        (66, 1, -.15, .086, .020), (82, .95, -.12, .074, .012),
        (90, .84, .02, .056, .008), (104, 0, 0, 0, 0)]
LISTEN = [(0, 0, 0, 0, 0), (10, -.10, -.04, -.018, -.004),
          (26, -.41, .10, -.110, -.021), (39, -.60, .03, -.145, -.035),
          (49, -.52, .10, -.134, -.029), (58, -.58, .05, -.148, -.032),
          (68, -.22, .12, -.052, -.012), (80, 0, 0, 0, 0)]
SKY = [(0, 0, 0, 0, 0), (9, .12, .08, .012, .002), (23, .38, -.52, .043, .012),
       (38, .55, -.96, .067, .019), (51, .34, -1, .042, .015),
       (67, -.27, -.95, -.023, .002), (77, -.13, -.82, -.012, 0),
       (88, .10, -.25, .013, .004), (98, 0, 0, 0, 0)]


def head_acting(board, clip, add, cues, gaze, blinks):
    head = board.find(".//Node[@name='Head pivot']")
    upper = board.find(".//Node[@name='Breathing upper body']")
    eyes = board.find(".//Node[@name='Reference gaze']")
    smile = board.find(".//Shape[@name='Easy smile']")
    neck = board.find(".//Shape[@name='Face and neck']/PointsPath")
    pivot = complex(float(head.get('x')), float(head.get('y')))
    waist = complex(260, 600)
    waist_offset = complex(float(upper.get('x')), float(upper.get('y')))
    tracks = {}

    def pose(node, frame, **properties):
        for prop, value in properties.items():
            tracks.setdefault((node.get('id'), prop), []).append((frame, value))

    for f, turn, pitch, tilt, body_tilt in cues:
        shift = complex(turn * 9, pitch * 8)
        sx = 1 - .085 * abs(turn)
        sy = 1 - .125 * max(0, pitch) - .025 * max(0, -pitch)
        pose(head, f, x=pivot.real + shift.real, y=pivot.imag + shift.imag,
             rotation=tilt, scaleX=sx, scaleY=sy)
        body = waist_offset + waist - waist * cmath.rect(1, body_tilt)
        pose(upper, f, x=body.real, y=body.imag, rotation=body_tilt)
        pose(smile, f, x=22 * turn, y=12 * pitch)
        pose(eyes, f, x=24 * turn, y=13 * pitch)
        # The editable face contains the neck and the V neckline. Counter the
        # head pivot only at that attachment, keeping it sewn into the shirt.
        for v in neck:
            p = complex(float(v.get('x')), float(v.get('y')))
            pin = min(1, max(0, (p.imag - 328) / 38))
            if pin:
                q = (p - pivot - shift) * cmath.rect(1, -tilt)
                anchored = pivot + complex(q.real / sx, q.imag / sy)
                local = p + (anchored - p) * pin
                pose(v, f, x=local.real, y=local.imag)

    for (uid, prop), keys in tracks.items():
        if any(abs(v - keys[0][1]) > 1e-5 for _, v in keys):
            set_track(clip, add, uid, prop, keys, 'cubic')
    # Eyes lead each deliberate change of direction. Blink timing is separate.
    for axis, offset in zip(('x', 'y'), (1, 2)):
        if gaze:
            set_track(clip, add, eyes.get('id'), axis, [(f[0], f[offset]) for f in gaze], 'cubic')
    for eye in ('5:21', '5:22'):
        set_track(clip, add, eye, 'scaleY', blinks, 'linear')


def in_front_of_hair(board, clip, add, rules, reveal, hide):
    back = rules.find("DrawTarget[@placementValue='after']")
    hair = board.find(".//Shape[@name='Front golden hair']").get('id')
    front = next((t for t in rules.findall('DrawTarget') if t.get('drawableId') == hair
                  and t.get('placementValue') == 'before'), None)
    if front is None:
        front = add(rules, 'DrawTarget', drawableId=hair, placementValue='before')
    target = add(clip, 'KeyedObject', objectId=rules.get('id'))
    prop = add(target, 'KeyedProperty', propertyKey=121)
    for f, target_id in [(0, back.get('id')), (reveal, front.get('id')), (hide, back.get('id'))]:
        add(prop, 'KeyFrameId', frame=f, value=target_id, interpolationType='hold')


def arm_to_face(board, clip, add, holds, landmarks):
    # Use the verified lift off the hip, including its cuff, layering, and hand
    # changes. Shape a different endpoint for cupping the ear or shading the eyes.
    source = board.find("LinearAnimation[@name='CampIdle']")
    sleeve = board.find(".//Shape[@name='Left sleeve']")
    wrist = board.find(".//Node[@name='Left cuff attachment']")
    linked = [sleeve, wrist, board.find(".//RootBone[@name='Screen left upper arm']"),
              board.find(".//Node[@name='Folded left sleeve']")]
    targets = {n.get('id') for parent in linked for n in parent.iter()}
    path = [n for n in sleeve.find('PointsPath') if n.tag.endswith('Vertex')]
    world_to_body = complex(1, 6.5)
    points = [complex(x, y) + world_to_body for x, y in landmarks]
    overrides = {}
    for vertex, (p, incoming, outgoing) in zip(path, _open_curve(points)):
        values = dict(x=p.real, y=p.imag)
        for name, v in (('in', incoming), ('out', outgoing)):
            values[name + 'Distance'] = abs(v)
            if abs(v) > 1e-6:
                values[name + 'Rotation'] = cmath.phase(v)
        for prop, value in values.items():
            overrides[(vertex.get('id'), prop)] = value
    a, b = (complex(float(v.get('x')), float(v.get('y'))) for v in (path[4], path[5]))
    base_wrist = complex(float(wrist.get('x')), float(wrist.get('y')))
    rotation = cmath.phase((points[5] - points[4]) / (b - a))
    socket = (points[4] + points[5]) / 2 + (base_wrist - (a+b)/2) * cmath.rect(1, rotation)
    for prop, val in (('rotation', rotation), ('x', socket.real), ('y', socket.imag)):
        overrides[(wrist.get('id'), prop)] = val

    rise, peak, release, down, end = holds
    palm = board.find(".//Node[@name='Draft relaxed temple hand']/DrawRules")
    in_front_of_hair(board, clip, add, palm, rise+14, down+7)
    if clip.get('name') == 'WatchSky':
        in_front_of_hair(board, clip, add, sleeve.find('DrawRules'), rise+18, down+4)
    # Retain source frame 38–48 on both legs of the gesture. Use a fixed source
    # pose during the hold so the release follows the exact inverse lift.
    rows = [(0, 0, 0)]
    rows += [(rise + 2*i, 38+i, 0) for i in range(11)]
    rows += [(peak, 48, 1), (release, 48, 1)]
    rows += [(down + 2*i, 48-i, 0) for i in range(11)]
    rows += [(end, 0, 0)]
    nodes = {n.get('id'): n for n in board.iter() if n.get('id')}
    copied = set()

    for keyed in source.findall('KeyedObject'):
        uid = keyed.get('objectId')
        if uid not in targets:
            continue
        for prop in keyed:
            name = prop.get('property')
            key = (uid, name)
            if prop[0].tag != 'KeyFrameDouble':
                # Draw order remains at the rest target throughout this lift.
                continue
            copied.add(key)
            keys = [(int(k.get('frame')), float(k.get('value'))) for k in prop]
            times = [f for f, _ in keys]
            stop = overrides.get(key)
            held = prop[0].get('interpolationType') == 'hold'
            values = []
            for frame, sample, blend in rows:
                idx = max(0, bisect_right(times, sample) - 1)
                t, v = keys[idx]
                if not held and idx + 1 < len(keys):
                    nt, nv = keys[idx+1]
                    v += (nv-v) * max(0, (sample-t)/(nt-t))
                if stop is not None and blend:
                    delta = stop-v
                    if name in ('rotation', 'inRotation', 'outRotation'):
                        delta = (delta+math.pi) % math.tau-math.pi
                    v += blend*delta
                values.append((frame, v))
            if any(abs(v-values[0][1]) > 1e-7 for _, v in values):
                set_track(clip, add, uid, name, values, 'hold' if held else 'linear')
    for (uid, prop), stop in overrides.items():
        if (uid, prop) in copied:
            continue
        base = float(nodes[uid].get(prop, 0))
        if abs(base-stop) > 1e-5:
            set_track(clip, add, uid, prop,
                      [(0, base), (rise+20, base), (peak, stop), (release, stop), (down, base), (end, base)])


def build_expressions(board, add):
    definitions = [
        ('Nod', NOD, [], [(0,1),(7,1),(10,.40),(14,.85),(19,1),(27,1),(30,.65),(33,1),(45,1)]),
        ('ShakeHead', SHAKE, [], [(0,1),(7,1),(8,.23),(10,1),(34,1),(35,.45),(37,1),(44,1)]),
        ('LookAround', LOOK, [(0,0,0),(6,-21,-2),(23,-31,1),(41,-27,6),(47,17,-4),
                             (64,34,-6),(84,29,-4),(91,4,0),(104,0,0)],
         [(0,1),(41,1),(43,.17),(45,.16),(47,1),(89,1),(91,.3),(93,1),(104,1)]),
        ('Listen', LISTEN, [(0,0,0),(14,-9,-1),(27,-17,3),(42,-20,2),(56,-16,4),(67,-6,3),(80,0,0)],
         [(0,1),(20,1),(22,.2),(24,1),(40,.86),(57,.88),(66,1),(80,1)]),
        ('WatchSky', SKY, [(0,0,0),(8,6,-5),(21,16,-15),(37,18,-16),(51,7,-19),
                          (66,-11,-18),(77,-10,-16),(85,5,-8),(98,0,0)],
         [(0,1),(15,1),(17,.25),(19,1),(36,.72),(71,.77),(80,1),(98,1)]),
    ]
    for name, cues, gaze, blinks in definitions:
        clip = new_clip(board, add, name, cues[-1][0])
        head_acting(board, clip, add, cues, gaze, blinks)
        if name == 'Listen':
            arm_to_face(board, clip, add, (5, 35, 49, 58, 80),
                        [(216,367),(150,373),(100,361),(73,344),(77,299),
                         (47,281),(28,338),(66,389),(173,416)])
        if name == 'WatchSky':
            arm_to_face(board, clip, add, (9, 42, 65, 75, 98),
                        [(216,367),(151,349),(113,318),(94,289),(157,152),
                         (163,119),(51,256),(65,337),(173,416)])
