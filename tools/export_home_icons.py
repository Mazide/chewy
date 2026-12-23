"""Paints the drawings of export_home_icons.mjs at the two sizes of an iPhone.

A palette of 128 colours without dithering cannot be told from the full colours at this size,
and all the icons together weigh a third of what they would.
"""
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from io import BytesIO
from pathlib import Path

from PIL import Image

drawings, folder = map(Path, sys.argv[1:])


def paint(drawing):
    png = subprocess.run(["rsvg-convert", "-w", "720", drawing], capture_output=True, check=True).stdout
    large = Image.open(BytesIO(png)).convert("RGB")
    for suffix, size in (("@2x", 120), ("@3x", 180)):
        icon = large.resize((size, size), Image.Resampling.LANCZOS)
        icon = icon.quantize(128, kmeans=3, dither=Image.Dither.NONE)
        icon.save(folder / f"{drawing.stem}{suffix}.png", optimize=True)


with ThreadPoolExecutor(8) as workers:
    list(workers.map(paint, drawings.glob("*.svg")))
