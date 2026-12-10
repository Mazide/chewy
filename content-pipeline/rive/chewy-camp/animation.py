"""Build the camp, SpriteKit and workshop timelines on Chewy's vector rig."""

from copy import deepcopy
from itertools import count
from xml.etree import ElementTree as ET

from extra_body import build_body_gestures
from extra_expression import build_expressions
from extra_tracks import set_track
from walk_legs import WALK_CYCLES, build_walks
from walk_upper import add_walk_upper


def add_facing(board, model, placement, add):
    """Reflect the whole character about the artboard centre, in the runtime."""
    facing = add(model, "ViewModelPropertyNumber", name="facing")
    add(model.find("ViewModelInstance"), "ViewModelInstanceNumber",
        viewModelPropertyId=facing.get("id"), propertyValue=1)
    children = list(placement)
    center = float(board.get("width")) / 2
    pivot = add(placement, "Node", name="Facing", x=center)
    add(pivot, "DataBindContext", propertyKey=16,
        sourcePathIds=f"{model.get('id')}-{facing.get('id')}")
    artwork = add(pivot, "Node", name="Artboard coordinates", x=-center)
    for child in children:
        placement.remove(child)
        artwork.append(child)


def add_rest_layer(board, machine, actions, add):
    # Rive retains the last value of an unkeyed property on a state change.
    # Apply the complete setup pose underneath the active gesture so that even
    # interrupting a bent elbow or raised leg immediately releases its tracks.
    pose = board.find("LinearAnimation[@name='Rest']")
    keyed = {(obj.get("objectId"), prop.get("property") or prop.get("propertyKey"))
             for obj in pose for prop in obj}
    rig = {node.get("id"): node for node in board.find("Node[@name='Hero placement']").iter()}
    for name in actions:
        for obj in board.find(f"LinearAnimation[@name='{name}']").findall("KeyedObject"):
            target = obj.get("objectId")
            for prop in obj:
                field = prop.get("property")
                key = (target, field or prop.get("propertyKey"))
                if key in keyed:
                    continue
                if field is not None:
                    default = 1 if field in ("scaleX", "scaleY", "opacity") else 0
                    value = float(rig[target].get(field, default))
                    set_track(pose, add, target, field, [(0, value)], "hold")
                elif prop.get("propertyKey") == "121" and rig[target].tag == "DrawRules":
                    # A hand or sleeve can move in front of the fringe for one pose.
                    obj_key = add(pose, "KeyedObject", objectId=target)
                    order = add(obj_key, "KeyedProperty", propertyKey=121)
                    add(order, "KeyFrameId", frame=0, value=rig[target].attrib["drawTargetId"],
                        interpolationType="hold")
                else:
                    raise ValueError(f"Add a rest key for {key}")
                keyed.add(key)
    setup = add(machine, "StateMachineLayer", name="Setup pose")
    entry = add(setup, "EntryState", x=0, y=100)
    add(setup, "AnyState", x=0, y=-100)
    add(setup, "ExitState", x=200, y=-100)
    state = add(setup, "AnimationState", animationId=pose.get("id"), reset="true", x=180, y=100)
    add(entry, "StateTransition", stateToId=state.get("id"))


