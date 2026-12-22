"""Whether the measurement itself counts right. All records here are made up."""
import importlib.util
from pathlib import Path
import tempfile
import unittest

spec = importlib.util.spec_from_file_location("food_snapme", Path(__file__).with_name("snapme.py"))
snapme = importlib.util.module_from_spec(spec)
spec.loader.exec_module(snapme)

PROTEIN, FIBRE, FATS, PLANTS = snapme.DIRECTIONS
COLUMNS = ("KCAL", "PF_TOTAL", "PF_LEGUMES", "PF_SOY", "PF_NUTSDS", "PF_SEAFD_HI", "D_CHEESE", "D_YOGURT", "G_WHOLE", "V_TOTAL",
           "V_STARCHY_POTATO", "V_STARCHY_OTHER", "V_OTHER", "F_TOTAL", "F_JUICE", "OILS")


def food(description, code="70000000", grams=100, person="A", **amounts):
    return {"Food_Description": description, "FoodCode": code, "FoodAmt": str(grams), "subject_id": person,
            **{column: str(amounts.get(column, 100 if column == "KCAL" else 0)) for column in COLUMNS}}


def answer(names=(), **statuses):
    return {"outcome": "food", "dishName": "", "components": [], "unknowns": [],
            "assessment": {"directions": {direction: statuses.get(direction, "not_observed") for direction in snapme.DIRECTIONS}}}


class TruthTests(unittest.TestCase):
    def expect(self, items, **directions):
        self.assertEqual(snapme.truth(items), {direction: directions.get(direction, "no") for direction in snapme.DIRECTIONS})

    def test_plain_foods(self):
        self.expect([food("Apple, raw", F_TOTAL=1.2)], vegetablesFruit="yes")
        self.expect([food("Chicken breast, baked", PF_TOTAL=3)], protein="yes")
        self.expect([food("Cheese, Cheddar", D_CHEESE=0.6)], protein="yes")
        self.expect([food("Beans, black", PF_LEGUMES=2)], protein="yes", fiberRichCarbs="yes")
        self.expect([food("Rice, white, cooked")])

    def test_foods_of_a_plate_add_up(self):
        plate = [food("Tomatoes, raw", V_TOTAL=0.15), food("Cucumber, raw", V_TOTAL=0.15), food("Bacon", PF_TOTAL=0.4), food("Ham", PF_TOTAL=0.4)]
        self.expect(plate, protein="yes", vegetablesFruit="yes")

    def test_a_little_is_neither_right_nor_wrong(self):
        self.expect([food("Parsley, raw", V_TOTAL=0.1), food("Cheese, Parmesan", D_CHEESE=0.2)], protein="either", vegetablesFruit="either")

    def test_oil_in_the_pan_cannot_be_seen(self):
        self.expect([food("Potato, fried", OILS=9, V_TOTAL=1, V_STARCHY_POTATO=1)], unsaturatedFats="either")
        self.expect([food("Avocado, raw", V_TOTAL=0.5, V_OTHER=0.5)], unsaturatedFats="yes", vegetablesFruit="yes")
        self.expect([food("Olives, black", grams=30, V_TOTAL=0.2)], unsaturatedFats="yes", vegetablesFruit="either")
        self.expect([food("Salmon, baked", PF_TOTAL=3, PF_SEAFD_HI=3)], protein="yes", unsaturatedFats="yes")
        self.expect([food("Tuna, canned", PF_TOTAL=3, PF_SEAFD_HI=3)], protein="yes", unsaturatedFats="either")

    def test_potatoes_and_juice_are_no_vegetables(self):
        self.expect([food("Potato, mashed", V_TOTAL=1, V_STARCHY_POTATO=1)])
        self.expect([food("Orange juice", F_TOTAL=1, F_JUICE=1)])
        self.expect([food("Sweetpotato, baked", V_TOTAL=1)], vegetablesFruit="either")

    def test_whole_grain(self):
        self.expect([food("Oatmeal", G_WHOLE=1.5)], fiberRichCarbs="yes")
        self.expect([food("Tortilla, corn", G_WHOLE=1.5)], fiberRichCarbs="either")
        self.expect([food("Peas, cooked", V_TOTAL=0.5, V_STARCHY_OTHER=0.5)], fiberRichCarbs="yes", vegetablesFruit="yes")


