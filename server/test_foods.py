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
            "peanut butter": "арахисовая паста", "sweet potato fries": "батат", "radishes": "редис",
            "homemade potato soup": "суп", "jelly beans": "мармелад", "green beans": "стручковая фасоль",
        }
        for text, name in cases.items():
            with self.subTest(text=text):
                self.assertEqual(foods.find(text).name, name)
        # What a food is served in is no food, and does not hide the one it holds.
        for text, name in {"chicken bowl": "курица", "bowl of rice": "рис", "salad plate": "салат", "rice bowl": "боул"}.items():
            self.assertEqual(foods.find(text).name, name, text)
        for text in ("plate", "a glass", "sea salt", "", " , ", "small bowl"):
            self.assertIs(foods.find(text), foods.NOTHING, text)
        for text in ("quail", "борщ", "zzz"):
            self.assertIsNone(foods.find(text), text)

    def test_every_food_and_question_has_english_words(self):
        known = {food for food in foods._KNOWN.values() if food is not foods.NOTHING}
        shown = [food.called("en") for food in known]
        self.assertEqual(sorted(shown), sorted(set(shown)), "two foods would look the same")
        for food in known:
            with self.subTest(food=food.name):
                self.assertRegex(food.called("en"), r"^[A-Za-zçâéèêíûñ'’\- ]{2,40}$")
                self.assertEqual(food.called("ru"), food.name)
                # Every question of the table has its English text: `asked` fails without it.
                self.assertRegex(food.asked("en"), r"^[a-z’\- ]*$")
                self.assertEqual(bool(food.asked("en")), bool(food.question))
                # What a person reads is still the same food when it comes back in a note.
                self.assertEqual(foods.find(food.called("en")).name, food.name)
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
        self.assertEqual(foods.split("Mac & cheese with broccoli and ham"), ["mac & cheese", "broccoli", "ham"])
        self.assertEqual(foods.split("eggs w/ toast"), ["eggs", "toast"])

    def test_a_dish_named_after_a_food_holds_it(self):
        cases = {
            "turkey sandwich": [("индейка", (P,)), ("сэндвич", ())],
            "black bean soup": [("фасоль", (P, C)), ("суп", ())],
            "chicken fried rice": [("курица", (P,)), ("рис", ())],
            "mushroom pizza": [("грибы", (V,)), ("пицца", (P,))],
            "strawberry banana smoothie": [("клубника", (V,)), ("банан", (V,)), ("смузи", ())],
            "ham and cheese sandwich": [("ветчина", (P,)), ("сыр", (P,)), ("сэндвич", ())],
            # The word in front is a flavour, a kind or gives nothing.
            "carrot cake": [("торт", ())], "banana bread": [("банановый хлеб", ())], "green curry": [("карри", (V,))],
            "strawberry ice cream": [("мороженое", ())], "orange juice": [("сок", ())], "potato soup": [("суп", ())],
            "egg noodles": [("лапша", ())], "hot dog bun": [("булочка", ())], "pumpkin pie": [("сладкий пирог", ())],
        }
        for text, names in cases.items():
            with self.subTest(text=text):
                self.assertEqual([(food.name, food.directions) for food in map(foods.find, foods.split(text))], names)
        # The name answers the question about the dish only when it says something.
        for text, question in {"turkey sandwich": "", "sandwich": "начинка", "potato soup": "состав супа",
                               "berry smoothie": "", "green smoothie": "состав смузи", "egg toast": "вид хлеба"}.items():
            with self.subTest(text=text):
                self.assertEqual(foods.find(text).question, question)
        self.assertEqual(foods.dish("turkey sandwich", []), "Сэндвич")

    def test_an_answer_takes_the_place_of_a_nameless_food(self):
        for nameless, *kinds in (("toast", "rye", "whole wheat", "white bread", "baguette", "bagel"), ("grains", "quinoa", "rice"),
                                 ("cereal", "corn flakes", "granola"), ("oil", "olive oil", "butter", "coconut oil"),
                                 ("sauce", "ketchup", "pesto", "tomato sauce", "hummus"), ("dressing", "ranch", "honey"),
                                 ("crispbread", "rice cake", "rye crispbread"), ("snack bar", "protein bar")):
            for kind in kinds:
                with self.subTest(nameless=nameless, kind=kind):
                    self.assertTrue(foods.takes_place(foods.find(kind), foods.find(nameless)))
        for nameless, other in (("bread", "butter"), ("bread", "bread"), ("oil", "olives"), ("grains", "chicken"), ("sauce", "yogurt"),
                                ("dumpling", "pork"), ("chicken", "turkey")):
            with self.subTest(nameless=nameless, other=other):
                self.assertFalse(foods.takes_place(foods.find(other), foods.find(nameless)))
        # Every question of a kind can be answered, and every answer says what it gives.
        questions = {food.question for food in foods._KNOWN.values() if food.question.startswith("вид ")}
        self.assertLessEqual(questions, set(foods._KINDS))
        for question, kinds in foods._KINDS.items():
            asked = {food.name for food in foods._KNOWN.values() if food.question and food.question == question}
            self.assertFalse(asked & kinds, question)

    def test_words_tell_what_is_in_a_dish(self):
        for name, dish, explains in (("yogurt", "sauce", True), ("vinegar", "dressing", True), ("chicken", "sauce", False),
                                     ("plate", "sauce", False), ("pork", "dumpling", True), ("salt", "dumpling", False),
                                     ("banana", "smoothie", True), ("butter", "bread", False)):
            with self.subTest(name=name, dish=dish):
                self.assertIs(foods.explains(name, foods.find(name), foods.find(dish)), explains)
        self.assertTrue(foods.explains("ajika", foods.Food("аджика"), foods.find("sauce")))

    def test_a_note_may_be_nothing_but_names(self):
        for text, names in {"Rye bread": ["rye bread"], "banana, strawberries and milk.": ["banana", "strawberries", "milk"],
                            "mac and cheese": ["mac and cheese"], "Сметана, укроп и чеснок": ["sour cream", "dill", "garlic"],
                            "Перловка": ["barley"], "olive oil + vinegar": ["olive oil", "vinegar"]}.items():
            with self.subTest(text=text):
                self.assertEqual(foods.plain(text), names)
        for text in ("no cheese", "белый", "with rice", "rice, not noodles", "", " , ", "без риса", "zorbfruit", "7"):
            with self.subTest(text=text):
                self.assertEqual(foods.plain(text), [])

    def test_a_bare_word_answers_the_question(self):
        for text, nameless, name in (("olive", "oil", "olive oil"), ("soy", "sauce", "soy sauce"), ("white", "bread", "white bread"),
                                     ("rye", "crispbread", "rye crispbread"), ("butter", "oil", ""), ("pork", "dumpling", ""),
                                     ("cheese", "bread", ""), ("", "bread", ""), ("ржаной", "bread", "")):
            with self.subTest(text=text, nameless=nameless):
                self.assertEqual(foods.answer(text, foods.find(nameless)), name)
        for name, nameless, heard in (("bread", "bread", False), ("sourdough", "bread", True), ("butter", "bread", False),
                                      ("sauce", "sauce", False), ("quail", "bread", False), ("ajika", "sauce", True), ("dumpling", "dumpling", False)):
            with self.subTest(name=name, nameless=nameless):
                self.assertIs(foods.answers(name, foods.find(nameless)), heard)

    def test_a_person_is_not_asked_twice_what_they_have_said(self):
        for name, open_still in (("bread", True), ("homemade bread", True), ("sourdough", False), ("brown bread", False), ("sauce", True),
                                 ("creamy sauce", False), ("fried dumplings", True), ("chocolate cereal", False), ("rye bread", False)):
            with self.subTest(name=name):
                self.assertIs(bool(foods.as_said(name, foods.find(name)).question), open_still)
        # The word before the nameless one may be the food itself, or say what it gives.
        self.assertEqual(foods.as_said("buckwheat grain", foods.find("buckwheat grain")).name, "гречка")
        rye = foods.as_said("rye cereal", foods.find("rye cereal"))
        self.assertEqual((rye.name, rye.directions), ("хлопья", (C,)))

    def test_american_dishes_are_what_they_are_in_america(self):
        cases = {
            "biscuit": ("бискит", ()), "jelly": ("варенье", ()), "chili": ("чили кон карне", (P, C)), "root beer": ("газировка", ()),
            "candy corn": ("конфеты", ()), "egg salad": ("яичный салат", (P,)), "macaroni salad": ("салат с макаронами", (V,)),
            "lasagna": ("лазанья", (P, V)), "spaghetti and meatballs": ("спагетти с фрикадельками", (P, V)), "popcorn": ("попкорн", (C,)),
            "collard greens": ("листовая капуста", (V,)), "sunflower butter": ("ореховая паста", (P, F)),
            "chicken parmesan": ("курица пармиджана", (P,)), "frozen yogurt": ("мороженое", ()), "fruit cup": ("фрукты", (V,)),
            "black-eyed peas": ("фасоль", (P, C)), "English muffin": ("английский маффин", ()), "apple crisp": ("коблер", ()),
            "energy drink": ("энергетик", ()), "grits": ("кукурузная каша", ()), "Cheerios": ("овсяные колечки", (C,)),
        }
        for text, (name, directions) in cases.items():
            with self.subTest(text=text):
                self.assertEqual([(food.name, food.directions) for food in map(foods.find, foods.split(text))], [(name, directions)])

    def test_european_dishes_are_known_by_their_own_names(self):
        cases = {
            "black pudding": ("кровяная колбаса", (P,)), "Yorkshire pudding": ("йоркширский пудинг", ()), "digestive biscuits": ("печенье", ()),
            "prawn cocktail": ("креветки", (P,)), "salade niçoise": ("салат «Нисуаз»", (P, V)), "crêpes": ("блины", ()), "skyr": ("йогурт", (P,)),
            "pigs in a blanket": ("сосиски в тесте", (P,)), "bigos": ("бигос", (P, V)), "tortilla española": ("испанская тортилья", (P,)),
            "moules frites": ("мидии с картофелем фри", (P,)), "cassoulet": ("кассуле", (P, C)), "carbonara": ("карбонара", (P,)),
        }
        for text, (name, directions) in cases.items():
            with self.subTest(text=text):
                self.assertEqual([(food.name, food.directions) for food in map(foods.find, foods.split(text))], [(name, directions)])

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
