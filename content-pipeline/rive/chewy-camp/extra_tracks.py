"""Write the keyed Rive timelines for Chewy's additional workshop gestures."""


def new_clip(board, add, name, duration, loop=False):
    return add(board, "LinearAnimation", name=name, fps=24, duration=duration,
               loopValue="loop" if loop else "oneShot")


def set_track(clip, add, target_id, prop, keys, interpolation="linear"):
    """Set a numeric track using local rig values and frames at the clip's FPS."""
    target = clip.find(f"KeyedObject[@objectId='{target_id}']")
    if target is None:
        target = add(clip, "KeyedObject", objectId=target_id)
    track = target.find(f"KeyedProperty[@property='{prop}']")
    if track is None:
        track = add(target, "KeyedProperty", property=prop)
    else:
        for key in list(track):
            track.remove(key)
    for frame, value in keys:
        key = add(track, "KeyFrameDouble", frame=frame, value=f"{value:.8g}",
                  interpolationType=interpolation)
        if interpolation == "cubic":
            add(key, "CubicEaseInterpolator", x1=.34, y1=0, x2=.66, y2=1)
    return track
