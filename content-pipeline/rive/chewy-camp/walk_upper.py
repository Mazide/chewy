"""Three-quarter walking upper body, with counter-swing and articulated wrists."""
import cmath
from dataclasses import dataclass
import math

from extra_body import _write_curve_vertex
from extra_tracks import set_track
from motion_cloth import _open_curve
from walk_legs import WALK_CYCLES, pelvis_at


INK = '24241B'
FABRIC = 'EFEACF'
SKIN = 'F2C9A3'
WAIST = complex(*WALK_CYCLES['pelvisPivot'])


@dataclass(frozen=True)
class Gait:
    lean: float
    torso_height: float
    head_tilt: float
    gaze_y: float
    upper: tuple
    fore: tuple


# Elbow and forearm directions are sampled independently, each eighth of a turn.
GAITS = {
    'Walk': Gait(2.3, 1, -1.8, 0, (-32, -31, -14, 7, 24, 21, 4, -17),
                 (-16, -23, -13, 11, 34, 37, 18, -2)),
    'BriskWalk': Gait(5.2, .99, -3.6, -3, (-37, -34, -15, 11, 26, 12, 1, -21),
                      (-14, -23, -5, 30, 54, 46, 26, 8)),
    'SneakWalk': Gait(7.3, .925, -2.5, 6, (-52, -48, -33, -15, -8, -12, -22, -39),
                      (0, 1, 18, 52, 78, 72, 50, 24)),
}

# Each study uses the same cuff seat. The far hand is turned away from the viewer.
# The outlines carry the thumb, the palm and the tips; the open lines mark only folds.
HANDS = {
    'Walk': (
        'M -14 -2 C -15 5 -18 13 -17 19 C -19 25 -20 34 -19 38 C -18 41 -16 42 -14 39 C -14 46 -11 49 -8 45 C -7 51 -3 52 0 47 C 2 51 6 48 8 43 C 10 39 11 32 12 27 C 15 25 15 31 18 32 C 21 33 23 29 21 24 C 20 17 17 12 15 8 C 14 5 15 1 14 -2 C 7 -3 -6 -3 -14 -2 Z',
        ['M -14 39 C -14 35 -12 31 -11 28', 'M -8 45 C -7 39 -5 34 -4 31',
         'M 0 47 C 1 41 3 36 4 33']),
    'BriskWalk': (
        'M -14 -2 C -15 3 -19 8 -20 14 C -22 19 -20 24 -17 25 C -17 29 -14 31 -10 30 C -9 34 -5 36 -1 34 C 2 37 8 35 10 32 C 13 33 18 30 19 26 C 22 18 19 13 15 10 C 13 7 13 2 14 -2 C 8 -4 -6 -4 -14 -2 Z',
        ['M -17 25 C -16 20 -13 18 -10 17', 'M -10 30 C -9 25 -6 22 -3 21',
         'M 17 17 C 13 17 9 20 6 23 C 5 25 8 27 11 26']),
    'SneakWalk': (
        'M -14 -2 C -14 5 -19 10 -20 17 C -22 21 -26 28 -25 32 C -24 35 -20 32 -17 29 C -18 34 -23 40 -21 43 C -19 46 -12 37 -10 34 C -13 41 -15 48 -12 49 C -8 51 -5 42 -2 38 C -4 45 -5 52 -1 52 C 3 52 7 37 10 31 C 12 27 14 24 16 23 C 18 21 19 26 20 29 C 22 32 25 30 25 27 C 24 21 21 15 18 12 C 14 8 14 2 14 -2 C 8 -4 -7 -4 -14 -2 Z',
        ['M -17 29 C -14 25 -13 23 -11 21', 'M 11 28 C 12 24 14 21 17 20']),
}


def paint(add, shape, fill, width):
    if fill:
        add(add(shape, 'Fill'), 'SolidColor', colorValue='FF'+fill)
    if width:
        add(add(shape, 'Stroke', thickness=width, cap='round', join='round'),
            'SolidColor', colorValue='FF'+INK)


