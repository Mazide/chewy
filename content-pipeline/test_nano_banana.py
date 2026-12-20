import base64
import contextlib
import io
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from PIL import Image

import nano_banana
from nano_banana import NanoBananaError


SECRET = "test-gemini-key-000"
BRIEF = ("Asset and stage: A ripe tomato vine on a trellis.\nDefining detail: Red fruit.\n"
         "Construction: Two stakes.\nVariation or edit: Open foliage.")


def png(size=(600, 600), color=(200, 60, 40, 255), mode="RGBA") -> bytes:
    buffer = io.BytesIO()
    Image.new(mode, size, color).save(buffer, "PNG")
    return buffer.getvalue()


def inline(mime: str, data: bytes) -> dict:
    return {"inlineData": {"mimeType": mime, "data": base64.b64encode(data).decode()}}


def reply(*parts: dict) -> dict:
    return {"candidates": [{"content": {"parts": list(parts)}, "finishReason": "STOP"}]}


class NanoBananaTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.dir = Path(directory.name)
        (self.dir / "style.txt").write_text("Shared style.\n\nAsset and stage: [what].\nDefining detail: [x].\n")
        for name in ("scene.png", "accepted.png", "master.png"):
            (self.dir / name).write_bytes(png())
        mask = Image.new("L", (600, 600), 0)
        mask.paste(255, (100, 100, 200, 200))
        mask.save(self.dir / "mask.png")
        for target, value in (("STYLE_PROMPT", self.dir / "style.txt"), ("SCENE_REFERENCE", self.dir / "scene.png")):
            patcher = patch.object(nano_banana, target, value)
            patcher.start()
            self.addCleanup(patcher.stop)
        environment = patch.dict(os.environ, {"GEMINI_API_KEY": SECRET}, clear=True)
        environment.start()
        self.addCleanup(environment.stop)
        self.sent = []
        self.response = reply(inline("image/png", png()))
        sender = patch.object(nano_banana, "send", side_effect=self.fake_send)
        sender.start()
        self.addCleanup(sender.stop)

    def fake_send(self, body, key):
        self.sent.append((body, key))
        return self.response

    def cli(self, *arguments):
        output, errors = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(output), contextlib.redirect_stderr(errors):
            code = nano_banana.main([str(a) for a in arguments])
        return code, output.getvalue(), errors.getvalue()

    def test_keyposes_one_call_per_sheet(self):
        for count, ratio in [(4, "1:1"), (8, "2:1")]:
            brief = "\n".join(f"Pose {i}" for i in range(count))
            code, _, _ = self.cli("keyposes", "--master", self.dir / "master.png",
                                  "--brief", brief, "--out", self.dir / f"poses-{count}")
            self.assertEqual(code, 0)
            body, _ = self.sent[-1]
            self.assertEqual(body["generationConfig"]["imageConfig"]["aspectRatio"], ratio)
            image, prompt = body["contents"][0]["parts"]
            self.assertIn("inlineData", image)
            self.assertIn(f"{count}. Pose {count-1}", prompt["text"])
        self.assertEqual(len(self.sent), 2)

    def test_keyposes_invalid_count_is_free(self):
        with self.assertRaises(nano_banana.NanoBananaError):
            nano_banana.keyposes_request(self.dir / "master.png", "Only one pose")
        self.assertFalse(self.sent)

    def test_sprite_sends_style_prompt_references_and_transparent_background(self):
        code, output, _ = self.cli("sprite", "--brief", BRIEF, "--style-reference", self.dir / "accepted.png",
                                   "--out", self.dir / "out" / "03-ripe")
        self.assertEqual(code, 0)
        body, key = self.sent[0]
        self.assertEqual(key, SECRET)
        parts = body["contents"][0]["parts"]
        self.assertEqual([("inlineData" in p) for p in parts], [True, True, False])
        self.assertEqual(parts[-1]["text"], "Shared style.\n\n" + BRIEF)
        self.assertEqual(body["generationConfig"]["imageConfig"], {"aspectRatio": "1:1", "background": "TRANSPARENT"})
        self.assertTrue((self.dir / "out" / "03-ripe.png").is_file())
        self.assertIn("03-ripe.png", output)

    def test_stage_attaches_master_third_and_replaces_the_edit_line(self):
        self.cli("stage", "--brief", BRIEF, "--style-reference", self.dir / "accepted.png",
                 "--master", self.dir / "master.png", "--change", "the fruit: replace with blossoms.",
                 "--out", self.dir / "02")
        parts = self.sent[0][0]["contents"][0]["parts"]
        self.assertEqual(len(parts), 4)
        text = parts[-1]["text"]
        self.assertNotIn("Open foliage", text)
        self.assertIn("Variation or edit: Image 3 defines this exact object.", text)
        self.assertTrue(text.endswith("Change only the fruit: replace with blossoms."))

    def test_manifest_records_model_config_images_and_prompt_without_the_key(self):
        self.cli("sprite", "--brief", BRIEF, "--style-reference", self.dir / "accepted.png", "--out", self.dir / "a")
        manifest = (self.dir / "a-prompt.txt").read_text()
        self.assertTrue(manifest.startswith("gemini-nano-banana-3\nconfig: "))
        self.assertIn("accepted.png", manifest)
        self.assertIn(BRIEF, manifest)
        self.assertNotIn(SECRET, manifest)

    def test_invalid_inputs_fail_before_any_paid_call(self):
        cases = [
            ("sprite", "--brief", " ", "--style-reference", self.dir / "accepted.png", "--out", self.dir / "x"),
            ("sprite", "--brief", BRIEF, "--style-reference", self.dir / "missing.png", "--out", self.dir / "x"),
            ("layers", "--source", self.dir / "master.png", "--layer", "only one", "--out", self.dir / "x"),
            ("mask-edit", "--base", self.dir / "master.png", "--mask", self.dir / "missing.png", "--change", "c",
             "--out", self.dir / "x"),
        ]
        for case in cases:
            code, _, errors = self.cli(*case)
            self.assertEqual(code, 1, case)
            self.assertTrue(errors.startswith("error: "))
        self.assertEqual(self.sent, [])

    def test_mask_must_match_base_size_and_contain_an_edit_area(self):
        Image.new("L", (300, 300), 255).save(self.dir / "small.png")
        Image.new("L", (600, 600), 0).save(self.dir / "black.png")
        for mask in ("small.png", "black.png"):
            with self.assertRaises(NanoBananaError):
                nano_banana.mask_request(self.dir / "master.png", self.dir / mask, "change")

    def test_mask_edit_tags_images_sends_opaque_base_and_restores_alpha(self):
        base = Image.new("RGBA", (600, 600), (0, 0, 0, 0))
        base.paste((200, 60, 40, 255), (50, 50, 300, 300))
        base.save(self.dir / "master.png")
        self.response = reply(inline("image/jpeg", self.jpeg((600, 600))))
        code, _, _ = self.cli("mask-edit", "--base", self.dir / "master.png", "--mask", self.dir / "mask.png",
                              "--change", "Make the fruit green.", "--out", self.dir / "edited")
        self.assertEqual(code, 0)
        parts = self.sent[0][0]["contents"][0]["parts"]
        self.assertEqual([p.get("imageMetadata", {}).get("referenceType") for p in parts], ["BASE_IMAGE", "MASK", None])
        sent_base = Image.open(io.BytesIO(base64.b64decode(parts[0]["inlineData"]["data"])))
        self.assertEqual(sent_base.mode, "RGB")
        self.assertEqual(sent_base.getpixel((5, 5)), (255, 255, 255))
        result = Image.open(self.dir / "edited.png")
        self.assertEqual(result.mode, "RGBA")
        self.assertEqual(result.getchannel("A").tobytes(), base.getchannel("A").tobytes())

    def test_layers_request_asks_for_registered_layers_with_high_thinking(self):
        self.response = reply(inline("image/jpeg", self.jpeg()), inline("image/png", png()), inline("image/png", png()))
        code, output, _ = self.cli("layers", "--source", self.dir / "master.png", "--layer", "the trellis",
                                   "--layer", "the fruit", "--out", self.dir / "layer")
        self.assertEqual(code, 0)
        body = self.sent[0][0]
        self.assertEqual(body["generationConfig"]["thinkingConfig"], {"thinkingLevel": "HIGH"})
        self.assertNotIn("background", body["generationConfig"]["imageConfig"])
        self.assertIn("Layer 3: only the fruit", body["contents"][0]["parts"][-1]["text"])
        self.assertEqual(sorted(p.name for p in self.dir.glob("layer-0*")), ["layer-01.jpg", "layer-02.png", "layer-03.png"])

    def test_svg_task_saves_svg_and_preview_and_skips_tool_and_thought_parts(self):
        self.response = reply({"toolCall": {}, "thoughtSignature": "s"}, {"thought": True, **inline("image/png", png())},
                              inline("image/svg+xml", b"<svg/>"), inline("image/png", png()))
        self.cli("svg", "--source", self.dir / "master.png", "--group", "soil", "--group", "fruit", "--out", self.dir / "t")
        config = self.sent[0][0]["generationConfig"]
        self.assertEqual(config["imageConfig"]["task"], "SVG_LAYERING")
        self.assertEqual(config["responseModalities"], ["TEXT", "IMAGE"])
        self.assertEqual((self.dir / "t.svg").read_bytes(), b"<svg/>")
        self.assertTrue((self.dir / "t.png").is_file())

    def test_upscale_sends_only_the_image(self):
        self.cli("upscale", "--source", self.dir / "master.png", "--size", "4K", "--out", self.dir / "big")
        body = self.sent[0][0]
        self.assertEqual(len(body["contents"][0]["parts"]), 1)
        self.assertEqual(body["generationConfig"]["imageConfig"], {"task": "UPSCALE", "imageSize": "4K"})

    def test_existing_results_are_never_overwritten_or_regenerated(self):
        arguments = ("sprite", "--brief", BRIEF, "--style-reference", self.dir / "accepted.png", "--out", self.dir / "a")
        self.assertEqual(self.cli(*arguments)[0], 0)
        code, _, errors = self.cli(*arguments)
        self.assertEqual(code, 1)
        self.assertIn("Refusing to overwrite", errors)
        self.assertEqual(len(self.sent), 1)

    def test_response_without_image_reports_finish_reason(self):
        with self.assertRaisesRegex(NanoBananaError, "SAFETY"):
            nano_banana.response_files({"candidates": [{"finishReason": "SAFETY"}]})

    def test_missing_key_is_reported_without_a_call(self):
        with patch.dict(os.environ, {}, clear=True), patch("nano_banana.subprocess.run", side_effect=OSError):
            code, _, errors = self.cli("upscale", "--source", self.dir / "master.png", "--out", self.dir / "big")
        self.assertEqual(code, 1)
        self.assertIn("No Gemini key", errors)
        self.assertEqual(self.sent, [])

    @staticmethod
    def jpeg(size=(600, 600)) -> bytes:
        buffer = io.BytesIO()
        Image.new("RGB", size, (90, 160, 60)).save(buffer, "JPEG")
        return buffer.getvalue()


class SendTests(unittest.TestCase):
    def test_key_travels_in_header_and_is_masked_in_errors(self):
        from urllib.error import HTTPError
        seen = {}

        def failing(request, timeout):
            seen["url"], seen["key"] = request.full_url, request.get_header("X-goog-api-key")
            raise HTTPError(request.full_url, 400, "Bad", {}, io.BytesIO(f"bad key {SECRET}".encode()))

        with patch("nano_banana.urlopen", side_effect=failing), self.assertRaises(NanoBananaError) as caught:
            nano_banana.send({"contents": []}, SECRET)
        self.assertNotIn(SECRET, seen["url"])
        self.assertEqual(seen["key"], SECRET)
        self.assertNotIn(SECRET, str(caught.exception))
        self.assertIn("HTTP 400", str(caught.exception))


if __name__ == "__main__":
    unittest.main()
