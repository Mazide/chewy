"""Detect foot sliding in the recorded walk (ffmpeg and NumPy required)."""

from pathlib import Path
import subprocess
import numpy as np

video = Path(__file__).parent / "exports" / "chewy-motion.mp4"
# The lowest light object alternates near, far, near in the 60-frame cycle.
# Ignore heel strike, toe-off and the outfit swap on frame 83.
for start, stop in [(50, 57), (62, 68), (73, 82)]:
    raw = subprocess.check_output(
        [
            "ffmpeg",
            "-loglevel",
            "error",
            "-i",
            str(video),
            "-vf",
            f"trim=start_frame={start}:end_frame={stop + 1},crop=1152:278:0:550",
            "-pix_fmt",
            "rgb24",
            "-f",
            "rawvideo",
            "-",
        ]
    )
    frames = np.frombuffer(raw, dtype=np.uint8).reshape(
        (stop - start + 1, 278, 1152, 3)
    )
    points = []
    for image in frames:
        y, x = np.where(
            (image[:, :, 0] > 149) & (image[:, :, 1] > 146) & (image[:, :, 2] < 181)
        )
        # Sample the ground edge only. The passing heel can be four pixels above it.
        sole = x[y >= y.max() - 3]
        assert 44 <= np.ptp(sole) <= 65, "Could not isolate a single boot"
        points.append([(sole.min() + sole.max()) / 2, y.max()])
    drift = np.ptp(points, axis=0)
    print(f"Frames {start}–{stop}: sole drift {drift[0]:.1f} × {drift[1]:.1f} px")
    assert max(drift) <= 4, "Check timing of placement against the stride"
