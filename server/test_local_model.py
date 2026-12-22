"""The local model behind Ollama: what is asked, what is believed. No call leaves the test."""

import copy
import http.client
import io
import json
import os
import unittest
import urllib.error
from unittest.mock import patch

from server import analyzer, local_model


def meal(photos=1, **words):
    return {
        "photos": [{"id": f"photo-{index}", "mimeType": "image/jpeg", "dataBase64": f"cGhvdG8{index}"}
                   for index in range(1, photos + 1)],
        "userInput": {"dishName": "", "notes": "", "portion": "", **words},
        "firstPhotoAddedAt": "2026-10-29T12:00:00Z", "localDate": "2026-10-29", "timeZone": "Europe/London",
    }


def product(en="tomato", ru="помидор", groups=("vegetablesFruit",), sure=True, **more):
    return {"en": en, "ru": ru, "groups": list(groups), "sure": sure, **more}


def form(*products, kind="food", dish="Обед", hidden=()):
    return {"seen": "A plate.", "kind": kind, "products": list(products), "dish": dish, "hidden": list(hidden)}


def reply(value, **envelope):
    content = value if type(value) is str else json.dumps(value, ensure_ascii=False)
    return io.BytesIO(json.dumps({
        "model": "m", "message": {"role": "assistant", "content": content}, "done": True, "done_reason": "stop",
        **envelope}).encode())


