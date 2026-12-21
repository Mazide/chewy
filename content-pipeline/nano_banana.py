"""Single-call Nano Banana 3 image requests for camp assets. No retries.

Request shapes checked 2026-12-10 against aistudio.google.com/docs/image-generation
and live calls to generativelanguage.googleapis.com/v1beta.
"""

from __future__ import annotations

import argparse
import base64
import io
import json
import os
from pathlib import Path
import subprocess
import sys
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen

from PIL import Image


MODEL = "gemini-nano-banana-3"
ENDPOINT = "https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent"
KEY_ENV = "GEMINI_API_KEY"
KEYCHAIN_SERVICE = "chewy-gemini"
TIMEOUT_SECONDS = 580
ROOT = Path(__file__).resolve().parent
STYLE_PROMPT = ROOT / "prompts" / "camp-style.txt"
STYLE_REFERENCE = ROOT / "prompts" / "chewy-style-v1.png"
SCENE_REFERENCE = ROOT / "prompts" / "camp-scene.png"
BRIEF_MARKER = "Asset and stage:"
STAGE_EDIT = ("Image 3 defines this exact object. Keep its canvas, scale, camera, ground contacts, "
              "palette and unchanged parts in place. Change only {change}")
UPSCALE_SIZES = ("2K", "4K")
INPUT_TYPES = {".png": "image/png", ".jpg": "image/jpeg", ".jpeg": "image/jpeg", ".webp": "image/webp"}
OUTPUT_EXTENSIONS = {"image/png": "png", "image/jpeg": "jpg", "image/svg+xml": "svg"}
MASK_MINIMUM_SIDE = 512


class NanoBananaError(Exception):
    pass


def load_key() -> str:
    key = os.environ.get(KEY_ENV, "").strip()
    if key:
        return key
    try:
        found = subprocess.run(["security", "find-generic-password", "-s", KEYCHAIN_SERVICE, "-w"],
                               capture_output=True, text=True, check=False)
    except OSError:
        found = None
    key = found.stdout.strip() if found and found.returncode == 0 else ""
    if not key:
        raise NanoBananaError(f"No Gemini key: set {KEY_ENV} or add Keychain item {KEYCHAIN_SERVICE}")
    return key


def input_image(path: Path) -> Path:
    path = Path(path)
    if not path.is_file():
        raise NanoBananaError(f"Image not found: {path}")
    if path.suffix.lower() not in INPUT_TYPES:
        raise NanoBananaError(f"Unsupported image type: {path.name}")
    return path


def image_part(path: Path, reference_type: str | None = None, data: bytes | None = None) -> dict:
    part = {"inlineData": {"mimeType": INPUT_TYPES[Path(path).suffix.lower()],
                           "data": base64.b64encode(Path(path).read_bytes() if data is None else data).decode()}}
    if reference_type:
        part["imageMetadata"] = {"referenceType": reference_type}
    return part


def load_image(path: Path) -> Image.Image:
    with Image.open(path) as image:
        return image.copy()


def png_bytes(image: Image.Image) -> bytes:
    buffer = io.BytesIO()
    image.save(buffer, "PNG")
    return buffer.getvalue()


def style_text(brief: str) -> str:
    template = STYLE_PROMPT.read_text(encoding="utf-8")
    if BRIEF_MARKER not in template:
        raise NanoBananaError(f"{STYLE_PROMPT.name} has no '{BRIEF_MARKER}' block")
    brief = brief.strip()
    if not brief:
        raise NanoBananaError("Brief is empty")
    return template.split(BRIEF_MARKER)[0] + brief


def request_body(parts: list, *, image_config: dict | None = None, modalities=("IMAGE",),
                 thinking: str | None = None) -> dict:
    config: dict = {"responseModalities": list(modalities)}
    if image_config:
        config["imageConfig"] = image_config
    if thinking:
        config["thinkingConfig"] = {"thinkingLevel": thinking}
    return {"contents": [{"parts": parts}], "generationConfig": config}


