"""Author Rive idle loops from the approved, grouped SVGs (requires svgpathtools)."""
from pathlib import Path
import math
import sys
import xml.etree.ElementTree as ET

import numpy as np
from svgpathtools import Arc, CubicBezier, QuadraticBezier, parse_path, parse_transform

ROOT = Path(__file__).resolve().parent
SOURCE = ROOT.parents[1] / 'art-review' / 'camp-svg-v1'
sys.path.insert(0, str(ROOT.parent / 'camp-daily-states'))
import generate as rive
import fire_motion
import lamp_motion
import jar_motion
from artboard_crops import ARTBOARD_CROPS
import cooking_layers
import spit_motion
import bread_motion

TAU = math.tau
FRAMES = 216
rive.ROOT = ROOT
rive.DURATION = FRAMES


def ellipse_curves(node):
    x, y, rx, ry = (float(node.get(k)) for k in ('cx', 'cy', 'rx', 'ry'))
    k = 0.5522847498
    return parse_path(f'M{x+rx} {y} c0 {k*ry} {rx*(k-1)} {ry} {-rx} {ry} '
                      f'c{-k*rx} 0 {-rx} {ry*(k-1)} {-rx} {-ry} '
                      f'c0 {-k*ry} {rx*(1-k)} {-ry} {rx} {-ry} '
                      f'c{k*rx} 0 {rx} {ry*(1-k)} {rx} {ry} z')


def convert(node, matrix, label, inherited=None):
    style = dict(inherited or {})
    style.update(node.attrib)
    if node.get('transform'):
        matrix = matrix @ parse_transform(node.get('transform'))
    tag = node.tag.split('}')[-1]
    name = node.get('id', label)
    if tag == 'g':
        children = [convert(child, matrix, f'{name} {i+1}', style) for i, child in enumerate(node)]
        return rive.group(name, children)
    if tag not in ('path', 'ellipse'):
        raise ValueError(tag)
    shape = rive.el('Shape', name=name)
    curves = parse_path(node.get('d')) if tag == 'path' else ellipse_curves(node)

    def point(z):
        x, y, _ = matrix @ [z.real, z.imag, 1]
        return complex(x, y)

    for sub in curves.continuous_subpaths():
        if not sub:
            continue
        closed = sub.isclosed()
        coords = [point(sub.start)]
        incoming = coords.copy()
        outgoing = coords.copy()
        segments = []
        for segment in sub:
            if isinstance(segment, Arc):
                segments.extend(segment.as_cubic_curves(max(1, math.ceil(abs(segment.delta)/90))))
            else:
                segments.append(segment)
        for segment in segments:
            a, b = segment.start, segment.end
            c, d = a, b
            if isinstance(segment, QuadraticBezier):
                c, d = a + (segment.control-a)*2/3, b + (segment.control-b)*2/3
            elif isinstance(segment, CubicBezier):
                c, d = segment.control1, segment.control2
            outgoing[-1] = point(c)
            coords.append(point(b))
            incoming.append(point(d))
            outgoing.append(point(b))
        if closed:
            incoming[0] = incoming.pop()
            coords.pop()
            outgoing.pop()
        path = ET.SubElement(shape, 'PointsPath', isClosed=str(closed).lower(),
                             isClockwise=str(sum(a.real*b.imag-b.real*a.imag for a,b in
                                                 zip(coords, coords[1:]+coords[:1]))>=0).lower())
        for p, inc, out in zip(coords, incoming, outgoing):
            u, v = inc-p, out-p
            path.append(rive.el('CubicDetachedVertex', x=p.real, y=p.imag,
                                inRotation=math.atan2(u.imag,u.real), inDistance=abs(u),
                                outRotation=math.atan2(v.imag,v.real), outDistance=abs(v)))
    for attr, kind in [('fill','Fill'), ('stroke','Stroke')]:
        color = style.get(attr,'none')
        if color == 'none':
            continue
        paint = ET.SubElement(shape,kind)
        if kind == 'Stroke':
            scale = np.linalg.norm(matrix[:2,0])
            paint.attrib.update(thickness=str(float(style.get('stroke-width','1'))*scale),
                                cap='round',join='round')
        paint.append(rive.el('SolidColor',colorValue='FF'+color[1:]))
    return shape


