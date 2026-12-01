"""Editable sagittal walking rig: fixed thigh/shin, rolling sole and a flexible boot shaft."""

from bisect import bisect_right
import cmath
from functools import lru_cache
import json
import math
from pathlib import Path

from extra_tracks import new_clip, set_track


WALK_CYCLES = json.loads(Path(__file__).with_name("walk_cycles.json").read_text())
THIGH, SHIN = 173., 166.
# The actual ankle is only 35 units above the standing sole. The high cloth cuff
# follows the tibia, not the rigid foot. Both hips sit inside the same profile seat.
HIP = (248+646j, 256+638j)
FLOOR = (1014., 1005.)
SIZE = (1., .965)
SOLE = (-24+2j, -27+16j, -25+28j, -19+33j, 9+35j, 46+35j, 66+33j,
        78+29j, 81+24j, 78+18j, 68+13j, 49+10j, 32+4j, 17-7j)


def _smooth(t):
    t = max(0., min(1., t))
    return t*t*(3-2*t)


def _unit(v):
    return v / abs(v) if v else 0j


def _curve(points, closed=False, corners=()):
    curves = []
    for i, point in enumerate(points):
        prev = point - (points[i-1] if i or closed else point)
        nxt = (points[(i+1)%len(points)] if i+1<len(points) or closed else point) - point
        tangent = _unit(_unit(prev)+_unit(nxt))
        inc = -tangent*min(abs(prev)*.34,abs(nxt)*.64) if nxt else -prev*.32
        out = tangent*min(abs(nxt)*.34,abs(prev)*.64) if prev else nxt*.32
        if i in corners:
            inc, out = -prev*.22, nxt*.22
        curves.append((point, inc, out))
    return curves


def _boot_outline(up):
    front, cuff = 1j*up, 78*up
    return [cuff-23*front+up, cuff-26*front-5*up, cuff-21*front-16*up,
            24*up-19*front, *SOLE, 26*up+18*front,
            cuff+18*front-17*up, cuff+24*front-10*up, cuff+25*front+up,
            cuff+18*front+3*up, cuff+8*front-3*up, cuff-13*front-3*up]


def _sole_samples():
    curve = _curve(_boot_outline(-1j), closed=True)
    contour = []
    for i in range(4, 4+len(SOLE)-1):
        p, _, out = curve[i]
        q, inc, _ = curve[i+1]
        for j in range(25):
            t=j/24
            u=1-t
            contour.append(u**3*p+3*u*u*t*(p+out)+3*u*t*t*(q+inc)+t**3*q)
    return contour


GROUND_CONTOUR = _sole_samples()


@lru_cache(maxsize=None)
def _depth(angle):
    rot = cmath.rect(1, angle)
    return max((p*rot).imag for p in GROUND_CONTOUR)


def _rolling_arc():
    angles = [math.radians(i/2) for i in range(-48, 105)]
    distance = [0.]
    for a,b in zip(angles,angles[1:]):
        distance.append(distance[-1]+(b-a)*(_depth(a)+_depth(b))/2)
    return angles, distance


ROCK_ANGLES, ROCK_ARC = _rolling_arc()


def _arc(angle):
    i = min(len(ROCK_ANGLES)-2, max(0, bisect_right(ROCK_ANGLES, angle)-1))
    t = (angle-ROCK_ANGLES[i])/(ROCK_ANGLES[i+1]-ROCK_ANGLES[i])
    return ROCK_ARC[i]+t*(ROCK_ARC[i+1]-ROCK_ARC[i])


def _flexion(name, phase):
    # Ordinary walking follows the timing of the OpenSim gait2392 walk1 trial:
    # loading flexion, extended late stance, swing flexion, then heel strike.
    points = WALK_CYCLES["cycles"][name]["kneeFlexion"]
    n = len(points)-1
    pos = (phase%1)*n
    i, t = int(pos), pos%1
    a,b,c,d = (points[j%n] for j in (i-1,i,i+1,i+2))
    value = b + .5*t*((c-a)+t*((2*a-5*b+4*c-d)+t*(3*b-a-3*c+d)))
    return math.radians(max(min(b,c), min(max(b,c),value)))