def drawing(add, parent, name, path_data, fill=None, width=3.6):
    from author import read_contour
    shape = add(parent, 'Shape', name=name)
    vertices, closed = read_contour(path_data)
    path = add(shape, 'PointsPath', isClosed=str(closed).lower())
    for point, incoming, outgoing in vertices:
        v = add(path, 'CubicDetachedVertex')
        _write_curve_vertex(v, *(complex(*p) for p in (point, incoming, outgoing)))
    paint(add, shape, fill, width)
    return shape


def make_arm(add, parent, near):
    side = 'Near' if near else 'Far'
    group = add(parent, 'Node', name=side+' walking arm', opacity=0)
    wrist = add(group, 'Node', name=side+' walking wrist')
    hands = {}
    for name, (outline, folds) in HANDS.items():
        hand = add(wrist, 'Node', name=f'{side} {name} hand', opacity=0)
        for i, line in enumerate(folds):
            drawing(add, hand, f'{side} finger crease {i+1}', line, width=2.2)
        drawing(add, hand, side+' hand silhouette', outline, SKIN if near else 'E5BE99', 3.4)
        hands[name] = hand
    sleeve = add(group, 'Shape', name=side+' walking sleeve')
    path = add(sleeve, 'PointsPath', isClosed='false')
    vertices = [add(path, 'CubicDetachedVertex') for _ in range(9)]
    paint(add, sleeve, FABRIC if near else 'DFDCC0', 3.6)
    return group, wrist, hands, vertices


def make_tunic(add, upper):
    tunic = add(upper, 'Node', name='Walking tunic', opacity=0)
    drawing(add, tunic, 'Near hem fold', 'M 191 599 C 199 610 209 614 216 615', width=2.9)
    drawing(add, tunic, 'Far hem fold', 'M 337 594 C 331 606 324 610 315 614', width=2.7)
    drawing(add, tunic, 'Walking tunic body',
            'M 218 373 C 238 369 270 365 304 372 C 325 374 338 382 346 397 '
            'C 352 411 355 434 350 455 C 345 492 365 542 371 581 '
            'C 374 601 361 611 349 614 C 338 617 325 616 315 614 '
            'C 290 629 241 627 216 615 C 197 618 176 617 164 608 '
            'C 149 598 150 579 154 560 C 166 524 171 476 168 438 '
            'C 164 409 174 383 197 377 C 202 375 211 374 218 373 Z', FABRIC)
    return tunic


def sample(values, phase):
    # Periodic cubic interpolation preserves the asymmetry and the continuous
    # velocity across the seam, including the wrist's delayed reversal.
    t = (phase % 1)*len(values)
    i = int(t)
    t -= i
    a,b,c,d = (values[(i+j) % len(values)] for j in (-1,0,1,2))
    return b + .5*t*((c-a)+t*((2*a-5*b+4*c-d)+t*(3*b-a-3*c+d)))