def translated_layer(node, svg):
    # Preserve the SVG group's local pivot for the motion tracks.
    transform = node.attrib.pop('transform', None)
    layer = convert(node, np.identity(3), node.get('id'), svg.attrib)
    if transform:
        matrix = parse_transform(transform)
        assert np.allclose(matrix[:2, :2], np.eye(2)), 'expected a translation on the animated layer'
        layer.set('x', str(matrix[0, 2]))
        layer.set('y', str(matrix[1, 2]))
    return layer


def cycle(animation, target, prop, fn, count=16):
    frames = [round(FRAMES*i/count) for i in range(count+1)]
    samples = [(f,fn(TAU*f/FRAMES)) for f in frames]
    samples[-1] = FRAMES,samples[0][1]
    if max(v for _,v in samples)-min(v for _,v in samples)>0.001:
        rive.keys(animation,target,prop,samples)


def clamp(x):
    return max(0, min(1, x))


def reduced(samples, tolerance):
    """Retain the peaks and reversals of the sampled trajectory."""
    if len(samples) < 3:
        return samples
    start, end = samples[0], samples[-1]
    def error(i):
        f, v = samples[i]
        linear = start[1] + (end[1]-start[1])*(f-start[0])/(end[0]-start[0])
        return abs(v-linear)
    i = max(range(1,len(samples)-1), key=error)
    if error(i) <= tolerance:
        return [start, end]
    return reduced(samples[:i+1], tolerance)[:-1] + reduced(samples[i:], tolerance)


def deform(animation, shape, field, count=24, *, position_tol=.32, angle_tol=.013):
    """Advection of each anchor and its two cubic control points in artboard space."""
    frames = [round(FRAMES*i/count) for i in range(count+1)]
    for v in shape.iter('CubicDetachedVertex'):
        x,y = float(v.get('x')),float(v.get('y'))
        handles = []
        for side in ('in','out'):
            a,r = float(v.get(side+'Rotation')),float(v.get(side+'Distance'))
            if r>.05:
                handles.append((side,a,r,x+r*math.cos(a),y+r*math.sin(a)))
        tracks = {}
        for f in frames:
            t = TAU*(f % FRAMES)/FRAMES
            dx,dy = field(x,y,t)
            values = {'x':x+dx,'y':y+dy}
            for side,angle,r,cx,cy in handles:
                u,w = field(cx,cy,t)
                hx,hy = cx+u-x-dx,cy+w-y-dy
                values[side+'Distance'] = math.hypot(hx,hy)
                values[side+'Rotation'] = angle+math.remainder(math.atan2(hy,hx)-angle,TAU)
            for prop,val in values.items():
                tracks.setdefault(prop,[]).append((f,val))
        for prop,frames_values in tracks.items():
            tolerance = angle_tol if prop.endswith('Rotation') else position_tol
            if max(abs(vv-float(v.get(prop))) for _,vv in frames_values)>tolerance:
                rive.keys(animation,v,prop,reduced(frames_values,tolerance))


def cloth(stage,x,y,t):
    # The low folded lip opens about its crease. Raised panels hang from the
    # ridge and lacing; only the loose front corner catches the passing gust.
    if stage==0:
        weight=math.exp(-((x-514)/83)**2-((y-415)/30)**2)
        delay=(x-425)/135
    else:
        weight=clamp((y-300)/127)**2*math.exp(-((x-421)/42)**2)
        delay=(y-310)/130
    u=t-1.2*delay
    gust=((1+math.cos(u))*.5)**4
    flutter=gust*math.sin(3*u-.5)
    amp=(21,32,23)[stage]
    return amp*weight*(.46*gust+.27*flutter),-amp*weight*(gust+.24*flutter)