def _landing(cfg, phase):
    return math.radians(cfg["heelStrike"]*(1-_smooth(phase/.095)))


def _ground_foot(name, phase, leg, angle):
    cfg = WALK_CYCLES["cycles"][name]
    stride, stance = cfg["stride"], cfg["stanceFraction"]
    swing = (phase-stance)/(1-stance)
    # At contact the heel is ahead. During stance a material point of the sole
    # travels left with the world, including the rolling portions of the sole.
    x = HIP[leg].real+cfg["strikeLead"] + stride*(_smooth(swing)-phase)
    x += SIZE[leg]*(_arc(angle)-_arc(math.radians(cfg["heelStrike"])))
    return complex(x, FLOOR[leg] - SIZE[leg]*_depth(angle))


def _reach(flex):
    return math.sqrt(THIGH**2+SHIN**2+2*THIGH*SHIN*math.cos(flex))


def _loaded_height(name, leg, p, horizontal):
    ankle = _ground_foot(name,p,leg,_landing(WALK_CYCLES["cycles"][name],p))
    reach = _reach(_flexion(name,p))
    dx = ankle.real - HIP[leg].real-horizontal
    return ankle.imag-math.sqrt(reach*reach-dx*dx)-HIP[leg].imag


@lru_cache(maxsize=None)
def pelvis_at(name, phase):
    """Translation of the shared belt over the weight-bearing leg."""
    u = phase%1
    p = u%.5
    leg = 0 if u<.5 else 1
    horizontal = 1.2*math.sin(2*math.pi*u)
    y = _loaded_height(name,leg,p,horizontal)
    # Move continuously to the opposite heel over the last part of single
    # support. The trailing heel can roll independently during weight transfer.
    transfer = _smooth((p-.4375)/.0625)
    return horizontal,y+transfer*(_loaded_height(name,1-leg,0,0)-y)


def _contact_angle(name,p,leg,hip):
    cfg=WALK_CYCLES["cycles"][name]
    if p<=.36:
        return _landing(cfg,p)
    # Determine heel rise from the required knee angle with the *same* shared
    # pelvis as the leading leg. Starting heel rise too early makes the trailing
    # leg collapse, whereas a completely flat trailing foot would overreach.
    r=_reach(_flexion(name,p))
    lo,hi=0.,math.radians(cfg["toeOff"])
    if abs(_ground_foot(name,p,leg,lo)-hip)<=r:
        return lo
    for _ in range(18):
        mid=(lo+hi)/2
        if abs(_ground_foot(name,p,leg,mid)-hip)>r: lo=mid
        else: hi=mid
    return hi


@lru_cache(maxsize=None)
def _release(name,leg):
    end = WALK_CYCLES["cycles"][name]["stanceFraction"]
    hip = HIP[leg]+complex(*pelvis_at(name,(end-leg*.5)%1))
    return _contact_angle(name,end,leg,hip)


def _ankle(name,p,leg,hip):
    cfg = WALK_CYCLES["cycles"][name]
    if p<=cfg["stanceFraction"]:
        angle = _contact_angle(name,p,leg,hip)
        return _ground_foot(name,p,leg,angle),angle
    swing = (p-cfg["stanceFraction"])/(1-cfg["stanceFraction"])
    release = _release(name,leg)
    angle = release+(_landing(cfg,0)-release)*_smooth((swing-.02)/.84)
    ground = _ground_foot(name,p,leg,angle)
    r = _reach(_flexion(name,p))
    dx = ground.real-hip.real
    y = hip.imag+math.sqrt(r*r-dx*dx)
    # A rolling foot leaves the floor at the end of double support. Keep a
    # little clearance in mid-swing without delaying knee extension for landing.
    clearance = (10 if name=="SneakWalk" else 12)*math.sin(math.pi*swing)**2
    mix = _smooth(swing/.13)*_smooth((1-swing)/.095)
    y = min(ground.imag-clearance, ground.imag+mix*(y-ground.imag))
    max_y = hip.imag+math.sqrt((THIGH+SHIN-.01)**2-dx*dx)
    return complex(ground.real,min(max_y,y)),angle