def keyposes_request(master: Path, brief: str) -> tuple[dict, list[Path], str]:
    images = [input_image(master)]
    poses = [line.strip() for line in brief.splitlines() if line.strip()]
    if len(poses) not in (4, 8):
        raise NanoBananaError("Provide four or eight poses, one per line")
    columns = len(poses) // 2
    instructions = (
        f"Draw a character animation reference sheet with {columns} columns and 2 rows. "
        "Use the attached character as the sole design reference. Keep the proportions, "
        "costume, flat palette, hand-drawn line weight and identity identical across cells. "
        "Keep the camera, crop, scale and ground line fixed. Fit the entire subject in each cell. "
        "White background, no text, grid lines, decorations, props or frame numbers. "
        "Draw these key poses in reading order, left to right, top to bottom.\n"
    )
    text = instructions + "\n".join(f"{i}. {pose}" for i, pose in enumerate(poses, 1))
    config = {"aspectRatio": "4:3" if columns == 4 else "1:1"}
    body = request_body([image_part(images[0]), {"text": text}], image_config=config)
    return body, images, text


def sprite_request(brief: str, style_reference: Path, master: Path | None = None) -> tuple[dict, list[Path], str]:
    images = [input_image(SCENE_REFERENCE), input_image(style_reference)] + ([input_image(master)] if master else [])
    text = style_text(brief)
    body = request_body([image_part(p) for p in images] + [{"text": text}],
                        image_config={"aspectRatio": "1:1", "background": "TRANSPARENT"})
    return body, images, text


def stage_brief(brief: str, change: str) -> str:
    change = change.strip()
    if not change:
        raise NanoBananaError("Describe what changes in this stage")
    edit = STAGE_EDIT.format(change=change)
    lines = [line for line in brief.strip().splitlines() if not line.startswith("Variation or edit:")]
    return "\n".join(lines + ["Variation or edit: " + edit])


def layers_request(source: Path, layer_names: list[str]) -> tuple[dict, list[Path], str]:
    source = input_image(source)
    names = [name.strip() for name in layer_names if name.strip()]
    if not 2 <= len(names) <= 5:
        raise NanoBananaError("Give 2 to 5 layer descriptions")
    flat = flatten(load_image(source))
    lines = [f"Decompose this sprite into {len(names) + 1} full-canvas registered layers, back to front, "
             "preserving canvas alignment. Do not re-center, enlarge or crop any layer.",
             "Layer 1: plain white background plate with everything removed."]
    lines += [f"Layer {index}: only {name}, on a transparent background at the original position, "
              "with parts hidden behind other layers painted in." for index, name in enumerate(names, 2)]
    text = " ".join(lines)
    body = request_body([image_part(source.with_suffix(".png"), data=png_bytes(flat)), {"text": text}],
                        image_config={"imageSize": "1K"}, modalities=("TEXT", "IMAGE"), thinking="HIGH")
    return body, [source], text


def svg_request(source: Path, groups: list[str]) -> tuple[dict, list[Path], str]:
    source = input_image(source)
    groups = [group.strip() for group in groups if group.strip()]
    if not groups:
        raise NanoBananaError("Give at least one group name")
    text = ("Convert this game sprite into a layered editable SVG. Use pure vector paths with flat fills and dark "
            f"outlines, no embedded raster. Name groups: {', '.join(groups)}. Keep the transparent background and "
            "the exact positions.")
    body = request_body([image_part(source), {"text": text}],
                        image_config={"task": "SVG_LAYERING", "imageSize": "1K"}, modalities=("TEXT", "IMAGE"))
    return body, [source], text


def flatten(image: Image.Image) -> Image.Image:
    image = image.convert("RGBA")
    flat = Image.new("RGB", image.size, "white")
    flat.paste(image, (0, 0), image)
    return flat