def pot_smoke_path(shape):
    paint=shape.find('Fill/SolidColor')
    if paint is None:
        return False
    rgb=bytes.fromhex(paint.get('colorValue')[-6:])
    if min(rgb)<183 or max(rgb)-min(rgb)>12:
        return False
    return all(126<=float(v.get('x'))*350/600<=228 and
               201<=float(v.get('y'))*350/600<=267 for v in shape.iter('CubicDetachedVertex'))


def pot_smoke(x,y,t):
    px,py=x*350/600,y*350/600
    near=min(abs(px-134),abs(px-220))
    h=clamp((264-py)/53)*clamp((10-near)/5)
    phase=2*t+px*.09-4*h
    return h*(7*math.sin(phase)+3*math.sin(phase+t)), -3*h*math.cos(phase)


def kettle_vapour(stage,x,y,t):
    height=clamp((230-y)/(70 if stage==2 else 46))
    return (height*(8*math.sin(2*t-6*height)+5*math.sin(3*t-8*height)),
            height*(4*math.cos(2*t-5*height)))


def soup_bubble(index):
    # The dome grows from its waterline, then bursts into a low ripple and a drop.
    dome=rive.path('dome','M-9 0 C-9 -6 -5 -12 0 -12 C6 -12 9 -6 9 0 Q0 3 -9 0 Z','F9CA63',1.5,'AD692D')
    glint=rive.path('glint','M-5 -5 Q-4 -10 0 -9 Q1 -8 -1 -7 Q-3 -7 -5 -5 Z','FFE6A0',0)
    cap=rive.group('cap',[dome,glint])
    ripple=rive.path('ripple','M-10 0 Q-2 4 10 0 Q4 6 -4 4 Q-9 3 -10 0 Z','F6BE53',0)
    drop=rive.ellipse('drop',0,0,6,8,'FFCF69')
    return rive.group(f'bubble-{index}',[cap,ripple,drop],
                      x=(278,319,299)[index],y=(326,323,329)[index])


def soup_boil(anim,group,index,stage):
    cap=group.find("Node[@name='cap']")
    ripple=group.find("Shape[@name='ripple']")
    drop=group.find("Shape[@name='drop']")
    def age(t):
        return ((1 if stage==1 else (3,2,3)[index])*t/TAU+(.14,.66,.84)[index])%1
    def track(node,prop,fn):
        cycle(anim,node,prop,lambda t:fn(age(t)),108)
    grow=lambda a:clamp(a/.36)
    size=.72 if stage==1 else (1.2,.96,1.08)[index]
    track(cap,'scaleX',lambda a:size*(.15+.85*grow(a)**.6))
    track(cap,'scaleY',lambda a:size*(.04+grow(a)**1.15))
    track(cap,'opacity',lambda a:clamp(a/.045)*clamp((.40-a)/.045))
    spread=lambda a:clamp((a-.36)/.34)
    track(ripple,'scaleX',lambda a:size*(.5+spread(a)))
    track(ripple,'opacity',lambda a:math.sin(math.pi*spread(a))*.92)
    arc=lambda a:clamp((a-.36)/.26)
    track(drop,'y',lambda a:-size*(6+22*4*arc(a)*(1-arc(a))))
    track(drop,'x',lambda a:(5 if index%2 else -6)*arc(a))
    track(drop,'opacity',lambda a:math.sin(math.pi*arc(a))**.6)


def pot_steam(anim,shape,index,stage):
    # Each wisp swells as it rises and vanishes before the next emission.
    x=(293,313,275)[index]
    y=316
    def age(t):
        return ((2 if stage==2 else 1)*t/TAU+index*.34)%1
    for prop,fn in [
        ('x',lambda a:x+8*math.sin(5*a+index)*a),
        ('y',lambda a:y-(61 if stage==2 else 45)*a),
        ('scaleX',lambda a:.4+.8*a),('scaleY',lambda a:.45+.68*a),
        ('opacity',lambda a:(.49 if stage==2 else .38)*math.sin(math.pi*a)**1.5),
    ]:
        cycle(anim,shape,prop,lambda t:fn(age(t)),72)


