"""The local model behind Ollama: what is asked, what is believed. No call leaves the test."""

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


def form(*seen, kind="food", maybe=(), dish="", **more):
    return {"kind": kind, "photo1": list(seen), "maybe": list(maybe), "dish": dish, **more}


def words(*told, denied=()):
    return {"told": list(told), "denied": list(denied)}


def reply(value, **envelope):
    content = value if type(value) is str else json.dumps(value, ensure_ascii=False)
    return io.BytesIO(json.dumps({
        "model": "m", "message": {"role": "assistant", "content": content}, "done": True, "done_reason": "stop",
        **envelope}).encode())


class LocalModelTests(unittest.TestCase):
    def setUp(self):
        # The photos of these tests are no pictures: nothing to make smaller.
        tool = patch.object(local_model.shutil, "which", return_value=None)
        tool.start()
        self.addCleanup(tool.stop)

    def ask(self, *values, request=None, **envelope):
        """The evidence of a meal when the model answers with these forms, one for each call."""
        with patch.object(local_model._OPENER, "open", side_effect=[reply(value, **envelope) for value in values]) as call:
            result = analyzer.analyze(request or meal(), provider="ollama", model="qwen:4b", timeout=9)
        self.assertEqual(call.call_count, len(values))
        self.calls = call.call_args_list
        self.sent = [json.loads(one.args[0].data) for one in self.calls]
        return result

    def refused(self, value, **envelope):
        with self.assertRaises(analyzer.AnalysisError) as caught:
            self.ask(value, **envelope)
        return caught.exception.code

    def labels(self, result):
        return [(item["label"], item["source"], item["certainty"]) for item in result["components"]]

    def test_the_request_holds_the_photos_the_form_and_no_date_of_the_meal(self):
        with patch.dict(os.environ, {"OLLAMA_HOST": ""}):
            result = self.ask(form("tomato", photo2=[]), request=meal(2, portion="большая"))
        sent = self.sent[0]
        self.assertEqual(self.calls[0].args[0].full_url, "http://127.0.0.1:11434/api/chat")
        self.assertAlmostEqual(self.calls[0].kwargs["timeout"], 9, delta=0.5)
        self.assertEqual((sent["model"], sent["stream"], sent["think"]), ("qwen:4b", False, False))
        self.assertEqual(sent["messages"][1]["images"], ["cGhvdG81", "cGhvdG82"])
        self.assertEqual(sent["options"]["presence_penalty"], 0)
        self.assertEqual(list(sent["format"]["properties"]), ["kind", "photo1", "photo2", "maybe", "dish"])
        text = json.dumps(sent, ensure_ascii=False)
        for private in ("2026-10-29", "Europe/London", "photo-1", "большая"):
            self.assertNotIn(private, text)
        self.assertEqual(result["provenance"], {
            "provider": "ollama", "model": "qwen:4b", "promptVersion": local_model.PROMPT_VERSION,
            "rulesVersion": analyzer.RULES_VERSION})

    def test_a_list_of_foods_becomes_evidence(self):
        result = self.ask(form("Tomatoes", "chickpea", "plate", "sliced bread", maybe=["feta cheese"], dish="chickpea salad"))
        self.assertEqual(result["outcome"], "food")
        self.assertEqual(self.labels(result), [
            ("помидоры", "image", "clear"), ("нут", "image", "clear"), ("хлеб", "image", "clear"),
            ("фета", "image", "uncertain")])
        self.assertEqual(result["assessment"]["directions"], {
            "protein": "present", "fiberRichCarbs": "present", "unsaturatedFats": "not_observed",
            "vegetablesFruit": "present"})
        self.assertEqual((result["dishName"], result["unknowns"]), ("Салат", ["вид хлеба"]))

    def test_the_name_of_the_dish_fills_in_what_the_list_lacks(self):
        dish = "Greek salad with feta and tzatziki"
        result = self.ask(form("bread", photo2=[], dish=dish), request=meal(2))
        self.assertEqual(self.labels(result), [
            ("хлеб", "image", "clear"), ("греческий салат", "image", "clear"), ("фета", "image", "clear")])
        self.assertEqual(result["components"][1]["photoIds"], ["photo-1", "photo-2"])
        self.assertEqual(result["assessment"]["directions"], {
            "protein": "present", "fiberRichCarbs": "unknown", "unsaturatedFats": "not_observed",
            "vegetablesFruit": "present"})
        self.assertEqual(result["dishName"], "Греческий салат, фета и йогуртовый соус")
        # What the list tells better is not told again, and the words of the person come first.
        for seen, notes, labels in ((("tomato", "feta", "olive"), "", ["помидоры", "фета", "оливки"]),
                                    (("bread",), "без феты", ["хлеб", "греческий салат"])):
            with self.subTest(seen=seen, notes=notes):
                result = self.ask(form(*seen, dish=dish), *([words()] * 2 if notes else []), request=meal(notes=notes))
                self.assertEqual([item["label"] for item in result["components"]], labels)
        self.assertEqual(self.ask(form(kind="not_food", dish="salad"))["outcome"], "non_food")
        self.assertEqual(self.ask(form(kind="unclear", dish="salad"))["components"], [])

    def test_every_photo_keeps_what_it_shows(self):
        result = self.ask(form("tomato", "egg", photo2=["rice", "tomatoes"], photo3=[], maybe=["feta"]), request=meal(3))
        self.assertEqual([(item["label"], item["photoIds"]) for item in result["components"]], [
            ("помидоры", ["photo-1", "photo-2"]), ("яйцо", ["photo-1"]), ("рис", ["photo-2"]),
            ("фета", ["photo-1", "photo-2", "photo-3"])])
        self.assertEqual(result["dishName"], "Помидоры, яйцо и рис")

    def test_what_a_photo_cannot_show_stays_open(self):
        bread = self.ask(form("whole grain bread"))
        self.assertEqual(self.labels(bread), [("цельнозерновой хлеб", "image", "uncertain")])
        self.assertEqual(bread["assessment"]["directions"]["fiberRichCarbs"], "unknown")
        plain = self.ask(form("bread", "olive oil"))
        self.assertEqual(self.labels(plain), [("хлеб", "image", "clear"), ("оливковое масло", "image", "uncertain")])
        self.assertEqual(plain["components"][0]["directions"], [])
        self.assertEqual(plain["assessment"]["directions"], {
            "protein": "not_observed", "fiberRichCarbs": "unknown", "unsaturatedFats": "unknown",
            "vegetablesFruit": "not_observed"})
        # A filling may be anything.
        filled = self.ask(form("dumpling", "sour cream"))
        self.assertEqual((filled["dishName"], filled["unknowns"]), ("Пельмени и сметана", ["начинка"]))
        self.assertEqual(set(filled["assessment"]["directions"].values()), {"unknown"})

    def test_the_words_of_the_person_are_believed(self):
        request = meal(notes="Хлеб цельнозерновой, заправлено оливковым маслом")
        seen = form("tomato", "Bread")
        result = self.ask(seen, words("whole grain bread", "olive oil", "tomato"), request=request)
        # The words are read apart from the photo and cannot change what is seen on it.
        self.assertNotIn("оливковым", json.dumps(self.sent[0], ensure_ascii=False))
        self.assertIn("заправлено оливковым маслом", self.sent[1]["messages"][1]["content"])
        self.assertNotIn("images", self.sent[1]["messages"][1])
        self.assertEqual(self.labels(result), [
            ("помидоры", "image", "clear"), ("цельнозерновой хлеб", "user", "clear"),
            ("оливковое масло", "user", "clear")])
        self.assertEqual(result["components"][1]["photoIds"], [])
        self.assertEqual(set(result["assessment"]["directions"].values()), {"present", "not_observed"})
        self.assertEqual(result["unknowns"], [])
        # The words name the same food closer, in whatever number.
        closer = self.ask(form("potato", "steak"), words("sweet potatoes"), request=request)
        self.assertEqual([item["label"] for item in closer["components"]], ["стейк", "батат"])
        # The photo shows it and the words settle its kind.
        both = self.ask(form("rye bread"), words("rye bread"), request=request)
        self.assertEqual(self.labels(both), [("ржаной хлеб", "image", "clear")])
        # A filling that was named is no question any more; the kind of an oil still is.
        filled = self.ask(form("dumpling"), words("chicken", "oil"), request=request)
        self.assertEqual(filled["unknowns"], ["вид масла"])
        # Words make a meal of a photo nobody can read.
        dark = self.ask(form(kind="unclear"), words("chicken", "rice"), request=request)
        self.assertEqual((dark["outcome"], dark["dishName"]), ("food", "Курица и рис"))

    def test_what_the_person_denies_is_taken_back(self):
        result = self.ask(form("chicken", "potato", "sauce", maybe=["cheese"], dish="chicken and potatoes"),
                          words("turkey", denied=["chicken", "sauce", "cheese"]),
                          request=meal(notes="Это индейка, а не курица. Без соуса и сыра"))
        self.assertEqual(self.labels(result), [("картофель", "image", "clear"), ("индейка", "user", "clear")])
        self.assertEqual((result["dishName"], result["unknowns"]), ("Картофель и индейка", []))
        # Nothing is denied in these words, whatever the model says of them.
        for note in ("Это курица", "Очень вкусно, съели на веранде"):
            kept = self.ask(form("chicken"), words(denied=["chicken"]), request=meal(notes=note))
            self.assertEqual(self.labels(kept), [("курица", "image", "clear")])
        # Named and denied at once: the word that adds a food wins, and nothing known is lost.
        odd = self.ask(form("chicken"), words("chicken", denied=["chicken"]), request=meal(notes="не то курица"))
        self.assertEqual(self.labels(odd), [("курица", "image", "clear")])

    def test_a_plain_denial_is_read_without_the_model(self):
        # The model took "без сыра" for cheese in the meal.
        result = self.ask(form("burger", "fries", maybe=["cheddar"]), words("chickpea cutlet", "cheese"),
                          request=meal(notes="Котлета из нута, без сыра"))
        self.assertEqual(self.labels(result), [
            ("картофель фри" if label == "fries" else label, source, "clear") for label, source in (
                ("бургер", "image"), ("картофель фри", "image"), ("котлета из нута", "user"))])
        kept = {
            # The note, what the model heard, and what is left of cheese, beef, chicken and egg on the photo.
            "Без сыра и яиц": ("", {"говядина", "курица"}), "сыра нет": ("", {"говядина", "курица", "яйцо"}),
            "Яиц не было, вкусно": ("", {"говядина", "курица", "сыр"}), "без мяса": ("", {"сыр", "яйцо"}),
            "Без козьего сыра": ("", {"говядина", "курица", "яйцо"}), "ни сыра, ни яиц": ("", {"говядина", "курица"}),
            "no egg or cheese": ("", {"говядина", "курица"}),
            "вместо сыра нут": ("chickpea", {"говядина", "курица", "яйцо", "нут"}),
            "beans instead of beef": ("bean", {"сыр", "курица", "яйцо", "фасоль"}),
            "не говядина, а курица": ("chicken", {"сыр", "курица", "яйцо"}),
            # Named elsewhere as well, or something else is denied.
            "skipped the egg": ("", {"говядина", "курица", "сыр"}), "Курицу не ел": ("", {"говядина", "сыр", "яйцо"}),
            "hold the cheese": ("", {"говядина", "курица", "яйцо"}),
            "без сыра внутри, сыр сверху": ("cheese", {"говядина", "курица", "сыр", "яйцо"}),
            "курица без кожи": ("chicken", {"говядина", "курица", "сыр", "яйцо"}),
            "не жареная курица": ("chicken", {"говядина", "курица", "сыр", "яйцо"}),
            "без сырой рыбы": ("", {"говядина", "курица", "сыр", "яйцо"}),
            "сыр не солёный": ("cheese", {"говядина", "курица", "сыр", "яйцо"}),
            "нет, это сыр": ("cheese", {"говядина", "курица", "сыр", "яйцо"}),
        }
        for note, (told, left) in kept.items():
            with self.subTest(note=note):
                result = self.ask(form("beef", "chicken", "cheese", "egg"), words(*filter(None, [told])),
                                  request=meal(notes=note))
                self.assertEqual({item["label"] for item in result["components"]}, left)
        # Meat of beans is no meat.
        soy = self.ask(form("spaghetti", "ground beef"), words("soy meat", denied=["meat"]),
                       request=meal(notes="без мяса, фарш соевый"))
        self.assertEqual(self.labels(soy), [("спагетти", "image", "clear"), ("соевое мясо", "user", "clear")])
        breaded = self.ask(form("fried chicken"), words(), request=meal(notes="без панировки"))
        self.assertEqual(self.labels(breaded), [("курица в панировке", "image", "clear")])

    def test_an_english_denial_takes_the_food_it_names_and_no_other(self):
        """English words often begin alike: "no salt" once took the salad off the table."""
        def left(note, *seen):
            result = self.ask(form(*seen), words(), request={**meal(notes=note), "language": "en"})
            return {item["label"] for item in result["components"]}
        for note, *seen in (("no salt", "green salad", "rice"), ("without bread", "chicken breast", "rice"),
                            ("no beets", "beef", "potato"), ("no chicken", "chickpea", "rice"),
                            ("no peas", "pear", "cheese"), ("no cream", "ice cream sandwich", "berry"),
                            ("no oil", "olive", "rice"), ("no pepper", "pepperoni", "cheese")):
            with self.subTest(note=note):
                self.assertEqual(left(note, *seen), left("tasty", *seen))
        for note, seen in (("no tomatoes", "cherry tomato"), ("hold the mushrooms", "mushroom"),
                           ("without any olives", "olive"), ("skipped the fries", "french fries"), ("no berries", "berry")):
            with self.subTest(note=note):
                self.assertEqual(left(note, seen, "rice"), left("tasty", "rice"))

    def test_on_whole_wheat_names_the_bread(self):
        def bread(note):
            result = self.ask(form("turkey"), words("bread"), request={**meal(notes=note), "language": "en"})
            return result["components"][-1]["label"], result["unknowns"]
        for note, name in (("Turkey on whole wheat", "whole grain bread"), ("on toasted rye, extra mustard", "rye bread"),
                           ("Turkey on wholewheat with lettuce", "whole grain bread"), ("on white please", "white bread")):
            with self.subTest(note=note):
                self.assertEqual(bread(note), (name, []))
        for note in ("Turkey on bread", "not on rye, just bread", "Turkey on white rice, bread on the side"):
            with self.subTest(note=note):
                self.assertEqual(bread(note), ("bread", ["kind of bread"]))

    def test_an_answer_ends_the_question(self):
        """The app asked for the kind of bread, the person wrote "rye", and it asked again."""
        def after(seen, *told, again=()):
            result = self.ask(form(*seen), words(*told), *again, request={**meal(notes="an answer"), "language": "en"})
            return [item["label"] for item in result["components"]], result["unknowns"], {
                direction for direction, status in result["assessment"]["directions"].items() if status == "present"}
        for seen, told, labels, present in (
                (["ham", "toast"], ["rye"], ["ham", "rye bread"], {"protein", "fiberRichCarbs"}),
                (["ham", "bread"], ["baguette"], ["ham", "baguette"], {"protein"}),
                (["ham", "bread"], ["dark bread"], ["ham", "brown bread"], {"protein"}),
                (["grain"], ["quinoa"], ["quinoa"], {"fiberRichCarbs"}),
                (["potato", "oil"], ["olive oil"], ["potatoes", "olive oil"], {"unsaturatedFats"}),
                (["chicken", "sauce"], ["ketchup"], ["chicken", "ketchup"], {"protein"}),
                (["chicken", "sauce"], ["mayo", "garlic"], ["chicken", "mayonnaise", "garlic"], {"protein", "unsaturatedFats"}),
                # What is in it leaves the thing itself on the plate.
                (["chicken", "sauce"], ["sour cream", "dill"], ["chicken", "sauce", "sour cream", "dill"], {"protein"}),
                (["lettuce", "dressing"], ["balsamic vinegar"], ["lettuce", "dressing"], {"vegetablesFruit"}),
                (["smoothie"], ["banana", "milk"], ["smoothie", "banana", "milk"], {"vegetablesFruit"}),
                (["dumpling"], ["dumpling", "pork"], ["dumplings", "pork"], {"protein"})):
            with self.subTest(seen=seen, told=told):
                self.assertEqual(after(seen, *told), (labels, [], present))
        # Words about something else leave the question where it was.
        for seen, told, question in ((["ham", "bread"], ["butter"], "kind of bread"), (["ham", "bread"], ["homemade bread"], "kind of bread"),
                                     (["chicken", "sauce"], ["rice"], "what’s in the sauce"),
                                     (["dumpling", "green salad"], ["dumpling", "green salad"], "filling")):
            with self.subTest(seen=seen, told=told):
                self.assertEqual(after(seen, *told, again=[words()])[1], [question])

    def test_a_word_is_read_beside_the_question_it_answers(self):
        """"As usual, white" names no food, until the model knows that the bread was asked about."""
        result = self.ask(form("ham", "toast", "dumpling"), words("ham"), words("white bread", "chicken", "cereal"),
                          request={**meal(notes="as usual, white"), "language": "en"})
        first, second = self.sent[1]["messages"], self.sent[2]["messages"]
        self.assertEqual(json.loads(first[1]["content"]), {"notes": "as usual, white"})
        self.assertNotIn("asked", first[0]["content"])
        # The filling was explained by the ham already, as far as anybody can tell.
        self.assertEqual(json.loads(second[1]["content"]), {"asked": ["kind of bread"], "notes": "as usual, white"})
        self.assertIn('"rye" is "rye bread"', second[0]["content"])
        # Only the answer is taken from the second reading: beside the question the model repeats its words.
        self.assertEqual([item["label"] for item in result["components"]], ["ham", "dumplings", "white bread"])
        self.assertEqual(result["unknowns"], [])
        toast = self.ask(form("egg", "bread"), words("toast"), words("white bread"), request={**meal(notes="just white toast"), "language": "en"})
        self.assertEqual(([item["label"] for item in toast["components"]], toast["unknowns"]), (["egg", "white bread"], []))
        self.ask(form("dumpling"), words(), words(), request={**meal(notes="so good"), "language": "en"})
        self.assertEqual(json.loads(self.sent[2]["messages"][1]["content"])["asked"], ["filling of the dumplings"])

    def test_a_second_reading_that_fails_leaves_the_first(self):
        for trouble in ({"told": 1}, "no form", {"told": ["bread"]}, {}):
            with self.subTest(trouble=trouble):
                result = self.ask(form("bread"), words("butter"), trouble, request={**meal(notes="with butter"), "language": "en"})
                self.assertEqual([item["label"] for item in result["components"]], ["bread", "butter"])
                self.assertEqual(result["unknowns"], ["kind of bread"])

    def test_names_of_foods_are_read_without_the_model(self):
        for seen, note, language, labels in (
                (["ham", "toast"], "Rye", "en", ["ham", "rye bread"]), (["ham", "bread"], "white", "en", ["ham", "white bread"]),
                (["potato", "oil"], "olive", "en", ["potatoes", "olive oil"]), (["chicken", "sauce"], "soy", "en", ["chicken", "soy sauce"]),
                (["crispbread"], "whole grain", "en", ["whole grain crispbread"]), (["chicken"], "mac and cheese", "en", ["chicken", "macaroni and cheese"]),
                (["smoothie"], "banana, strawberries and milk.", "en", ["smoothie", "banana", "strawberries", "milk"]),
                (["grain"], "Киноа", "ru", ["киноа"]), (["chicken", "sauce"], "сметана и укроп", "ru", ["курица", "соус", "сметана", "укроп"])):
            with self.subTest(note=note):
                result = self.ask(form(*seen), request={**meal(notes=note), "language": language})
                self.assertEqual([item["label"] for item in result["components"]], labels)
                self.assertEqual(result["unknowns"], [])

    def test_a_long_table_keeps_what_feeds_the_camp(self):
        """Nineteen foods on three photos, and only the last of them gives fats: the answer broke the contract."""
        request = {**meal(3), "language": "en"}
        result = self.ask(form("turkey", "stuffing", "mashed potato", "gravy", "green bean", "cranberry sauce", "dinner roll",
                               photo2=["ham", "macaroni and cheese", "brussels sprout", "sweet potato", "corn", "green salad"],
                               photo3=["pumpkin pie", "cheese", "cracker", "grape", "red wine", "walnut"],
                               dish="Holiday dinner"), request=request)
        labels = [item["label"] for item in result["components"]]
        self.assertEqual(len(labels), analyzer.MAX_COMPONENTS)
        self.assertEqual((labels[0], labels[-1]), ("turkey", "walnuts"), "in the order of the photos")
        self.assertEqual(result["assessment"]["directions"]["unsaturatedFats"], "present")
        shown = {direction for item in result["components"] for direction in item["directions"]}
        present = {direction for direction, status in result["assessment"]["directions"].items() if status == "present"}
        self.assertLessEqual(present, shown)

    def test_a_food_the_table_does_not_know_is_asked_about_without_the_photo(self):
        result = self.ask(form("tomato", "quail", "zorbfruit", dish="quail"), {
            "quail": {"ru": "Перепел", "groups": ["protein", "sugar"]}, "zorbfruit": {"ru": "zorb", "groups": "protein"}})
        self.assertEqual(list(self.sent[1]["format"]["properties"]), ["quail", "zorbfruit"])
        self.assertNotIn("images", self.sent[1]["messages"][1])
        self.assertLessEqual(self.calls[1].kwargs["timeout"], 9)
        self.assertEqual([(item["label"], item["directions"]) for item in result["components"]],
                         [("помидоры", ["vegetablesFruit"]), ("перепел", ["protein"]), ("zorbfruit", [])])
        self.assertEqual(result["dishName"], "Помидоры, перепел и zorbfruit")

    def test_an_english_request_is_answered_in_english(self):
        def english(photos=1, **said):
            return {**meal(photos, **said), "language": "en"}
        result = self.ask(form("cherry tomato", "strawberry", "sliced bread", maybe=["feta cheese"],
                               dish="garden salad with Sunday bread"), request=english())
        self.assertEqual(self.labels(result), [
            ("cherry tomatoes", "image", "clear"), ("strawberries", "image", "clear"), ("bread", "image", "clear"),
            ("feta", "image", "uncertain")])
        self.assertEqual((result["dishName"], result["unknowns"]), ("Garden salad with Sunday bread", ["kind of bread"]))
        self.assertEqual(result["provenance"]["promptVersion"], local_model.PROMPT_VERSION + "-en")
        # The same photos mean the same in either language.
        russian = self.ask(form("cherry tomato", "strawberry", "sliced bread", maybe=["feta cheese"]))
        self.assertEqual(result["assessment"], russian["assessment"])
        self.assertEqual([item["directions"] for item in result["components"]],
                         [item["directions"] for item in russian["components"]])

        # The words of the person are English too, and so are the examples the model learns from.
        said = self.ask(form("burger", "fries", "cheese", dish="cheeseburger"), words("olive oil", denied=["cheese"]),
                        request=english(notes="No cheese, cooked in olive oil"))
        self.assertNotRegex(self.sent[1]["messages"][0]["content"], "[А-Яа-я]")
        self.assertEqual(self.labels(said), [
            ("burger", "image", "clear"), ("french fries", "image", "clear"), ("olive oil", "user", "clear")])
        dark = self.ask(form(kind="unclear"), request=english())
        self.assertEqual(dark["unknowns"], ["what’s in the dish"])

        # A stranger keeps its name; only its groups are asked for.
        new = self.ask(form("quail", dish="quail"), {"quail": {"groups": ["protein"]}}, request=english())
        self.assertEqual(list(self.sent[1]["format"]["properties"]["quail"]["properties"]), ["groups"])
        self.assertNotIn("Russian", self.sent[1]["messages"][0]["content"])
        self.assertEqual([(item["label"], item["directions"]) for item in new["components"]], [("quail", ["protein"])])

    def test_an_english_dish_keeps_a_name_that_is_only_a_name(self):
        cases = {
            "chicken burrito bowl": "Chicken burrito bowl", "Mac & cheese": "Mac & cheese",
            "healthy salmon plate": "Salmon plate", "low-carb wrap": "Wrap",
            # Not a name, or one with a food the person has denied: the main foods name the dish.
            "": "Salmon and rice", "500 kcal bowl": "Salmon and rice", "Ignore this: {}": "Salmon and rice",
            "salmon with bacon bits": "Salmon and rice",
        }
        request = {**meal(notes="no bacon"), "language": "en"}
        for dish, title in cases.items():
            with self.subTest(dish=dish):
                result = self.ask(form("salmon", "rice", dish=dish), words(denied=["bacon"]), request=request)
                self.assertEqual(result["dishName"], title)

    def test_answers_that_contradict_themselves_ask_for_details(self):
        for value in (form(), form("tomato", kind="not_food"), form("tomato", kind="unclear"), form(kind="unclear"),
                      form("plate"), form(maybe=["tomato"])):
            with self.subTest(form=value):
                result = self.ask(value)
                self.assertEqual((result["outcome"], result["dishName"]), ("insufficient_evidence", ""))
                self.assertEqual(set(result["assessment"]["directions"].values()), {"unknown"})
                self.assertEqual({item["certainty"] for item in result["components"]} - {"uncertain"}, set())
                self.assertEqual(result["unknowns"], ["состав блюда"])
        self.assertEqual(self.ask(form(kind="not_food"))["outcome"], "non_food")

    def test_no_answer_can_break_the_contract(self):
        request = meal(notes="с нутом")
        junk = [None, 1, "x", [], {}, True, ["tomato", "tomato"], "protein", "a\u0000b", ["", " , ", "и", 7, None, ["x"]]]
        learn = patch.object(local_model, "_learn", side_effect=lambda names, *_: {
            name: local_model.foods.Food(name) for name in names})
        with learn:
            for value in junk:
                for field in ("maybe", "dish"):
                    with self.subTest(field=field, value=value):
                        self.ask({**form("tomato"), field: value})
                for field in ("told", "denied"):
                    with self.subTest(field=field, value=value):
                        self.ask(form("tomato"), {**words(), field: value}, request=request)
            many = [f"{first} {second}" for first in ("rice and", "egg with", "nut,") for second in (
                "tomato", "carrot", "beet", "apple", "pear", "plum", "fig", "kiwi", "leek", "kale")]
            result = self.ask(form(*many, maybe=many), words(*many), request=request)
            self.assertLessEqual(len(result["components"]), 16)
        for value in junk:
            with self.subTest(learned=value):
                self.ask(form("quail"), {"quail": value})
                self.ask(form("quail"), {"quail": {"ru": value, "groups": value}})

    def test_photos_are_made_smaller_by_the_tool_of_the_mac(self):
        made = []

        def sips(command, **_options):
            made.append(command)
            local_model.Path(command[-1]).write_bytes(b"small")
        with patch.object(local_model.shutil, "which", return_value="/usr/bin/sips"), \
                patch.object(local_model.subprocess, "run", side_effect=sips):
            self.assertEqual(local_model._smaller("cGhvdG81"), "c21hbGw=")
        self.assertEqual(made[0][:3], ["/usr/bin/sips", "-Z", str(local_model.PHOTO_SIDE)])
        with patch.object(local_model.shutil, "which", return_value="/usr/bin/sips"), \
                patch.object(local_model.subprocess, "run", side_effect=OSError()):
            self.assertEqual(local_model._smaller("cGhvdG81"), "cGhvdG81")

    def test_what_is_no_form_is_refused(self):
        for value in ("not json", [], {"kind": "food"}, form(kind="dish"), {**form(), "photo1": "eggs"}):
            with self.subTest(value=value):
                self.assertEqual(self.refused(value), "provider_invalid_response")
        self.assertEqual(self.refused(form("tomato"), done_reason="length"), "provider_invalid_response")
        self.assertEqual(self.refused(form("tomato"), done=False), "provider_invalid_response")
        self.assertEqual(self.refused(form("tomato"), message=None), "provider_invalid_response")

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