def mask_request(base: Path, mask: Path, change: str) -> tuple[dict, list[Path], str]:
    base, mask = input_image(base), input_image(mask)
    if mask.suffix.lower() != ".png":
        raise NanoBananaError("Mask must be a PNG")
    change = change.strip()
    if not change:
        raise NanoBananaError("Describe the edit")
    base_image, mask_image = load_image(base), load_image(mask)
    if base_image.size != mask_image.size:
        raise NanoBananaError(f"Mask {mask_image.size} must match base {base_image.size}")
    if min(base_image.size) < MASK_MINIMUM_SIDE:
        raise NanoBananaError(f"Base must be at least {MASK_MINIMUM_SIDE} px on each side")
    binary = mask_image.convert("L").point(lambda value: 255 if value > 127 else 0)
    if not binary.getbbox():
        raise NanoBananaError("Mask has no white pixels to edit")
    parts = [image_part(base.with_suffix(".png"), "BASE_IMAGE", png_bytes(flatten(base_image))),
             image_part(mask, "MASK", png_bytes(binary.convert("RGB"))), {"text": change}]
    return request_body(parts), [base, mask], change


def restore_alpha(edited: bytes, base: Path) -> bytes:
    """Mask edits come back opaque; the sprite keeps the alpha of the image it was edited from."""
    source = load_image(base).convert("RGBA")
    result = Image.open(io.BytesIO(edited)).convert("RGB")
    if result.size != source.size:
        raise NanoBananaError(f"Edited image {result.size} does not match base {source.size}")
    result.putalpha(source.getchannel("A"))
    return png_bytes(result)


def upscale_request(source: Path, size: str) -> tuple[dict, list[Path], str]:
    source = input_image(source)
    if size not in UPSCALE_SIZES:
        raise NanoBananaError(f"Upscale size must be one of {', '.join(UPSCALE_SIZES)}")
    return request_body([image_part(source)], image_config={"task": "UPSCALE", "imageSize": size}), [source], ""


def send(body: dict, key: str) -> dict:
    request = Request(ENDPOINT.format(model=MODEL), data=json.dumps(body).encode(),
                      headers={"Content-Type": "application/json", "x-goog-api-key": key})
    try:
        with urlopen(request, timeout=TIMEOUT_SECONDS) as response:
            return json.load(response)
    except HTTPError as error:
        detail = error.read().decode("utf-8", "replace")[:600].replace(key, "***")
        raise NanoBananaError(f"HTTP {error.code}: {detail}") from None
    except (URLError, TimeoutError, ValueError) as error:
        raise NanoBananaError(f"Request failed: {str(error).replace(key, '***')}") from None


def response_files(response: dict) -> list[tuple[str, bytes]]:
    candidates = response.get("candidates") or [{}]
    parts = (candidates[0].get("content") or {}).get("parts") or []
    files = []
    for part in parts:
        inline = part.get("inlineData")
        if part.get("thought") or not inline:
            continue
        extension = OUTPUT_EXTENSIONS.get(inline.get("mimeType"))
        if extension:
            files.append((extension, base64.b64decode(inline["data"])))
    if not files:
        reason = candidates[0].get("finishReason") or (response.get("promptFeedback") or {}).get("blockReason")
        raise NanoBananaError(f"No image in response (finish: {reason})")
    return files


def manifest(body: dict, images: list[Path], text: str) -> str:
    config = {key: value for key, value in body["generationConfig"].items() if key != "responseModalities"}
    return "\n".join([MODEL, "config: " + json.dumps(config, ensure_ascii=False, sort_keys=True),
                      "images: " + ", ".join(str(path) for path in images), text]) + "\n"


def save(out: Path, files: list[tuple[str, bytes]], body: dict, images: list[Path], text: str) -> list[Path]:
    """Write results as <out>.<ext>, or <out>-NN.<ext> when several parts share one extension."""
    out = Path(out)
    stem = out.with_suffix("") if out.suffix else out
    stem.parent.mkdir(parents=True, exist_ok=True)
    counts: dict[str, int] = {}
    for extension, _ in files:
        counts[extension] = counts.get(extension, 0) + 1
    numbered = len(files) > 1 and any(count > 1 for count in counts.values())
    paths = []
    for index, (extension, data) in enumerate(files, 1):
        name = f"{stem.name}-{index:02d}.{extension}" if numbered else f"{stem.name}.{extension}"
        path = stem.parent / name
        if path.exists():
            raise NanoBananaError(f"Refusing to overwrite {path}")
        paths.append(path)
    for path, (_, data) in zip(paths, files):
        path.write_bytes(data)
    (stem.parent / (stem.name + "-prompt.txt")).write_text(manifest(body, images, text), encoding="utf-8")
    return paths