def _knee(hip, ankle):
    delta = ankle-hip
    distance = abs(delta)
    if not abs(THIGH-SHIN) < distance <= THIGH+SHIN+1e-7:
        raise ValueError(f"Walking foot outside fixed leg reach: {distance:.3f}")
    along = (distance**2+THIGH**2-SHIN**2)/(2*distance)
    bend = math.sqrt(max(0.,THIGH**2-along**2))
    knee = hip+_unit(delta)*complex(along,-bend)
    if abs(abs(knee-hip)-THIGH) > .001 or abs(abs(ankle-knee)-SHIN) > .001:
        raise ValueError("Walking leg changed length")
    return knee


def leg_pose(name, phase, leg):
    """Return hip, knee, actual ankle and foot angle; leg 0 is the nearer leg."""
    shift = complex(*pelvis_at(name, phase))
    hip = HIP[leg]+shift
    ankle, angle = _ankle(name,(phase+leg*.5)%1,leg,hip)
    return hip,_knee(hip,ankle),ankle,angle


def _pants(hip,knee,ankle,leg):
    shift = hip-HIP[leg]
    thigh, shin = _unit(knee-hip),_unit(ankle-knee)
    rear = 1j*_unit(thigh+shin)
    # The cuff follows the *shin*, so neither its opening nor its wraps can
    # separate from the trouser hem when the foot flexes independently.
    cuff = ankle-shin*(78*SIZE[leg])
    hem = cuff+shin*7
    width = 19 if leg==0 else 18
    contour = [knee+rear*width, (knee+hem)/2+1j*shin*width,
               hem+1j*shin*19, hem-1j*shin*19,
               (knee+hem)/2-1j*shin*width, knee-rear*(width+1)]
    if leg==0:
        return [shift+201+577j,shift+199+606j,shift+202+632j,
                hip+thigh*12+1j*thigh*34, *contour, hip+thigh*19-1j*thigh*22]
    return [hip+thigh*14+1j*thigh*22, *contour, hip+thigh*9-1j*thigh*29,
            shift+294+633j,shift+302+608j,shift+305+577j,shift+201+577j,shift+203+627j]


def _drawings(hip,knee,ankle,angle,leg):
    up = _unit(knee-ankle)*cmath.rect(1,-angle)
    front = 1j*up
    def at(height, width):
        return up*height+front*width
    return {
        "trousers": _curve(_pants(hip,knee,ankle,leg),corners=(6,7) if leg==0 else (3,4)),
        "cuff": _curve([at(63,-23),at(58,-3),at(60,21)]),
        "upper wrap": _curve([at(46,-20),at(38,4),at(36,18),at(32,1),at(27,-19)]),
        "lower wrap": _curve([at(25,19),at(22,5),at(14,-18)]),
        "boot": _curve(_boot_outline(up),closed=True)
    }


def _track(clip, add, target, field, frames, values, tolerance):
    # Keep authored keys sparse without discarding the measured contact trajectory.
    def simplify(lo, hi):
        if hi - lo <= 1:
            return [lo]
        slope = (values[hi] - values[lo]) / (frames[hi] - frames[lo])
        error, split = max(
            (abs(values[i] - values[lo] - slope * (frames[i] - frames[lo])), i)
            for i in range(lo + 1, hi)
        )
        if error > tolerance:
            return simplify(lo, split) + simplify(split, hi)
        return [lo]

    keep = simplify(0, len(frames) - 1) + [len(frames) - 1]
    keys = [(frames[i], values[i]) for i in keep]
    set_track(clip, add, target.get("id"), field, keys)


