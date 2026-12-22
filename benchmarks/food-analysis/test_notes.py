"""Whether the check of notes is itself right: without a model, its answers are written here."""
import importlib.util
import json
from pathlib import Path
import sys
import unittest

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

    def test_the_words_of_the_model_reach_the_answer(self):
        case = {"seen": ["chicken", "rice"], "note": "It's tofu, not chicken", "there": ["tofu", "rice"], "gone": ["chicken"]}
        found = notes.answer(case, "nobody", {"told": ["tofu"], "denied": ["chicken"]})
        self.assertEqual((found, notes.faults(case, found)), ({"tofu", "rice"}, []))
        russian = {"seen": ["chicken", "rice"], "note": "это не курица, а тофу", "there": ["tofu", "rice"], "gone": ["chicken"]}
        found = notes.answer(russian, "nobody", {"told": ["tofu"], "denied": ["chicken"]})
        self.assertEqual((found, notes.faults(russian, found)), ({"тофу", "рис"}, []))

    def test_faults_are_named(self):
        case = {"seen": ["chicken"], "note": "tofu, rice or quinoa", "there": ["tofu"], "gone": ["chicken"], "any": [["rice", "quinoa"]]}
        self.assertEqual(notes.faults(case, {"chicken"}), ["no tofu", "no rice or quinoa", "still chicken"])
        self.assertEqual(notes.faults(case, {"tofu", "quinoa"}), [])
        same = {"seen": ["chicken", "rice"], "note": "ate half of it", "same": True}
        self.assertEqual(notes.faults(same, {"chicken", "bread"}), ["new bread", "lost rice"])
        self.assertEqual(notes.faults(same, {"chicken", "rice"}), [])


if __name__ == "__main__":
    unittest.main()