def run(args: argparse.Namespace) -> list[Path]:
    base = None
    if args.command == "keyposes":
        body, images, text = keyposes_request(args.master, args.brief)
    elif args.command == "sprite":
        body, images, text = sprite_request(args.brief, args.style_reference)
    elif args.command == "stage":
        body, images, text = sprite_request(stage_brief(args.brief, args.change), args.style_reference, args.master)
    elif args.command == "layers":
        body, images, text = layers_request(args.source, args.layer)
    elif args.command == "svg":
        body, images, text = svg_request(args.source, args.group)
    elif args.command == "mask-edit":
        body, images, text = mask_request(args.base, args.mask, args.change)
        base = args.base
    else:
        body, images, text = upscale_request(args.source, args.size)
    out = Path(args.out)
    if out.suffix:
        out = out.with_suffix("")
    if (out.parent / (out.name + "-prompt.txt")).exists():
        raise NanoBananaError(f"Refusing to overwrite results at {out}")
    files = response_files(send(body, load_key()))
    if base:
        files = [("png", restore_alpha(files[0][1], base))]
    return save(out, files, body, images, text)


def brief_argument(value: str) -> str:
    return Path(value[1:]).read_text(encoding="utf-8") if value.startswith("@") else value


def parser() -> argparse.ArgumentParser:
    root = argparse.ArgumentParser(description="Nano Banana 3 requests for camp assets. Every call is paid.")
    commands = root.add_subparsers(dest="command", required=True)

    def command(name: str, description: str) -> argparse.ArgumentParser:
        sub = commands.add_parser(name, help=description)
        sub.add_argument("--out", required=True, help="Result path without extension")
        return sub

    brief_help = "Four brief lines starting with 'Asset and stage:', or @file"
    poses = command("keyposes", "One reference sheet with four or eight character poses")
    poses.add_argument("--master", required=True, type=Path)
    poses.add_argument("--brief", required=True, type=brief_argument, help="One pose per line or @file")
    sprite = command("sprite", "One transparent sprite from the shared camp style prompt")
    sprite.add_argument("--brief", required=True, type=brief_argument, help=brief_help)
    sprite.add_argument("--style-reference", default=STYLE_REFERENCE, type=Path, help="Override Chewy Art Style v1 sheet")
    stage = command("stage", "Another stage of an approved master sprite")
    stage.add_argument("--brief", required=True, type=brief_argument, help=brief_help)
    stage.add_argument("--style-reference", default=STYLE_REFERENCE, type=Path)
    stage.add_argument("--master", required=True, type=Path)
    stage.add_argument("--change", required=True, help="The physical change, completing 'Change only ...'")
    layers = command("layers", "Split a sprite into registered full-canvas PNG layers")
    layers.add_argument("--source", required=True, type=Path)
    layers.add_argument("--layer", required=True, action="append", help="Layer content, back to front; repeat")
    svg = command("svg", "Draft layered SVG of a sprite (a redraw, not a trace)")
    svg.add_argument("--source", required=True, type=Path)
    svg.add_argument("--group", required=True, action="append", help="SVG group name; repeat")
    mask = command("mask-edit", "Change only the white area of a mask; alpha comes from the base")
    mask.add_argument("--base", required=True, type=Path)
    mask.add_argument("--mask", required=True, type=Path)
    mask.add_argument("--change", required=True)
    upscale = command("upscale", "Upscale an image")
    upscale.add_argument("--source", required=True, type=Path)
    upscale.add_argument("--size", default="2K", choices=UPSCALE_SIZES)
    return root


def main(argv: list[str] | None = None) -> int:
    try:
        for path in run(parser().parse_args(argv)):
            print(path)
    except NanoBananaError as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