def _new_path(parent, add, name, geometry, fill, ink, width, closed=False):
    shape = add(parent, "Shape", name=name)
    path = add(shape, "PointsPath", isClosed=str(closed).lower())
    vertices = []
    for point, incoming, outgoing in geometry:
        vertex = add(
            path, "CubicDetachedVertex", x=point.real, y=point.imag,
            inRotation=cmath.phase(incoming), inDistance=abs(incoming),
            outRotation=cmath.phase(outgoing), outDistance=abs(outgoing),
        )
        vertices.append(vertex)
    if fill:
        paint = add(shape, "Fill")
        add(paint, "SolidColor", colorValue=fill)
    stroke = add(shape, "Stroke", cap="round", join="round", thickness=width)
    add(stroke, "SolidColor", colorValue=ink)
    return vertices


def _path_tracks(clip, add, vertices, frames, curves):
    for vertex, values in zip(vertices, zip(*curves)):
        channels = {
            "x": [point.real for point, _, _ in values],
            "y": [point.imag for point, _, _ in values],
        }
        for index, handle in ((1, "in"), (2, "out")):
            angles = [cmath.phase(values[0][index])]
            for value in values[1:]:
                previous = angles[-1]
                delta = (cmath.phase(value[index]) - previous + math.pi) % math.tau
                angles.append(previous + delta - math.pi)
            channels[handle + "Rotation"] = angles
            channels[handle + "Distance"] = [abs(row[index]) for row in values]
        for prop, samples in channels.items():
            # The rigid toe and sole require no vertex keys.
            if max(samples) - min(samples) > .00001:
                tolerance = .004 if prop.endswith("Rotation") else .20
                _track(clip, add, vertex, prop, frames, samples, tolerance)


def build_walks(board, add):
    placement = board.find("Node[@name='Hero placement']")
    pants = placement.find("Shape[@name='Blue trousers']")
    footwear = [placement.find(f"Node[@name='{side} footwear']") for side in ("Left", "Right")]
    walk = add(placement, "Node", name="Walking legs", opacity=0)
    placement.remove(walk)
    placement.insert(list(placement).index(pants), walk)
    limbs = []
    for leg, side in enumerate(("Near", "Far")):
        limb = add(walk, "Node", name=side + " walking leg")
        foot = add(limb, "Node", name=side + " rolling ankle", scaleX=SIZE[leg], scaleY=SIZE[leg])
        geometry = _drawings(*leg_pose("Walk", 0, leg), leg)
        ink = "FF24241B" if leg == 0 else "FF353A31"
        boot_color = "FFC3C1A0" if leg == 0 else "FFABAE94"
        paths = {}
        # Reverse sibling order puts the wraps over the boot and the visible
        # inner seam of the nearer trouser leg above the distant leg.
        for name in ("cuff", "upper wrap", "lower wrap", "boot"):
            is_boot = name == "boot"
            paths[name] = _new_path(
                foot, add, side + " " + name, geometry[name], boot_color if is_boot else None,
                ink, 3.6 if is_boot else 2.5, closed=is_boot,
            )
        paths["trousers"] = _new_path(
            limb, add, side + " walking trousers", geometry["trousers"], "FF477B98", ink, 3.8,
        )
        limbs.append((foot, paths))

    for name, cfg in WALK_CYCLES["cycles"].items():
        duration = cfg["durationFrames"]
        frames = list(range(duration + 1))
        phases = [frame / duration for frame in frames]
        clip = new_clip(board, add, name, duration, loop=True)
        for target in (*footwear, pants, walk):
            set_track(clip, add, target.get("id"), "opacity", [(0, int(target is walk))], "hold")
        for leg, (foot, paths) in enumerate(limbs):
            poses = [leg_pose(name, phase, leg) for phase in phases]
            _track(clip, add, foot, "x", frames, [ankle.real for _, _, ankle, _ in poses], .035)
            _track(clip, add, foot, "y", frames, [ankle.imag for _, _, ankle, _ in poses], .035)
            _track(clip, add, foot, "rotation", frames, [angle for _, _, _, angle in poses], .0002)
            drawings = [_drawings(*pose, leg) for pose in poses]
            for kind, vertices in paths.items():
                _path_tracks(clip, add, vertices, frames, [drawing[kind] for drawing in drawings])