def tomato_wind(stage,x,y,t):
    # Work in the 350px reference drawing. Root collars and the wooden stake
    # anchor both the colored shapes and their traced outlines.
    px,py = x*350/600,y*350/600
    if py>=305:
        return 0,0
    if stage==0:
        base = 113 if px<180 else 269
        reach = clamp((313-py)/58)
        if py<235 or abs(px-base)>43:
            return 0,0
        wave = breeze(t,base/95+.5*reach)
        return 11*reach*wave, .19*(px-base)*reach*wave
    stake = 132+(py-116)*.39
    pin = clamp((abs(px-stake)-5)/18) if py>=110 else 1
    height = clamp((310-py)/245)
    branch = (px-112)/80 if px<203 else (px-270)/70
    phase = px/131+.68*height
    # Fruit swings from its calyx and damps the faster leaf flutter.
    weight = 0
    if stage==2:
        for cx,cy,r in ((87,184,31),(76,258,22),(146,257,33),(226,194,26),
                        (246,221,25),(310,236,25)):
            if abs(px-cx)<r and abs(py-cy)<r:
                weight=max(weight, clamp(1.8-math.hypot(px-cx,py-cy)/r*1.8))
    wind = breeze(t,phase+.56*weight)
    flutter = math.sin(3*t-2*phase)*(1-weight)
    return (pin*height*(16*wind+2.6*flutter),
            pin*height*branch*(5.5*wind+3.8*flutter))


def paper_swing(x,y,t):
    # Below the hook the shade swings as a pendulum. The blend is confined
    # to the flexible cord where it passes behind the wooden crosspiece.
    if x>346 or y<96 or y>296:
        return 0,0
    angle = .072*(math.sin(2*t)+.32*math.sin(t-.65))*clamp((y-96)/32)
    dx,dy = x-261,y-96
    return (dx*(math.cos(angle)-1)-dy*math.sin(angle),
            dx*math.sin(angle)+dy*(math.cos(angle)-1))


def paper_light(anim,obj,name,stage):
    height = 216 if name=='aura' else 224
    for axis, prop in enumerate(('x','y')):
        base = (261,height)[axis]
        cycle(anim,obj,prop,lambda t:base+paper_swing(261,height,t)[axis],36)
    level = (.31,.67)[stage-1] if name=='aura' else (.32,.60)[stage-1]
    cycle(anim,obj,'opacity',lambda t:level*(.78+.14*math.sin(3*t)+
          .08*math.sin(7*t+.45*math.sin(t))),64)


def hut_wind(stage,x,y,t):
    # The two crossed pairs of poles flex only above their lashings.
    reach = clamp((174-y)/39)
    sway = reach**1.6*breeze(t, x/160)
    dx,dy = 6*sway, -1.5*sway
    # Loose ends of the overlapping leaf courses catch the same gust
    # successively. The upper part of each leaf holds against the rafter.
    tips = (
        (116,263),(181,272),(269,286),(86,330),(147,344),(210,350),
        (267,357),(57,392),(116,410),(179,426),(234,438),
    ) if stage else ()
    if stage==2:
        tips += ((333,291),(307,367),(280,449),(482,325),(523,387))
    for tx,ty in tips:
        u,v = (x-tx)/39,(y-ty)/34
        if abs(u)>=1 or abs(v)>=1:
            continue
        weight = (1-u*u)**2*(1-v*v)**2
        phase = t-tx/99-ty/173
        gust = ((1+math.cos(phase))*.5)**2
        lift = gust*(.8+.2*math.sin(3*phase+.6))
        dx += 8*weight*lift
        dy -= 12*weight*lift
    return dx,dy