class LocalModelTests(unittest.TestCase):
    def ask(self, value, request=None, **envelope):
        with patch.object(local_model._OPENER, "open", return_value=reply(value, **envelope)) as call:
            result = analyzer.analyze(request or meal(), provider="ollama", model="qwen:4b", timeout=9)
        self.sent = json.loads(call.call_args.args[0].data)
        self.call = call.call_args
        return result

    def refused(self, value, request=None, **envelope):
        with self.assertRaises(analyzer.AnalysisError) as caught:
            self.ask(value, request, **envelope)
        return caught.exception.code

    def test_the_request_holds_the_photos_the_form_and_no_date_of_the_meal(self):
        with patch.dict(os.environ, {"OLLAMA_HOST": ""}):
            result = self.ask(form(product()), meal(portion="большая"))
        self.assertEqual(self.call.args[0].full_url, "http://127.0.0.1:11434/api/chat")
        self.assertEqual(self.call.kwargs["timeout"], 9)
        self.assertEqual((self.sent["model"], self.sent["stream"], self.sent["think"]), ("qwen:4b", False, False))
        self.assertEqual(self.sent["messages"][1]["images"], ["cGhvdG81"])
        self.assertEqual(self.sent["options"]["presence_penalty"], 0)
        fields = self.sent["format"]["properties"]["products"]["items"]["properties"]
        self.assertNotIn("photos", fields)
        self.assertNotIn("from", fields)
        text = json.dumps(self.sent, ensure_ascii=False)
        for private in ("2026-10-29", "Europe/London", "photo-1", "большая"):
            self.assertNotIn(private, text)
        self.assertEqual(result["provenance"], {
            "provider": "ollama", "model": "qwen:4b", "promptVersion": local_model.PROMPT_VERSION,
            "rulesVersion": analyzer.RULES_VERSION})

    def test_a_plain_answer_becomes_evidence(self):
        result = self.ask(form(
            product(), product("chickpeas", "Нут", ("protein", "fiberRichCarbs")),
            product("sesame", "кунжут", ("unsaturatedFats",), sure=False), hidden=["состав соуса"]))
        self.assertEqual(result["outcome"], "food")
        self.assertEqual([item["label"] for item in result["components"]], ["помидор", "нут", "кунжут"])
        self.assertEqual({item["photoIds"][0] for item in result["components"]}, {"photo-1"})
        self.assertEqual(result["assessment"]["directions"], {
            "protein": "present", "fiberRichCarbs": "present", "unsaturatedFats": "unknown",
            "vegetablesFruit": "present"})
        self.assertEqual(result["unknowns"], ["состав соуса"])

    def test_several_photos_are_named_for_the_model_and_found_again(self):
        result = self.ask(form(product(photos=["p2", "p2", "p9"]), product("egg", "яйцо", ("protein",), photos=[])),
                          meal(photos=2))
        fields = self.sent["format"]["properties"]["products"]["items"]["properties"]
        self.assertEqual(fields["photos"]["items"]["enum"], ["p1", "p2"])
        # A food no photo shows and nobody named has no evidence.
        self.assertEqual([(item["label"], item["photoIds"]) for item in result["components"]],
                         [("помидор", ["photo-2"])])

    def test_words_of_the_person_count_only_when_there_are_any(self):
        oil = product("olive oil", "оливковое масло", ("unsaturatedFats",), **{"from": "words"})
        said = self.ask(form(product(**{"from": "photo"}), oil), meal(notes="Заправлено оливковым маслом"))
        self.assertIn("Заправлено оливковым маслом", self.sent["messages"][1]["content"])
        self.assertEqual((said["components"][1]["source"], said["components"][1]["photoIds"]), ("user", []))
        self.assertEqual(said["assessment"]["directions"]["unsaturatedFats"], "present")
        # Nobody wrote anything: the same line is a guess about the photo.
        silent = self.ask(form(product(), oil))
        self.assertEqual((silent["components"][1]["source"], silent["components"][1]["certainty"]), ("image", "uncertain"))
        self.assertEqual(silent["assessment"]["directions"]["unsaturatedFats"], "unknown")

    def test_a_photo_does_not_prove_whole_grain_or_the_kind_of_fat(self):
        cases = [
            ("white bread", ["fiberRichCarbs"], [], "clear"), ("rice", ["fiberRichCarbs"], [], "clear"),
            ("french fries", ["fiberRichCarbs", "vegetablesFruit"], ["vegetablesFruit"], "clear"),
            ("whole grain bread", ["fiberRichCarbs"], ["fiberRichCarbs"], "uncertain"),
            ("brown rice", ["fiberRichCarbs"], ["fiberRichCarbs"], "uncertain"),
            ("butter", ["unsaturatedFats"], [], "clear"), ("salad dressing", ["unsaturatedFats"], ["unsaturatedFats"], "uncertain"),
            ("buckwheat", ["fiberRichCarbs"], ["fiberRichCarbs"], "clear"), ("walnuts", ["unsaturatedFats"], ["unsaturatedFats"], "clear"),
        ]
        for name, groups, kept, certainty in cases:
            with self.subTest(name=name):
                item = self.ask(form(product(name, "продукт", groups)))["components"][0]
                self.assertEqual((item["directions"], item["certainty"]), (kept, certainty))
        # The person knows what they ate.
        rice = product("brown rice", "бурый рис", ("fiberRichCarbs",), **{"from": "words"})
        self.assertEqual(self.ask(form(rice), meal(notes="рис бурый"))["components"][0]["certainty"], "clear")

    def test_repairs_only_take_away(self):
        result = self.ask(form(
            product(ru="  Помидор\n черри "), product(ru="помидор черри"), product(en="", ru=""), "tomato",
            product("cucumber", "огурец", ("vegetablesFruit", "sugar", "vegetablesFruit"), sure="yes"),
            dish="", hidden=["огурец", "состав соуса", "состав соуса", 7, ""]))
        self.assertEqual([item["label"] for item in result["components"]], ["помидор черри", "огурец"])
        self.assertEqual(result["components"][1]["directions"], ["vegetablesFruit"])
        self.assertEqual(result["components"][1]["certainty"], "uncertain")
        self.assertEqual(result["dishName"], "Блюдо")
        self.assertEqual(result["unknowns"], ["состав соуса"])

    def test_answers_that_contradict_themselves_ask_for_details(self):
        for value in (form(), form(product(), kind="not_food"), form(product(), kind="unclear"), form(kind="unclear")):
            with self.subTest(form=value):
                result = self.ask(value)
                self.assertEqual(result["outcome"], "insufficient_evidence")
                self.assertEqual(set(result["assessment"]["directions"].values()), {"unknown"})
                self.assertEqual({item["certainty"] for item in result["components"]} - {"uncertain"}, set())
                self.assertEqual(result["unknowns"], ["состав блюда"])
        self.assertEqual(self.ask(form(kind="not_food"))["outcome"], "non_food")

    def test_no_answer_can_break_the_contract(self):
        junk = [None, 1, "x", [], {}, True, ["p1"], "protein", "a\u0000b", "я" * 500]
        for field in ("en", "ru", "groups", "sure", "photos", "from"):
            for value in junk:
                item = product(photos=["p1"], **{"from": "photo"})
                item[field] = value
                with self.subTest(field=field, value=value):
                    self.ask(form(item, copy.deepcopy(item)), meal(photos=2, notes="нут"))
        for field in ("dish", "hidden", "seen"):
            for value in junk:
                with self.subTest(field=field, value=value):
                    self.ask({**form(product()), field: value})
        self.assertLessEqual(len(self.ask(form(*[product(ru=f"продукт {n}") for n in range(40)]))["components"]), 16)

    def test_what_is_no_form_is_refused(self):
        for value in ("not json", [], {"kind": "food"}, form(kind="dish"), {**form(), "products": "eggs"}):
            with self.subTest(value=value):
                self.assertEqual(self.refused(value), "provider_invalid_response")
        self.assertEqual(self.refused(form(product()), done_reason="length"), "provider_invalid_response")
        self.assertEqual(self.refused(form(product()), done=False), "provider_invalid_response")
        self.assertEqual(self.refused(form(product()), message=None), "provider_invalid_response")

    def test_troubles_of_the_service_have_stable_codes(self):
        def http_error(status):
            return urllib.error.HTTPError("http://ollama", status, "secret detail", {}, io.BytesIO(b"secret"))
        cases = [
            (http_error(404), "provider_model_not_found", False), (http_error(400), "provider_request_rejected", False),
            (http_error(503), "provider_unavailable", True), (http_error(499), "provider_unavailable", True),
            (TimeoutError(), "provider_timeout", True), (urllib.error.URLError(TimeoutError()), "provider_timeout", True),
            (urllib.error.URLError(ConnectionRefusedError()), "provider_network_error", True),
            (http.client.IncompleteRead(b""), "provider_network_error", True),
        ]
        for error, code, retry in cases:
            with self.subTest(code=code), patch.object(local_model._OPENER, "open", side_effect=error):
                with self.assertRaises(analyzer.AnalysisError) as caught:
                    analyzer.analyze(meal(), provider="ollama", model="qwen:4b")
                self.assertEqual((str(caught.exception), caught.exception.retryable), (code, retry))

    def test_the_check_before_the_start(self):
        for capabilities, code in ((["completion", "vision"], None), (["completion"], "provider_model_without_vision"),
                                   (None, "provider_model_without_vision")):
            answer = io.BytesIO(json.dumps({"capabilities": capabilities}).encode())
            with self.subTest(capabilities=capabilities), patch.object(local_model._OPENER, "open", return_value=answer):
                if code is None:
                    self.assertIsNone(local_model.check("qwen:4b"))
                else:
                    with self.assertRaises(analyzer.AnalysisError) as caught:
                        local_model.check("qwen:4b")
                    self.assertEqual(caught.exception.code, code)
        for name in ("", "bad name", "../etc", None):
            with self.subTest(name=name), self.assertRaises(analyzer.AnalysisError) as caught:
                local_model.check(name)
            self.assertEqual(caught.exception.code, "invalid_provider_config")

    def test_the_address_of_the_service_is_written_as_ollama_takes_it(self):
        cases = {
            "": "http://127.0.0.1:11434", "0.0.0.0": "http://127.0.0.1:11434", "localhost:9000": "http://localhost:9000",
            "0.0.0.0:9000": "http://127.0.0.1:9000", "http://box:11434/": "http://box:11434", "https://box": "https://box",
            "[::1]:11434": "http://[::1]:11434",
        }
        for text, address in cases.items():
            with self.subTest(text=text), patch.dict(os.environ, {"OLLAMA_HOST": text}):
                self.assertEqual(local_model.service_url(), address)
        for text in ("ftp://box", "http://user:word@box", "http://box/path", "http://box:port", "http://"):
            with self.subTest(text=text), patch.dict(os.environ, {"OLLAMA_HOST": text}):
                with self.assertRaises(analyzer.AnalysisError):
                    local_model.service_url()


if __name__ == "__main__":
    unittest.main()
