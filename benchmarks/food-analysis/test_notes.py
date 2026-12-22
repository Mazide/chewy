"""Whether the check of notes is itself right: without a model, its answers are written here."""
import importlib.util
import json
from pathlib import Path
import sys
import unittest
from unittest.mock import patch

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE))
spec = importlib.util.spec_from_file_location("food_notes", HERE / "notes.py")
notes = importlib.util.module_from_spec(spec)
spec.loader.exec_module(notes)


class NoteTests(unittest.TestCase):
    def test_every_note_can_be_checked(self):
        cases = json.loads((HERE / "notes.json").read_text(encoding="utf-8"))
        self.assertEqual(len({case["note"] for case in cases}), len(cases), "a note is checked once")
        self.assertEqual({notes.language(case["note"]) for case in cases}, {"en", "ru"})
        for case in cases:
            with self.subTest(note=case["note"]):
                self.assertLessEqual(set(case), {"seen", "note", "there", "gone", "any", "same"})
                self.assertTrue(set(case) & {"there", "gone", "any", "same"})
                names = [*case["seen"], *case.get("there", ()), *case.get("gone", ()), *(name for names in case.get("any", ()) for name in names)]
                for name in names:
                    self.assertTrue(all(notes.foods.split(name)) and all(map(notes.foods.find, notes.foods.split(name))), name)

    def test_a_food_is_called_as_the_answer_calls_it(self):
        self.assertEqual(notes.labels("chicken breast", "en"), {"chicken"})
        self.assertEqual(notes.labels("chicken breast", "ru"), {"курица"})

    def read(self, case, **words):
        """The answer of the server when the model reads the note this way."""
        with patch.object(notes.local_model, "_listen", return_value={"told": [], "denied": [], **words}):
            return notes.answer(case, "nobody")

    def test_the_words_of_the_model_reach_the_answer(self):
        case = {"seen": ["chicken", "rice"], "note": "It's tofu, not chicken", "there": ["tofu", "rice"], "gone": ["chicken"]}
        for note, labels in (("It's tofu, not chicken", {"tofu", "rice"}), ("это не курица, а тофу", {"тофу", "рис"})):
            with self.subTest(note=note):
                result = self.read({**case, "note": note}, told=["tofu"], denied=["chicken"])
                self.assertEqual({part["label"] for part in result["components"]}, labels)
                self.assertEqual(notes.faults({**case, "note": note}, result), [])

    def test_faults_are_named(self):
        def found(*names):
            return {"components": [{"label": name} for name in names]}
        case = {"seen": ["chicken"], "note": "tofu, rice or quinoa", "there": ["tofu"], "gone": ["chicken"], "any": [["rice", "quinoa"]]}
        self.assertEqual(notes.faults(case, found("chicken")), ["no tofu", "no rice or quinoa", "still chicken"])
        self.assertEqual(notes.faults(case, found("tofu", "quinoa")), [])
        same = {"seen": ["chicken", "rice"], "note": "ate half of it", "same": True}
        self.assertEqual(notes.faults(same, found("chicken", "bread")), ["new bread", "lost rice"])
        self.assertEqual(notes.faults(same, found("chicken", "rice")), [])

    def test_every_answer_can_be_checked(self):
        cases = json.loads((HERE / "answers.json").read_text(encoding="utf-8"))
        keys = [(*case["seen"], case["note"]) for case in cases]
        self.assertEqual(len(set(keys)), len(keys), "an answer is checked once")
        for aside in (True, False):
            self.assertEqual({notes.language(case["note"]) for case in cases if ("aside" in case) == aside}, {"en", "ru"})
        for case in cases:
            with self.subTest(case=case):
                self.assertLessEqual(set(case), {"seen", "note", "gives", "aside"})
                nameless = [food for food in map(notes.foods.find, case["seen"]) if food.question]
                self.assertEqual(len(nameless), 1, "one question for one answer")
                self.assertLessEqual({notes.foods._LETTERS[letter] for letter in case["gives"]}, set(nameless[0].open))

    def test_an_answer_is_heard_when_it_settles_the_question(self):
        case = {"seen": ["ham", "bread"], "note": "the usual one", "gives": "C"}
        self.assertEqual(notes.deaf(case, self.read(case, told=["rye bread"])), [])
        self.assertEqual(notes.deaf(case, self.read(case, told=["white bread"])), ["fiberRichCarbs is not_observed"])
        self.assertEqual(notes.deaf(case, self.read(case)), ["asks again: kind of bread", "fiberRichCarbs is unknown"])
        white = {**case, "gives": ""}
        self.assertEqual(notes.deaf(white, self.read(case, told=["white bread"])), [])
        self.assertEqual(notes.deaf(white, self.read(case, told=["rye bread"])), ["fiberRichCarbs is present"])


if __name__ == "__main__":
    unittest.main()