def plume(x,y,t):
    h=clamp((159-y)/94)
    # A wavetrain travels from the notch to the tip; the top disperses.
    phase=2*t-8*h
    return (h*(12*math.sin(phase)+4*math.sin(3*t-11*h)),
            h*(3.4*math.cos(phase)+2*math.sin(t-4*h)))


def breeze(t,lag):
    return .74*math.sin(t-lag)+.26*math.sin(2*t-1.7*lag+.65)


def plant(anim,node,name,stage):
    if name=='leaf-rosette':
        def leaf(x,y,t):
            # Blades bend away from their common crown; the low scalloped base holds.
            h=clamp((260-y)/80)
            reach=clamp(math.hypot(x-151,(y-260)*1.2)/104)
            weight=h**1.35*reach
            gust=breeze(t,.6*h+(x-151)/95)
            return 12*weight*gust,4.6*weight*gust*(x-151)/62
        deform(anim,node,leaf)
        return
    idx=['left-stem','middle-stem','right-stem'].index(name)
    root_y=[245,242,246][idx]
    cx,cy=([(92,151),(166,100),(212,163)] if stage==1 else [(82,143),(168,74),(223,164)])[idx]
    # The stem ends within the receptacle. Transport the whole flower to that
    # point and give the heavy head a delayed nod; its petals keep their volume.
    neck_y=cy+7
    amp=[10,16,12][idx]*(.8 if stage==1 else 1)
    phase=[-.22,0,.45][idx]
    def stem(x,y,t):
        h=clamp((root_y-y)/(root_y-neck_y))
        wind=breeze(t,.9*h+phase)
        dx=amp*h*h*wind
        dy=h*h*(dx*.14*(idx-1)+amp*.10*wind*wind)
        return dx,dy
    deform(anim,node.find('Shape'),stem)
    head=node.find('Node')
    head.set('x',str(-cx));head.set('y',str(-neck_y))
    node.remove(head)
    joint=rive.group('Receptacle',[head],x=cx,y=neck_y)
    node.insert(0,joint)
    cycle(anim,joint,'x',lambda t:cx+stem(cx,neck_y,t)[0],24)
    cycle(anim,joint,'y',lambda t:neck_y+stem(cx,neck_y,t)[1],24)
    cycle(anim,joint,'rotation',lambda t:(.13 if stage==1 else .20)*breeze(t,1.45+phase),24)


def wagon_canvas(stage,x,y,t):
    if stage == 0:
        # Loose upper fold lifts; the bottom of the bundle rests in the box.
        weight = clamp((144-y)/18) * math.exp(-((x-92)/44)**2)
        reach, lift = 2.8, 6.5
    elif stage == 1:
        # Wind catches the unsupported cut edge, with the ridge held by the hoop.
        weight = clamp((y-50)/88)**1.3 * math.exp(-((x-108)/26)**2)
        reach, lift = 8, 10
    else:
        # The tied entrance roll and uprights hold. The hem between hoops billows.
        weight = clamp((y-65)/78)**1.5 * clamp((173-x)/20) * clamp((x-26)/28)
        reach, lift = 3.2, 7.8
    phase = t - (x-85)/50 - (y-115)/82
    gust = (.5+.5*math.sin(phase))**2
    return weight*reach*(gust+.18*math.sin(3*phase)), -weight*lift*gust


def lettuce(anim, rosette, stage):
    # Curvature increases along the blade. Rotate each point around the crown
    # by an angle that grows toward the tip, keeping veins attached to the blade.
    left = rosette.get('name').startswith('left')
    cx = 140 if left else 293
    cy = 347
    for leaf in rosette.findall('Node'):
        vertices = list(leaf.iter('CubicDetachedVertex'))
        length = max(math.hypot(float(v.get('x'))-cx, float(v.get('y'))-cy)
                     for v in vertices)
        name = leaf.get('name')
        soft = .34 if 'heart' in name else .78 if 'center' in name else 1.
        def bend(x,y,t):
            dx,dy = x-cx,y-cy
            reach = clamp((math.hypot(dx,dy)-9)/(length-9))
            lag = .85*reach + .45*(not left) + .55*dx/length
            gust = breeze(t,lag) + .12*reach*math.sin(3*t-2*lag)
            angle = (.17,.14,.125)[stage]*soft*reach**1.5*gust
            return (dx*(math.cos(angle)-1)-dy*math.sin(angle),
                    dx*math.sin(angle)+dy*(math.cos(angle)-1))
        deform(anim,leaf,bend,40,position_tol=.18,angle_tol=.010)