def apply_animations(root):
    """Update a hero-vector-reference RML tree in place and return its root."""
    board = root.find("Artboard")
    model = root.find("ViewModel")
    machine = board.find("StateMachine")
    for element in (board, model, machine):
        element.set("name", "ChewyCamp")
    machine.remove(machine.find("StateMachineLayer"))

    # The art can carry editor IDs from several workspaces. Allocate an unused one.
    namespace = 1 + max(int(e.get("id").split(":")[0]) for e in root.iter() if e.get("id"))
    ids = count(1)

    def next_id():
        return f"{namespace}:{next(ids)}"

    def add(parent, tag, **attrs):
        return ET.SubElement(parent, tag, id=next_id(), **{k: str(v) for k, v in attrs.items()})

    gesture = board.find("LinearAnimation[@name='ReferenceGesture']")
    gesture.set("name", "CampIdle")
    gesture.set("loopValue", "loop")
    # In the PNG reference the eyes close on frame 39 while the first hand
    # leaves the waist, remain closed through 42, and open again on 43.
    for eye_id in ("5:21", "5:22"):
        prop = gesture.find(f"KeyedObject[@objectId='{eye_id}']/KeyedProperty[@property='scaleY']")
        for i, (frame, scale) in enumerate(((38, 1), (39, .16), (42, .16), (43, 1)), start=1):
            prop.insert(i, ET.Element("KeyFrameDouble", id=next_id(), frame=str(frame),
                                     value=str(scale), interpolationType="linear"))

    for name, speed, loop in (("Eating", "0.6", "loop"), ("Happy", "1.5", "oneShot")):
        clip = deepcopy(gesture)
        clip.attrib.update(name=name, speed=speed, loopValue=loop)
        # KeyedObject targets and draw-order values point into the shared rig.
        for element in clip.iter():
            element.set("id", next_id())
        board.append(clip)

    # SpriteKit scales the sprite about its centre, independently of its textures.
    # The one-second pulse continues across each 121 / 14.4 s gesture boundary.
    placement = board.find("Node[@name='Hero placement']")
    cx, cy = (float(board.get(dimension)) / 2 for dimension in ("width", "height"))
    for name, duration, loop in (("EatingPulse", 60, "loop"), ("NeutralScale", 1, "oneShot")):
        clip = add(board, "LinearAnimation", name=name, fps=60, duration=duration, loopValue=loop)
        target = add(clip, "KeyedObject", objectId=placement.get("id"))
        for prop, pivot in (("scaleX", None), ("scaleY", None), ("x", cx), ("y", cy)):
            track = add(target, "KeyedProperty", property=prop)
            rest_value = float(placement.get(prop, "1" if pivot is None else "0"))
            for frame, scale in ([(0, 1), (30, 1.06), (60, 1)] if name == "EatingPulse" else [(0, 1)]):
                value = rest_value * scale if pivot is None else pivot + (rest_value - pivot) * scale
                add(track, "KeyFrameDouble", frame=frame, value=f"{value:.8g}", interpolationType="linear")

    action = model.find("ViewModelPropertyNumber[@name='action']").get("id")
    model.find(f"ViewModelInstance/ViewModelInstanceNumber[@viewModelPropertyId='{action}']").set("propertyValue", "1")
    source = f"{model.get('id')}-{action}"

    def layer(name, default, choices):
        states = add(machine, "StateMachineLayer", name=name)
        entry = add(states, "EntryState", x=0, y=100)
        any_state = add(states, "AnyState", x=0, y=-100)
        add(states, "ExitState", x=200, y=-100)
        for index, (clip_name, op, value) in enumerate(choices):
            animation = board.find(f"LinearAnimation[@name='{clip_name}']")
            state = add(states, "AnimationState", animationId=animation.get("id"), reset="true",
                        x=160 + 180 * index, y=100)
            if clip_name == default:
                add(entry, "StateTransition", stateToId=state.get("id"))
            transition = add(any_state, "StateTransition", stateToId=state.get("id"), duration=0)
            condition = add(transition, "TransitionViewModelCondition", opValue=op)
            prop = add(condition, "TransitionPropertyViewModelComparator")
            number = add(prop, "BindablePropertyNumber")
            add(number, "DataBindContext", sourcePathIds=source, propertyKey=636)
            add(condition, "TransitionValueNumberComparator", value=value)

    build_expressions(board, add)
    build_body_gestures(board, add)
    build_walks(board, add)
    add_walk_upper(board, add)
    actions = ("Rest", "CampIdle", "Eating", "Happy", "Nod", "ShakeHead", "LookAround",
               "Listen", "WatchSky", "Tiptoe", "Hop", "SwayDance", "Bow", "March")
    choices = [(name, "equal", i) for i, name in enumerate(actions)]
    choices.extend((name, "equal", cycle["action"]) for name, cycle in WALK_CYCLES["cycles"].items())
    add_rest_layer(board, machine, [name for name, _, _ in choices if name != "Rest"], add)
    layer("Gesture", "CampIdle", choices)
    layer("Sprite scale", "NeutralScale", [("NeutralScale", "notEqual", 2), ("EatingPulse", "equal", 2)])
    add_facing(board, model, placement, add)
    return root