def arm_pose(near, name, style, phase):
    # The shoulder and sleeve are seated on the three-quarter tunic. Both
    # elbows swing on the same eight phases as the newly articulated legs.
    phase += 0 if near else .5
    swing = -math.cos(math.tau*phase)
    facing = -1 if near else 1
    shoulder = complex(190, 395) if near else complex(305, 396)
    shoulder += complex(2.4*swing, -1.4*swing)
    upper_angle = math.radians(sample(style.upper, phase))
    fore_angle = math.radians(sample(style.fore, phase))
    if not near:
        # The far shoulder recedes in three-quarter view. Its backswing follows
        # the far side of the broad tunic before the fingers clear the back hem.
        behind = (1 - swing) / 2
        upper_angle -= math.radians(20 * behind)
        fore_angle -= math.radians(29 * behind)
        shoulder -= 6 * behind
    humerus = complex(math.sin(upper_angle), math.cos(upper_angle)) * (120 if near else 114)
    forearm = complex(math.sin(fore_angle), math.cos(fore_angle)) * (106 if near else 97)
    elbow = shoulder + humerus
    cuff = elbow + forearm
    u, v = humerus / abs(humerus), forearm / abs(forearm)
    nu, nv = -1j*u*facing, -1j*v*facing
    normal = (nu + nv) / abs(nu + nv)
    cap = complex(159 if near else 335, 392 if near else 402) + complex(2*swing, 0)
    outer_seam = complex(218, 374) if near else complex(295, 380)
    underarm = complex(196 if near else 311, 416 if near else 421)
    radius = 22 if near else 19
    cuff_radius = 14 if near else 12.5
    points = [outer_seam, cap, shoulder + humerus*.52 + nu*(radius+1),
              elbow + normal*radius, cuff + nv*cuff_radius, cuff - nv*cuff_radius,
              elbow - normal*(radius-2), shoulder + humerus*.37 - nu*radius, underarm]
    delayed_angle = math.radians(sample(style.fore, phase-.055))
    wrist_angle = -fore_angle + .32*(fore_angle-delayed_angle)
    wrist_angle += math.radians(5 if name == 'SneakWalk' else 2)
    return _open_curve(points), cuff, wrist_angle


