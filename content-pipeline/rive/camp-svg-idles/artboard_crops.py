"""Shared SVG crops for the Rive artboards, their still frames and shadows."""

import json
from pathlib import Path

ARTBOARD_CROPS = json.loads(Path(__file__).with_name("artboard-crops.json").read_text())