class VerdictTests(unittest.TestCase):
    plate = [food("Egg, whole, fried", "31100000", PF_TOTAL=1), food("Bread, whole wheat", "51300000", G_WHOLE=1),
             food("Butter", "81100000", KCAL=100), food("Coffee, brewed", "92100000", KCAL=2)]

    def test_verdicts(self):
        one = snapme.judge(self.plate, answer(protein="present", fiberRichCarbs="unknown", vegetablesFruit="present"), ["fried egg", "toast"])
        self.assertEqual(one["verdicts"], {PROTEIN: "right", FIBRE: "asked", FATS: "right", PLANTS: "extra"})
        self.assertEqual(snapme.judge(self.plate, answer(), [])["verdicts"][PROTEIN], "missed")
        self.assertEqual(snapme.judge([food("Fries", OILS=9)], answer(unsaturatedFats="present"), [])["verdicts"][FATS], "either")

    def test_names(self):
        one = snapme.judge(self.plate, answer(), ["fried egg", "toast", "tomato", "plate"])
        self.assertEqual((one["mains"], one["named"], one["strange"]),
                         (["Egg, whole, fried", "Bread, whole wheat"], ["Egg, whole, fried", "Bread, whole wheat"], ["tomato"]))
        self.assertTrue(snapme.alike("Soybean curd", "tofu"))
        self.assertTrue(snapme.alike("Tomatoes, raw", "cherry tomato"))
        self.assertFalse(snapme.alike("Rice, white, cooked", "white bread"))
        self.assertFalse(snapme.alike("Chicken breast, fried", "fried egg"))

    def test_report_counts_photos(self):
        right = {**snapme.judge(self.plate, answer(protein="present", fiberRichCarbs="unknown"), ["egg"]), "answer": answer(), "seconds": 5}
        wrong = {**snapme.judge(self.plate, answer(vegetablesFruit="present"), []), "answer": answer(), "seconds": 7}
        text = snapme.report([right, wrong])
        self.assertIn("no direction missed or extra: 1 of 2", text)
        self.assertIn("main foods named: 1 of 4", text)


class PhotoTests(unittest.TestCase):
    def test_one_photo_of_each_person(self):
        photos = {f"{person}{index}": [food("Apple", "63101000", person=person)] for person in "ABC" for index in range(3)}
        photos["C0"][0]["FoodCode"] = photos["C1"][0]["FoodCode"] = "92100000"
        first, second = snapme.chosen(photos, False), snapme.chosen(photos, True)
        self.assertEqual([name[0] for name in first], ["A", "B", "C"])
        self.assertEqual([name[0] for name in second], ["A", "B"], "one photo of food is not used twice")
        self.assertFalse(set(first) & set(second))
        self.assertEqual(first, snapme.chosen(dict(reversed(photos.items())), False), "the order of the records changes nothing")

    def test_only_the_known_archive_is_opened(self):
        with tempfile.TemporaryDirectory() as folder:
            archive = Path(folder) / "archive"
            archive.write_bytes(b"something else")
            with self.assertRaises(SystemExit):
                snapme.fetch(Path(folder), archive)
            self.assertTrue(archive.exists())

    def test_a_question_is_asked_once(self):
        asked = []
        with tempfile.TemporaryDirectory() as folder:
            kept = snapme.Kept(Path(folder))
            kept.ask = lambda *question: asked.append(question) or {"kind": "food"}
            for system, image in (("look", "a"), ("look", "a"), ("look closer", "a"), ("look", "b")):
                self.assertEqual(kept("model", system, {"content": "x", "images": [image]}, {}, 5), {"kind": "food"})
        self.assertEqual([(question[1], question[2]["images"]) for question in asked], [("look", ["a"]), ("look closer", ["a"]), ("look", ["b"])])


if __name__ == "__main__":
    unittest.main()
