"""The table of foods: what the English words of a model mean."""

import re
import unittest

from server import foods
from server.analyzer import DIRECTIONS


P, C, F, V = DIRECTIONS


class FoodTests(unittest.TestCase):
    def test_every_line_of_the_table_can_be_used(self):
        rows = [line for line in foods._TABLE.splitlines() if line.strip() and not line.startswith("#")]
        names = [row.split("|")[0].strip() for row in rows]
        self.assertGreater(len(rows), 350)
        self.assertEqual(len(names), len(set(names)))
        for row in rows:
            name, gives, english, *question = (part.strip() for part in row.split("|"))
            with self.subTest(row=row):
                self.assertRegex(name, r"^[а-яё«»А-ЯЁ\- ]{2,40}$")
                self.assertRegex(gives, r"^(-|[PCFV]+|[pcfv]+\??)$")
                self.assertTrue(all(foods._words(word) for word in english.split(",")))
                self.assertLessEqual(len(question), 1)
                # What the word leaves open has to be asked about.
                self.assertTrue(question or not gives.endswith("?"))
                self.assertTrue(all(re.match(r"^[а-яё ]{4,40}$", text) for text in question))

    def test_foods_give_what_the_rules_of_nutrition_say(self):
        cases = {
            "chicken": (P,), "salmon": (P, F), "fish": (P,), "egg": (P,), "cottage cheese": (P,), "tofu": (P,),
            "chickpea": (P, C), "lentil": (P, C), "oatmeal": (C,), "buckwheat": (C,), "bulgur": (C,),
            "avocado": (F, V), "walnut": (P, F), "olive": (F,), "carrot": (V,), "blueberry": (V,), "mushroom": (V,),
            # Not every starch, not every fat, and nothing about sweets.
            "potato": (), "white rice": (), "pasta": (), "butter": (), "cream": (), "cake": (), "coffee": (), "juice": (),
        }
        for name, directions in cases.items():
            with self.subTest(name=name):
                food = foods.find(name)
                self.assertEqual((food.directions, food.by_photo, food.question), (directions, True, ""))
        # A photo does not prove whole grain or the kind of an oil; the word of a person does.
        for name, direction in (("whole grain bread", C), ("brown rice", C), ("rye bread", C), ("olive oil", F)):
            with self.subTest(name=name):
                self.assertEqual((foods.find(name).directions, foods.find(name).by_photo), ((direction,), False))
        # The word itself says too little.
        for name, direction, question in (("bread", C, "вид хлеба"), ("oil", F, "вид масла"), ("sauce", F, "состав соуса")):
            with self.subTest(name=name):
                food = foods.find(name)
                self.assertEqual((food.directions, food.open, food.question), ((), (direction,), question))
        self.assertEqual((foods.find("dumpling").question, foods.find("dumpling").open), ("начинка", DIRECTIONS))

    def test_a_name_is_found_however_it_is_written(self):
        cases = {
            "Cherry Tomatoes": "помидоры черри", "roasted red peppers": "сладкий перец", "lettuce leaves": "листья салата",
            "slice of lemon": "лимон", "sesame-seed bun": "булочка", "crème brûlée": "крем-брюле", "jalapeños": "острый перец",
            "broccoli florets": "брокколи", "chickpeas (canned)": "нут", "toasted bread": "хлеб", "strawberries": "клубника",
            "peanut butter": "арахисовая паста", "sweet potato fries": "картофель фри", "radishes": "редис",
            "homemade potato soup": "суп", "jelly beans": "мармелад", "green beans": "стручковая фасоль",
        }
        for text, name in cases.items():
            with self.subTest(text=text):
                self.assertEqual(foods.find(text).name, name)
        for text in ("plate", "a glass", "sea salt", "", " , "):
            self.assertIs(foods.find(text), foods.NOTHING, text)
        for text in ("quail", "борщ", "zzz"):
            self.assertIsNone(foods.find(text), text)

    def test_every_food_and_question_has_english_words(self):
        known = {food for food in foods._KNOWN.values() if food is not foods.NOTHING}
        shown = [food.called("en") for food in known]
        self.assertEqual(sorted(shown), sorted(set(shown)), "two foods would look the same")
        for food in known:
            with self.subTest(food=food.name):
                self.assertRegex(food.called("en"), r"^[A-Za-zéèêûñ'’\- ]{2,40}$")
                self.assertEqual(food.called("ru"), food.name)
                # Every question of the table has its English text: `asked` fails without it.
                self.assertRegex(food.asked("en"), r"^[a-z’\- ]*$")
                self.assertEqual(bool(food.asked("en")), bool(food.question))
                # What a person reads is still the same food when it comes back in a note.
                self.assertEqual(foods.find(food.called("en")).name, food.name)
        self.assertLessEqual(set(foods._SHOWN), {food.name for food in known}, "a display name without its food")
        self.assertEqual(foods.listing(["salmon", "rice"], "en"), "Salmon and rice")
        self.assertEqual(foods.listing(["salmon", "rice", "kale"], "en"), "Salmon, rice, and kale")

    def test_a_text_names_its_foods(self):
        self.assertEqual(foods.named("Grilled chicken with cherry tomatoes on a plate"),
                         {"курица", "помидоры черри", "помидоры"})
        self.assertEqual(foods.named("Sunday special"), set())

    def test_one_entry_may_hold_two_foods(self):
        self.assertEqual(foods.split("rice and beans"), ["rice", "beans"])
        self.assertEqual(foods.split("Oatmeal with berries, honey"), ["oatmeal", "berries", "honey"])
        # A dish that is known by the whole of its name stays whole.
        for name in ("fish and chips", "macaroni and cheese", "corn on the cob"):
            self.assertEqual(foods.split(name), [name])

    def test_a_dish_gets_a_name_only_from_known_words(self):
        cases = {
            "Greek salad": "Греческий салат", "burger and fries": "Бургер и картофель фри",
            "roasted vegetables with buckwheat and chickpeas": "Овощи, гречка и нут", "eggs and toast": "Яичница и хлеб",
            "breakfast bowl": "", "salmon dinner": "", "": "", "rice, beans, corn and tuna": "",
        }
        for text, name in cases.items():
            with self.subTest(text=text):
                self.assertEqual(foods.dish(text, ["fried egg", "bread"]), name)
        self.assertEqual(foods.listing(["лосось"]), "Лосось")
        self.assertEqual(foods.listing([]), "")


if __name__ == "__main__":
    unittest.main()