def add_walk_upper(board, add):
    upper = board.find(".//Node[@name='Breathing upper body']")
    head = upper.find("Node[@name='Head pivot']")
    gaze = head.find(".//Node[@name='Reference gaze']")
    mouth = head.find(".//Shape[@name='Easy smile']")
    near_eye = head.find(".//Shape[@name='Left eye']")
    far_eye = head.find(".//Shape[@name='Right eye']")
    front_hair = head.find(".//Shape[@name='Front golden hair']")
    face = head.find(".//Shape[@name='Face and neck']")
    head_art = head.find("Node[@name='Head geometry']")
    ear = add(head_art, 'Node', name='Walking near ear', opacity=0)
    head_art.remove(ear)
    head_art.insert(list(head_art).index(face), ear)
    drawing(add, ear, 'Near ear fold', 'M 143 226 C 145 222 151 225 153 230', width=2.1)
    drawing(add, ear, 'Near cheek and ear',
            'M 161 218 C 151 212 141 212 138 221 C 134 232 141 246 149 251 '
            'C 153 253 158 254 163 251', 'F3CBA5', 3.5)
    arms = [make_arm(add, upper, near) for near in (True, False)]
    tunic = make_tunic(add, upper)
    # Siblings at the beginning of RML are drawn in front. Both arm roots stay
    # below the head, and the near hand can cross the shirt and its hem.
    for offset, group in enumerate((arms[0][0], tunic, arms[1][0]), 1):
        upper.remove(group)
        upper.insert(list(upper).index(head)+offset, group)
    hide = [upper.find(f"Shape[@name='{name}']") for name in
            ('Left sleeve', 'Right sleeve', 'Linen shirt', 'Shirt hem right',
             'Shirt hem left', 'shirt-side-and-hem')]
    hide += [upper.find(f".//Node[@name='Screen {side} wrist']") for side in ('left','right')]
    for name, style in GAITS.items():
        clip = board.find(f"LinearAnimation[@name='{name}']")
        duration = int(clip.get('duration'))
        for node in hide:
            set_track(clip, add, node.get('id'), 'opacity', [(0, 0)], 'hold')
        for group in [ear, tunic, *(arm[0] for arm in arms), *(arm[2][name] for arm in arms)]:
            set_track(clip, add, group.get('id'), 'opacity', [(0, 1)], 'hold')
        series = {}
        for frame in range(0, duration+1, 2):
            phase = frame/duration if frame != duration else 0
            angle = math.tau*phase
            shoulder_swing = -math.cos(angle)
            bounce = math.cos(2*angle-.55)
            dx, dy = pelvis_at(name, phase)
            def record(node, **values):
                for prop, val in values.items():
                    series.setdefault((node.get('id'), prop), []).append((frame, val))

            # Keep the same waistband origin as the leg rig while pitching the
            # chest into the stride. A crouch shortens the upper body from here.
            tilt = math.radians(style.lean + .80*shoulder_swing + .35*bounce)
            sx, sy = .94, style.torso_height
            origin = complex(dx-1, dy-6.5) + WAIST - complex(WAIST.real*sx, WAIST.imag*sy)*cmath.rect(1,tilt)
            record(upper, x=origin.real, y=origin.imag, scaleX=sx, scaleY=sy, rotation=tilt)
            head_tilt = math.radians(style.head_tilt - .65*shoulder_swing + .6*bounce)
            # Turn the features and far eye away from the viewer. The near cheek
            # and longer left fringe stay visible while the shoulders alternate.
            pivot = complex(260, 346)
            head_shift = complex(10+1.5*shoulder_swing, (6 if name=='SneakWalk' else 0)+1.5*bounce)
            head_width, head_height = .925, .98
            record(head, x=pivot.real+head_shift.real, y=pivot.imag+head_shift.imag,
                   scaleX=head_width, scaleY=head_height, rotation=head_tilt)
            record(gaze, x=39+1.7*shoulder_swing, y=style.gaze_y-.8*bounce)
            record(near_eye, x=203, scaleX=1.03, scaleY=.78 if name=='SneakWalk' else 1)
            record(far_eye, x=309, y=216, scaleX=.66, scaleY=.74 if name=='SneakWalk' else .94)
            record(mouth, x=55+shoulder_swing, y=style.gaze_y*.44, scaleX=.91)
            # The near cheek turns into view beneath the shifted hair part. Keep
            # the collar seated on the tunic while the jaw moves over it.
            for vertex in face.find('PointsPath'):
                p = complex(float(vertex.get('x')), float(vertex.get('y')))
                if p.imag > 320:
                    pin = min(1, max(0, (p.imag-328)/38))
                    q = (p-pivot-head_shift)*cmath.rect(1,-head_tilt)
                    anchored = pivot + complex(q.real/head_width, q.imag/head_height)
                    pos = p+(anchored-p)*pin
                else:
                    pos = p + (15 if p.real<200 else 10)
                record(vertex, x=pos.real, y=pos.imag)
            # Yaw shifts the swept part across the forehead; the far locks show
            # a narrower silhouette while the near side exposes the ear.
            hair_points = front_hair.find('PointsPath')
            for index, displacement in ((9,-9),(12,-7),(13,-5),(18,8),(19,13),
                                        (20,22),(21,15),(22,15),(23,9),(24,8),(25,7)):
                vertex = hair_points[index]
                record(vertex, x=float(vertex.get('x')) + displacement)
            record(front_hair, x=3+1.4*math.sin(2*angle-.55), y=1.6*math.sin(2*angle-.8))
            for near, (group, wrist, hands, vertices) in zip((True,False), arms):
                curve, cuff, hand_angle = arm_pose(near, name, style, phase)
                for v, (point, inc, out) in zip(vertices, curve):
                    record(v, x=point.real, y=point.imag)
                    for k, handle in (('in',inc),('out',out)):
                        record(v, **{k+'Distance':abs(handle), k+'Rotation':cmath.phase(handle)})
                hand_scale = 1 if near else .88
                record(wrist, x=cuff.real, y=cuff.imag, rotation=hand_angle,
                       scaleX=hand_scale if near else -hand_scale, scaleY=hand_scale)
        for (uid, prop), values in series.items():
            if prop.endswith('Rotation'):
                wrapped = [values[0]]
                for f, r in values[1:]:
                    prev = wrapped[-1][1]
                    wrapped.append((f, prev+(r-prev+math.pi)%math.tau-math.pi))
                values = wrapped
            if max(v for _,v in values)-min(v for _,v in values)<1e-6:
                values = values[:1]
            set_track(clip, add, uid, prop, values)