def author(slug):
    poses = sorted((SOURCE/slug).glob('*.svg'))
    layers, tracks = [], []
    for i,file in enumerate(poses):
        svg = ET.parse(file).getroot()
        _,_,width,height = map(float,svg.get('viewBox').split())
        parts, motion = [], {}
        base = ET.parse(poses[0]).getroot() if i and slug in cooking_layers.POCKETS else svg
        for index, item in enumerate(base):
            if item.tag.split('}')[-1] not in ('g', 'path', 'ellipse'):
                continue
            name = item.get('id', f'part-{index}')
            if slug=='firefly-jar' and name in ('jar-aura', 'light-halos', 'fireflies'):
                obj = jar_motion.build(rive,convert,item,svg)
            elif slug=='campfire' and name=='flame':
                obj = fire_motion.build(rive,i)
            elif slug=='lantern' and name=='flame':
                obj = lamp_motion.build(rive,i)
            else:
                obj = convert(item,np.identity(3),name,svg.attrib)
            if slug=='tripod-pot' and i and pot_smoke_path(obj):
                continue
            if slug=='lantern' and name=='glass' and i==0:
                # An ambient reflection on cold glass; the unlit wick stays dark.
                reflection = rive.path('Daylight reflection','M125 155 Q128 151 129 156 Q125 168 124 180 Q122 183 121 179 Q121 167 125 155 Z','BDC2BA',0)
                reflection.set('opacity','.32')
                parts.extend([obj,reflection]);motion['reflection']=reflection
                continue
            if slug=='firefly-jar' and item.get('opacity'):
                obj.set('opacity',item.get('opacity'))
            parts.append(obj);motion[name]=obj
        if i and slug in cooking_layers.POCKETS:
            flame=cooking_layers.build(rive,slug,i)
            parts.append(flame)
            motion['cooking-flame']=flame
            for j,element in enumerate(cooking_layers.crop_layers(base,cooking_layers.LOG_FACES[slug])):
                parts.append(convert(element,np.identity(3),f'Front wood {j+1}'))
            if slug in cooking_layers.VESSELS:
                for j,element in enumerate(cooking_layers.crop_layers(base,cooking_layers.VESSELS[slug])):
                    parts.append(convert(element,np.identity(3),f'Metal in front {j+1}'))
            if slug=='vegetable-spit':
                for effect in spit_motion.build(rive,i):
                    parts.append(effect)
                    motion[effect.get('name')]=effect
            if slug in cooking_layers.FOREGROUND:
                window=cooking_layers.FOREGROUND[slug]
                if slug=='flatbread-hearth':
                    for j,element in enumerate(cooking_layers.crop_layers(base,window)):
                        parts.append(convert(element,np.identity(3),f'Slate {j+1}'))
                    shadow=rive.path('Contact shadow','M174 253 C172 222 238 195 319 192 C382 188 431 206 435 232 C440 261 379 286 302 293 C232 298 177 282 174 253 Z','454747',0)
                    shadow.set('opacity','.70')
                    parts.append(shadow)
                for j,element in enumerate(cooking_layers.crop_layers(svg,window)):
                    if slug=='flatbread-hearth' and bread_motion.is_crust(element.get('fill')):
                        name=f'Bread surface {j+1}'
                        shape=convert(element,np.identity(3),name)
                        parts.append(shape)
                        motion[name]=shape
                    elif slug!='flatbread-hearth':
                        parts.append(convert(element,np.identity(3),f'Foreground {j+1}'))
        if slug=='flatbread-hearth':
            for effect in bread_motion.effects(rive,i):
                parts.append(effect)
                motion[effect.get('name')]=effect
        if slug=='paper-lantern' and i:
            for name,height,radius in [('aura',216,116),('paper-light',224,51)]:
                glow = rive.ellipse(name,261,height,2*radius,2*radius,'FFD577')
                rive.soft_light(glow,radius)
                if name=='aura':
                    parts.insert(0,glow)
                else:
                    parts.append(glow)
                motion[name]=glow
        if slug=='kettle-fire':
            if i:
                outline=('M174 230 Q158 221 160 212 Q164 201 153 188 Q169 198 165 211 Q163 219 174 227 Z'
                         if i==1 else 'M174 230 Q151 222 150 207 C147 193 161 190 151 179 Q142 169 146 153 Q137 166 144 181 C151 191 138 199 143 211 Q148 224 174 230 Z')
                vapour=rive.path('vapour',outline,'A5A78E',0)
                parts.append(vapour)
                motion['vapour']=vapour
            else:
                for j,(x,y) in enumerate(((234,459),(268,440),(304,410))):
                    seam=rive.path(f'coal-{j}',f'M{x} {y} L{x+5} {y-6} L{x+8} {y-6} L{x+13} {y-11} L{x+9} {y-4} L{x+6} {y-4} Z','CE7542',0)
                    parts.append(seam)
                    motion[f'coal-{j}']=seam
        if slug=='tripod-pot' and i:
            for j in range(1 if i==1 else 3):
                bubble=soup_bubble(j)
                parts.append(bubble)
                motion[bubble.get('name')]=bubble
            for j in range(1 if i==1 else 3):
                name=f'steam-{j}'
                wisp=rive.path(name,'M0 0 C4 -6 4 -10 1 -15 C-5 -22 -3 -27 2 -32 C0 -26 0 -23 4 -18 C10 -10 8 -5 0 0 Z','E3CEAA',0)
                parts.append(wisp)
                motion[name]=wisp
        # Crop only the artboard margins. Ground anchors remain identical across poses.
        left, top, width, height = ARTBOARD_CROPS[slug]
        layers.append(rive.group(file.stem,parts,x=-left,y=-top,opacity=int(i==0)))
        tracks.append(motion)
    def animate(anim,i):
        for j,layer in enumerate(layers):
            rive.fixed(anim,layer,'opacity',int(i==j))
        for name,obj in tracks[i].items():
            if slug=='tent' and name in {'front-flap','front-flap-lining','turned-lining'}:
                deform(anim,obj,lambda x,y,t:cloth(i,x,y,t))
            elif name=='cooking-flame':
                cooking_layers.animate(anim,obj,slug,i,deform,cycle)
            elif slug=='campfire' and name=='flame':
                fire_motion.animate(rive,anim,obj,i,deform,cycle)
            elif slug=='kettle-fire':
                if name=='vapour':
                    deform(anim,obj,lambda x,y,t:kettle_vapour(i,x,y,t),48,position_tol=.26)
                    cycle(anim,obj,'opacity',lambda t:(.46*(.5+.5*math.sin(t))**2 if i==1
                          else .62+.16*math.sin(2*t)+.08*math.sin(3*t)),48)
                elif name.startswith('coal-'):
                    phase=int(name[-1])*1.8
                    cycle(anim,obj,'opacity',lambda t:.16+.70*(.5+.5*math.sin(2*t+phase))**2)
            elif slug=='tripod-pot':
                if name.startswith('steam-'):
                    pot_steam(anim,obj,int(name[-1]),i)
                elif name.startswith('bubble-'):
                    soup_boil(anim,obj,int(name[-1]),i)
                elif i==0 and pot_smoke_path(obj):
                    deform(anim,obj,pot_smoke,36,position_tol=.48,angle_tol=.03)
            elif slug=='flatbread-hearth':
                if name.startswith('Bread surface '):
                    deform(anim,obj,lambda x,y,t:bread_motion.skin(i,x,y,t),36,
                           position_tol=.32,angle_tol=.02)
                else:
                    bread_motion.animate(anim,obj,name,cycle)
            elif slug=='vegetable-spit' and name in ('Juice drop','Steam from coals'):
                spit_motion.animate(anim,obj,i,cycle)
            elif slug=='tomato-bed':
                deform(anim,obj,lambda x,y,t:tomato_wind(i,x,y,t),20,position_tol=.55,angle_tol=.035)
            elif slug=='paper-lantern':
                if name in ('aura','paper-light'):
                    paper_light(anim,obj,name,i)
                else:
                    deform(anim,obj,paper_swing,32,position_tol=.45,angle_tol=.016)
            elif slug=='branch-hut':
                deform(anim,obj,lambda x,y,t:hut_wind(i,x,y,t),18,position_tol=.65,angle_tol=.045)
            elif slug=='wagon' and name in ('folded-canvas', 'canopy'):
                deform(anim,obj,lambda x,y,t:wagon_canvas(i,x,y,t),48,
                       position_tol=.10,angle_tol=.008)
            elif slug=='firefly-jar' and name in ('light-halos', 'fireflies'):
                if i:
                    anim.set('duration',str(jar_motion.FLIGHT_FRAMES))
                    jar_motion.animate(anim,obj,rive.keys,reduced)
            elif slug=='firefly-jar' and name=='glass' and i==0:
                highlight = obj.find("Shape[@name='glass 5']")
                cycle(anim,highlight,'opacity',lambda t:.76+.24*math.cos(t),28)
                deform(anim,highlight,lambda x,y,t:(2.7*math.sin(t+(y-100)/125),0))
            elif slug=='lettuce-bed' and name!='soil':
                lettuce(anim,obj,i)
            elif slug=='daisies':
                plant(anim,obj,name,i)
            elif name=='smoke':
                deform(anim,obj,plume,48)
            elif name=='ember-seam':
                for j,shape in enumerate(reversed(obj.findall('Shape')[:])):
                    if shape.find('Fill') is not None:
                        cycle(anim,shape,'opacity',lambda t:.80+.16*math.sin(2*t-j*.9)+.035*math.sin(3*t),28)
            elif name=='flame':
                lamp_motion.animate(rive,anim,obj,i,FRAMES,reduced)
            elif name=='reflection':
                deform(anim,obj,lambda x,y,t:((1.8+.095*(180-y))*math.sin(t),1.3*math.sin(t-.4)),20)
                cycle(anim,obj,'opacity',lambda t:.34+.22*math.sin(t),24)
            elif slug=='lantern' and name=='glass' and i:
                # Only the warm wash/highlight follows the wick; the pane stays opaque.
                light=obj.findall('Shape')[0]
                cycle(anim,light,'opacity',lambda t:lamp_motion.pose(i,t/TAU-.012)[-1],64)
                if i==1:
                    def reflected_edge(x,y,t):
                        lean,height,*_=lamp_motion.pose(i,t/TAU-.012)
                        weight=clamp((190-y)/20)*clamp((x-116)/12)*clamp((183-x)/12)
                        return weight*lean*.12,-weight*(height-29)*.60
                    deform(anim,light,reflected_edge,48)
    rive.STAGES=[f.stem for f in poses]
    rive.project(slug,slug.title().replace('-', ''),width,height,layers,animate)
    project=ROOT/slug/'scene.rml'
    scene=ET.parse(project)
    for tr in scene.iter('StateTransition'):
        if 'duration' in tr.attrib:tr.set('duration','0')
    scene.write(project,encoding='unicode')


if __name__=='__main__':
    for asset in ('tent','campfire','lantern','daisies','wagon','lettuce-bed','firefly-jar','branch-hut','paper-lantern','tomato-bed','tripod-pot','kettle-fire','vegetable-spit','flatbread-hearth'):
        author(asset)
