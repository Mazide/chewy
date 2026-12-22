"""The foods a local model may name: what each is called and what it gives the camp.

The model only says in English what it sees. What a food means is decided here, where it can be
read, checked and corrected without the model. The rules behind the letters: docs/NUTRITION.md.

One line of the table is one food: Russian name | what it gives | English names | open question.
P protein, C carbohydrates with fibre, F unsaturated fats, V vegetables and fruit, - none of them.
A small letter is something the word says and a photo cannot show: "whole grain bread" counts from
the words of the person and stays a doubt on a photo. With "?" the word leaves it open as well, so
the food gives nothing until the question is answered: "bread", "oil", "sauce". A question without a
letter is about something hidden, which may give anything: the filling of a dumpling.

The Russian name tells one food from another. To a person who reads English a food is shown by the first
of its English names, or by the words in `_SHOWN` where a person says it otherwise.
"""

from __future__ import annotations

import re
import unicodedata
from typing import NamedTuple

from .analyzer import DIRECTIONS


_LETTERS = dict(zip("PCFV", DIRECTIONS))

_TABLE = """
# Meat and poultry
курица | P | chicken, chicken breast, chicken thigh, chicken leg, chicken wing, chicken drumstick, poultry
курица в панировке | P | fried chicken, breaded chicken, chicken tender, chicken strip
наггетсы | P | nugget, chicken nugget
индейка | P | turkey, turkey breast
утка | P | duck, duck breast
говядина | P | beef, roast beef
тушёная говядина | P | beef stew, braised beef
стейк | P | steak, beef steak
свинина | P | pork, pork chop, pulled pork, pork belly, pork rib
рёбрышки | P | rib, spare rib
баранина | P | lamb, mutton, lamb chop
мясо | P | meat, sliced meat
мясной фарш | P | ground meat, minced meat, ground beef, minced beef, mince, ground pork, ground turkey, meat sauce, bolognese sauce
котлета | P | cutlet, patty, meat patty, beef patty, burger patty, chicken cutlet, meat cutlet, veggie patty
рыбная котлета | P | fish cake, fish cutlet, crab cake
котлета из нута | PC | chickpea cutlet, chickpea patty
котлета из чечевицы | PC | lentil cutlet, lentil patty
котлета из фасоли | PC | bean cutlet, bean patty, black bean patty
фрикадельки | P | meatball
шашлык | P | shashlik, kebab, skewer, meat skewer, shish kebab, chicken skewer
шницель | P | schnitzel
гуляш | P | goulash
ветчина | P | ham, prosciutto, jamon
колбаса | P | sausage, salami, pepperoni, cold cut, deli meat, bologna, chorizo
сосиски | P | frankfurter, wiener, hot dog sausage
бекон | P | bacon
печень | P | liver, chicken liver, beef liver
паштет | P | pate, liver pate

# Fish
лосось | PF | salmon, smoked salmon, salmon fillet, salmon steak
форель | PF | trout
скумбрия | PF | mackerel
сельдь | PF | herring
сардины | PF | sardine
анчоусы | PF | anchovy
тунец | P | tuna, canned tuna
треска | P | cod
сибас | P | sea bass, seabass
дорадо | P | sea bream, dorado
рыба | P | fish, white fish, fried fish, fish fillet, tilapia, halibut, haddock, pollock, pike perch
рыбные палочки | P | fish stick, fish finger
рыба с картофелем фри | P | fish and chips
икра | P | caviar, roe, salmon roe

# Seafood
креветки | P | shrimp, prawn
кальмар | P | squid, calamari
осьминог | P | octopus
мидии | P | mussel
гребешки | P | scallop
краб | P | crab, crab meat
крабовые палочки | P | crab stick, surimi, imitation crab
морепродукты | P | seafood
сашими | P | sashimi
суши | - | sushi, nigiri | начинка
роллы | - | sushi roll, maki, maki roll, california roll, salmon roll, tuna roll, cucumber roll | начинка

# Eggs
яйцо | P | egg
варёное яйцо | P | boiled egg, hard boiled egg, soft boiled egg
яичница | P | fried egg, sunny side up egg
болтунья | P | scrambled egg
яйцо пашот | P | poached egg
омлет | P | omelette, omelet, frittata
шакшука | PV | shakshuka
перепелиное яйцо | P | quail egg
яичный белок | P | egg white
желток | P | egg yolk

# Milk
творог | P | cottage cheese, curd, farmer cheese, tvorog, quark
сырники | P | syrniki, cottage cheese pancake, cheese pancake
творожная запеканка | P | cottage cheese casserole
йогурт | P | yogurt, yoghurt, greek yogurt, plain yogurt
кефир | P | kefir
молоко | - | milk
растительное молоко | - | almond milk, oat milk, soy milk, coconut milk
сметана | - | sour cream
сливки | - | cream, whipped cream
сливочное масло | - | butter
сгущёнка | - | condensed milk

# Cheese
сыр | P | cheese, hard cheese, cheddar, gouda, blue cheese, brie, camembert, goat cheese, halloumi, grated cheese, melted cheese
фета | P | feta, feta cheese
моцарелла | P | mozzarella, mozzarella cheese
пармезан | P | parmesan, parmesan cheese
сливочный сыр | - | cream cheese

# Beans
нут | PC | chickpea, garbanzo, garbanzo bean
фасоль | PC | bean, kidney bean, black bean, white bean, red bean, baked bean, pinto bean
чечевица | PC | lentil, red lentil, green lentil
горох | PC | split pea, yellow pea, pea puree
зелёный горошек | CV | pea, green pea
эдамаме | PC | edamame, soybean, soy bean
тофу | P | tofu
соевое мясо | P | soy meat, soy mince, soy protein, soya chunk, plant based meat, vegan meat, vegetarian meat, meat substitute, seitan
темпе | P | tempeh
хумус | PC | hummus
фалафель | PC | falafel
стручковая фасоль | V | green bean, string bean, french bean

# Grains
овсянка | C | oatmeal, oat, oat porridge, rolled oat, overnight oat, oat flake
гречка | C | buckwheat, buckwheat porridge, buckwheat groat, kasha
булгур | C | bulgur, bulgur wheat
киноа | C | quinoa
перловка | C | pearl barley, barley
полба | C | spelt, farro
пшено | C | millet, millet porridge
мюсли | C | muesli
гранола | C | granola
отруби | C | bran, wheat bran, oat bran
каша | c? | porridge, hot cereal | вид крупы
крупа | c? | grain, cooked grain, groat, mixed grain, cereal grain | вид крупы
хлопья | c? | cereal, breakfast cereal | вид хлопьев
кукурузные хлопья | - | corn flake, cornflake
манная каша | - | semolina, semolina porridge
рисовая каша | - | rice porridge, congee
полента | - | polenta, cornmeal, grit
кускус | - | couscous
рис | - | rice, white rice, steamed rice, fried rice, sushi rice
бурый рис | c | brown rice, whole grain rice
дикий рис | c | wild rice, black rice, red rice
плов | - | pilaf, plov, rice pilaf
ризотто | - | risotto
паэлья | - | paella

# Bread and dough
хлеб | c? | bread, toast, loaf, sourdough, sourdough bread | вид хлеба
цельнозерновой хлеб | c | whole grain bread, wholegrain bread, whole wheat bread, wholewheat bread, wholemeal bread, multigrain bread, grain bread, whole grain toast, whole wheat toast, wholegrain toast
зерновой хлеб | c | seeded bread, seed bread, seeded toast
ржаной хлеб | c | rye bread, rye toast, pumpernickel, borodinsky bread
тёмный хлеб | c? | dark bread, brown bread, black bread | вид хлеба
белый хлеб | - | white bread, white toast
багет | - | baguette
чиабатта | - | ciabatta
фокачча | - | focaccia
чесночный хлеб | - | garlic bread
банановый хлеб | - | banana bread
кукурузный хлеб | - | cornbread, corn bread
хлебцы | c? | crispbread, crisp bread, rice cake | вид хлебцев
гренки | - | crouton
сухари | - | breadcrumb, bread crumb, rusk
булочка | - | bun, bread roll, roll, brioche, burger bun, hamburger bun, sesame bun, sesame seed bun, dinner roll
бейгл | - | bagel
лаваш | - | lavash, flatbread, flat bread
пита | - | pita, pita bread
наан | - | naan, naan bread
тортилья | - | tortilla, wrap
цельнозерновая тортилья | c | whole wheat tortilla, whole grain tortilla
макароны | - | pasta, macaroni, penne, fusilli, farfalle, rigatoni, tagliatelle, fettuccine, linguine
спагетти | - | spaghetti
цельнозерновые макароны | c | whole wheat pasta, whole grain pasta, wholegrain pasta, whole wheat spaghetti, whole grain spaghetti
лапша | - | noodle, ramen noodle, udon, egg noodle, rice noodle, glass noodle
гречневая лапша | c | soba, buckwheat noodle
макароны с сыром | P | macaroni and cheese, mac and cheese
лазанья | - | lasagna, lasagne | начинка
пельмени | - | pelmeni, dumpling, meat dumpling, wonton, momo | начинка
гёдза | - | gyoza, potsticker | начинка
хинкали | - | khinkali | начинка
манты | - | manti | начинка
вареники | - | vareniki, varenyky, pierogi | начинка
равиоли | - | ravioli, tortellini | начинка
ньокки | - | gnocchi
блины | - | blini, crepe, thin pancake
оладьи | - | pancake, fritter
вафли | - | waffle
пицца | - | pizza, pizza crust, margherita pizza, pepperoni pizza
хачапури | P | khachapuri
пирог | - | pie, savory pie | начинка
пирожок | - | pirozhok, pirozhki, hand pie, turnover | начинка
киш | P | quiche
чебурек | - | cheburek | начинка
самса | - | samsa, samosa | начинка
спринг-роллы | - | spring roll, egg roll, summer roll | начинка
бургер | P | burger, hamburger, cheeseburger, chicken burger, veggie burger
хот-дог | P | hot dog
сэндвич | - | sandwich, panini, club sandwich, sub sandwich | начинка
бутерброд | - | open sandwich, open faced sandwich | начинка
шаурма | - | shawarma, doner, doner kebab, gyro | начинка
буррито | - | burrito | начинка
тако | - | taco | начинка
кесадилья | - | quesadilla | начинка
тост с авокадо | FV | avocado toast
французский тост | - | french toast

# Potatoes
картофель | - | potato, boiled potato, baked potato, roasted potato, potato wedge, new potato
картофельное пюре | - | mashed potato, potato puree
картофель фри | - | fry, french fry, potato fry
драники | - | potato pancake, hash brown, latke
чипсы | - | chip, potato chip, crisp, potato crisp
начос | - | nacho, tortilla chip
батат | - | sweet potato, yam

# Soups and stews
суп | - | soup, cream soup, broth soup, potato soup | состав супа
бульон | - | broth, stock, bone broth
борщ | V | borscht, borsch, beet soup
щи | V | shchi, cabbage soup
солянка | - | solyanka | состав супа
окрошка | V | okroshka
уха | P | ukha, fish soup
куриный суп | P | chicken soup, chicken noodle soup
овощной суп | V | vegetable soup, minestrone
томатный суп | V | tomato soup, gazpacho
грибной суп | V | mushroom soup
тыквенный суп | V | pumpkin soup
гороховый суп | PC | pea soup, split pea soup
чечевичный суп | PC | lentil soup
рамен | - | ramen | состав супа
фо | - | pho, pho soup | состав супа
мисо-суп | - | miso soup
том-ям | - | tom yum, tom yum soup | состав супа
рагу | - | stew, ragout | состав рагу
овощное рагу | V | vegetable stew, ratatouille
карри | - | curry | состав карри
чили кон карне | PC | chili con carne, chilli con carne, bean chili
запеканка | - | casserole, gratin | состав запеканки
вок | - | stir fry, wok | состав вока
голубцы | V | cabbage roll, stuffed cabbage
фаршированный перец | V | stuffed pepper

# Salads
салат | V | salad, green salad, mixed salad, vegetable salad, garden salad, side salad
греческий салат | V | greek salad
салат «Цезарь» | V | caesar salad, chicken caesar salad
салат с тунцом | PV | tuna salad
салат с курицей | PV | chicken salad
салат из капусты | V | coleslaw, cabbage salad, slaw
капрезе | PV | caprese, caprese salad
винегрет | V | vinegret, beet salad
оливье | - | olivier, olivier salad, russian salad, potato salad | состав салата
селёдка под шубой | PV | herring under fur coat, shuba
салат из водорослей | V | seaweed salad, chuka
фруктовый салат | V | fruit salad

# Vegetables
помидоры | V | tomato, sliced tomato, plum tomato, roasted tomato
помидоры черри | V | cherry tomato, grape tomato
вяленые помидоры | V | sun dried tomato, dried tomato
огурцы | V | cucumber
солёные огурцы | V | pickle, pickled cucumber, gherkin, dill pickle
морковь | V | carrot, baby carrot
капуста | V | cabbage, white cabbage, green cabbage
краснокочанная капуста | V | red cabbage, purple cabbage
пекинская капуста | V | napa cabbage, chinese cabbage
пак-чой | V | bok choy, pak choi
квашеная капуста | V | sauerkraut
кимчи | V | kimchi
брокколи | V | broccoli, broccolini
цветная капуста | V | cauliflower
брюссельская капуста | V | brussels sprout, brussel sprout
кольраби | V | kohlrabi
кейл | V | kale
кабачок | V | zucchini, courgette, summer squash
баклажан | V | eggplant, aubergine
тыква | V | pumpkin, squash, butternut squash
сладкий перец | V | bell pepper, sweet pepper, red pepper, yellow pepper, green pepper, orange pepper, capsicum
перец | V | pepper, roasted pepper
острый перец | V | chili, chilli, chili pepper, chilli pepper, jalapeno, hot pepper, red chili
лук | V | onion, white onion, yellow onion, fried onion
красный лук | V | red onion
маринованный лук | V | pickled onion
зелёный лук | V | scallion, green onion, spring onion, chive
лук-порей | V | leek
луковые кольца | - | onion ring
свёкла | V | beet, beetroot
редис | V | radish
дайкон | V | daikon, daikon radish
репа | V | turnip
шпинат | V | spinach
руккола | V | arugula, rocket
листья салата | V | lettuce, salad leaf, leafy green, salad green, mixed green, romaine, iceberg lettuce
микрозелень | V | microgreen
сельдерей | V | celery
спаржа | V | asparagus
артишоки | V | artichoke
фенхель | V | fennel
бамия | V | okra
кукуруза | V | corn, sweet corn, sweetcorn, corn on the cob, corn kernel, baby corn
грибы | V | mushroom, wild mushroom, shiitake
шампиньоны | V | champignon, button mushroom
ростки | V | sprout, bean sprout, soybean sprout
морская капуста | V | seaweed, wakame
овощи | V | vegetable, mixed vegetable, vegetable mix, veggie, steamed vegetable, stir fried vegetable
авокадо | FV | avocado
гуакамоле | FV | guacamole
оливки | F | olive, black olive, green olive, kalamata olive
сальса | V | salsa
томатный соус | V | tomato sauce, marinara, marinara sauce, tomato puree, tomato paste

# Fruit and berries
яблоко | V | apple, green apple, red apple
груша | V | pear
банан | V | banana
апельсин | V | orange, orange slice
мандарин | V | mandarin, tangerine, clementine
грейпфрут | V | grapefruit
виноград | V | grape
клубника | V | strawberry
голубика | V | blueberry
малина | V | raspberry
ежевика | V | blackberry
вишня | V | cherry, sour cherry
черешня | V | sweet cherry
смородина | V | currant, blackcurrant, redcurrant, black currant, red currant
крыжовник | V | gooseberry
клюква | V | cranberry
ягоды | V | berry, mixed berry
слива | V | plum
персик | V | peach
нектарин | V | nectarine
абрикос | V | apricot
киви | V | kiwi, kiwifruit, kiwi fruit
ананас | V | pineapple
манго | V | mango
папайя | V | papaya
арбуз | V | watermelon
дыня | V | melon, cantaloupe, honeydew
гранат | V | pomegranate, pomegranate seed
питахайя | V | dragon fruit, dragonfruit, pitaya
хурма | V | persimmon
инжир | V | fig
маракуйя | V | passion fruit
личи | V | lychee
фрукты | V | fruit, mixed fruit
яблочное пюре | V | applesauce, apple sauce
сухофрукты | V | dried fruit
курага | V | dried apricot
изюм | V | raisin
финики | V | date
чернослив | V | prune
вяленая клюква | V | dried cranberry
лимон | - | lemon
лайм | - | lime
кокос | - | coconut, coconut flake, shredded coconut

# Nuts, seeds and oils
орехи | PF | nut, mixed nut
миндаль | PF | almond
грецкие орехи | PF | walnut
кешью | PF | cashew
фундук | PF | hazelnut
фисташки | PF | pistachio
арахис | PF | peanut
пекан | PF | pecan
кедровые орехи | PF | pine nut
арахисовая паста | PF | peanut butter
ореховая паста | PF | nut butter, almond butter
семечки | PF | seed, sunflower seed, mixed seed
тыквенные семечки | PF | pumpkin seed, pepita
семена чиа | F | chia, chia seed
чиа-пудинг | F | chia pudding
семена льна | F | flaxseed, flax seed, linseed
кунжут | F | sesame, sesame seed
мак | - | poppy seed
тахини | F | tahini
оливковое масло | f | olive oil
подсолнечное масло | f | sunflower oil
растительное масло | f | vegetable oil, canola oil, rapeseed oil, plant oil
масло | f? | oil, cooking oil | вид масла
заправка | f? | dressing, salad dressing, vinaigrette | состав заправки
соус | f? | sauce, dip, dipping sauce, creamy sauce | состав соуса
майонез | f | mayonnaise, mayo, aioli
песто | f | pesto, pesto sauce

# Sauces and spreads without a direction
соевый соус | - | soy sauce
кетчуп | - | ketchup
горчица | - | mustard
терияки | - | teriyaki, teriyaki sauce
сливочный соус | - | cream sauce, white sauce, bechamel, alfredo sauce
сырный соус | - | cheese sauce
йогуртовый соус | - | yogurt sauce, yoghurt sauce, tzatziki, yogurt dip
сметанный соус | - | sour cream sauce
острый соус | - | hot sauce, chili sauce, sriracha, sweet chili sauce
кисло-сладкий соус | - | sweet and sour sauce, sweet sour sauce
барбекю | - | barbecue sauce, bbq sauce
подлива | - | gravy
хрен | - | horseradish
васаби | - | wasabi
маринованный имбирь | - | ginger, pickled ginger
мёд | - | honey
варенье | - | jam, marmalade, fruit jam
сироп | - | syrup, maple syrup
шоколадная паста | - | chocolate spread, nutella, hazelnut spread

# Greens and seasoning that are seen but only touch a dish
зелень | - | herb, green, fresh herb, garnish
петрушка | - | parsley
укроп | - | dill
кинза | - | cilantro, coriander
базилик | - | basil, basil leaf
мята | - | mint
розмарин | - | rosemary
чеснок | - | garlic
нори | - | nori
каперсы | - | caper

# Sweets and snacks
торт | - | cake, chocolate cake, birthday cake, layer cake
чизкейк | - | cheesecake
яблочный пирог | - | apple pie, fruit pie, berry pie
тарт | - | tart, fruit tart
пирожное | - | pastry, sweet pastry, eclair, danish
круассан | - | croissant
пончик | - | donut, doughnut
маффин | - | muffin
капкейк | - | cupcake
брауни | - | brownie
печенье | - | cookie, biscuit
пряник | - | gingerbread
шоколад | - | chocolate, chocolate chip, chocolate bar
конфеты | - | candy, sweet, bonbon, truffle
мармелад | - | gummy, jelly bean, gummy bear
зефир | - | marshmallow, zefir
халва | - | halva
мороженое | - | ice cream, gelato, sorbet
пудинг | - | pudding, custard, panna cotta
крем-брюле | - | creme brulee
рисовый пудинг | - | rice pudding
тирамису | - | tiramisu
желе | - | jelly, jello
протеиновый батончик | P | protein bar
злаковый батончик | c? | granola bar, cereal bar, muesli bar | состав батончика
крекеры | - | cracker, saltine
крендель | - | pretzel
попкорн | c | popcorn

# Drinks
кофе | - | coffee, espresso, americano, black coffee
капучино | - | cappuccino
латте | - | latte, flat white, milk coffee, coffee with milk, iced coffee, iced latte
чай | - | tea, green tea, black tea, herbal tea
матча | - | matcha, matcha latte
какао | - | cocoa, hot chocolate
сок | - | juice, orange juice, apple juice, fruit juice
томатный сок | - | tomato juice
смузи | v? | smoothie, green smoothie, smoothie bowl | состав смузи
компот | - | compote, kompot
морс | - | mors, berry drink
лимонад | - | lemonade, iced tea
газировка | - | soda, cola, soft drink
квас | - | kvass
молочный коктейль | - | milkshake
протеиновый коктейль | P | protein shake
пиво | - | beer
вино | - | wine, red wine, white wine
коктейль | - | cocktail, drink
"""

# What a model lists by mistake: things of the table and what no diary needs.
_NO_FOOD = """
water, sparkling water, ice, ice cube, salt, sugar, spice, seasoning, black pepper, pepper flake, powdered sugar,
cinnamon, vinegar, plate, bowl, cup, glass, mug, fork, knife, spoon, chopstick, napkin, tray, board, cutting board,
table, tablecloth, packaging, wrapper, bottle, jar, coffee bean, food, meal, dish, breakfast, lunch, dinner, snack,
sprinkle, topping, crumb
"""

# Words around a food that are not the food: "slice of lemon", "lettuce leaf".
_PARTS = {
    "slice", "piece", "leaf", "wedge", "segment", "half", "chunk", "cube", "strip", "floret", "stalk", "stick", "fillet",
    "ring", "portion", "serving", "side", "pile", "handful", "bowl", "cup", "glass", "plate", "garnish", "topping", "bit",
}
_SMALL_WORDS = {"a", "an", "the", "some", "of", "and", "or"}
_JOINTS = re.compile(r",|;|/|&|\+|\b(?:and|with|on|in|over|plus|served|topped|by)\b")
_IRREGULAR = {
    "leaves": "leaf", "halves": "half", "loaves": "loaf", "cookies": "cookie", "brownies": "brownie",
    "smoothies": "smoothie", "pies": "pie", "veggies": "veggie", "hummus": "hummus",
}


class Food(NamedTuple):
    name: str
    directions: tuple[str, ...] = ()
    # Whether a photo is enough to believe the directions; the word of a person always is.
    by_photo: bool = True
    # What stays unknown whoever names the food, and the directions behind it.
    question: str = ""
    open: tuple[str, ...] = ()
    english: str = ""

    def called(self, language: str) -> str:
        return self.english if language == "en" else self.name

    def asked(self, language: str) -> str:
        return _QUESTIONS[self.question] if language == "en" and self.question else self.question


NOTHING = Food("")

# One word for many foods of the table: its name, the English word, the part of the table.
FAMILIES = {"мясо": ("meat", "Meat and poultry"), "рыба": ("fish", "Fish"), "морепродукты": ("seafood", "Seafood"),
            "яйцо": ("egg", "Eggs"), "сыр": ("cheese", "Cheese")}

# The questions of the table for a person who reads English.
_QUESTIONS = {
    "вид крупы": "kind of grain", "вид масла": "kind of oil", "вид хлеба": "kind of bread",
    "вид хлебцев": "kind of crispbread", "вид хлопьев": "kind of cereal", "начинка": "filling",
    "состав батончика": "what’s in the bar", "состав вока": "what’s in the stir-fry",
    "состав запеканки": "what’s in the casserole", "состав заправки": "what’s in the dressing",
    "состав карри": "what’s in the curry", "состав рагу": "what’s in the stew", "состав салата": "what’s in the salad",
    "состав смузи": "what’s in the smoothie", "состав соуса": "what’s in the sauce", "состав супа": "what’s in the soup",
}
# A model names one thing, "cherry tomato"; a person has "cherry tomatoes".
_SHOWN = {
    "наггетсы": "chicken nuggets", "рёбрышки": "ribs", "котлета": "patty", "котлета из нута": "chickpea patty",
    "котлета из чечевицы": "lentil patty", "котлета из фасоли": "bean patty", "фрикадельки": "meatballs",
    "шашлык": "kebab", "сосиски": "frankfurters", "сардины": "sardines", "анчоусы": "anchovies",
    "рыбные палочки": "fish sticks", "мидии": "mussels", "гребешки": "scallops", "крабовые палочки": "crab sticks",
    "роллы": "sushi rolls", "болтунья": "scrambled eggs", "нут": "chickpeas", "фасоль": "beans", "чечевица": "lentils",
    "горох": "split peas", "зелёный горошек": "peas", "стручковая фасоль": "green beans", "крупа": "grains",
    "кукурузные хлопья": "corn flakes", "гренки": "croutons", "сухари": "breadcrumbs", "лапша": "noodles",
    "оладьи": "pancakes", "вафли": "waffles", "спринг-роллы": "spring rolls",
    "тако": "tacos", "французский тост": "French toast", "картофель": "potatoes", "картофельное пюре": "mashed potatoes",
    "картофель фри": "fries", "драники": "potato pancakes", "чипсы": "chips", "начос": "nachos", "вок": "stir-fry",
    "голубцы": "cabbage rolls", "греческий салат": "Greek salad", "салат «Цезарь»": "Caesar salad",
    "помидоры": "tomatoes", "помидоры черри": "cherry tomatoes", "вяленые помидоры": "sun-dried tomatoes",
    "солёные огурцы": "pickles", "морковь": "carrots", "брюссельская капуста": "Brussels sprouts",
    "острый перец": "hot pepper", "луковые кольца": "onion rings", "свёкла": "beets", "редис": "radishes",
    "репа": "turnips", "микрозелень": "microgreens", "артишоки": "artichokes", "грибы": "mushrooms",
    "шампиньоны": "button mushrooms", "ростки": "sprouts", "овощи": "vegetables", "оливки": "olives",
    "виноград": "grapes", "клубника": "strawberries", "голубика": "blueberries", "малина": "raspberries",
    "ежевика": "blackberries", "вишня": "cherries", "черешня": "sweet cherries", "смородина": "currants",
    "крыжовник": "gooseberries", "клюква": "cranberries", "ягоды": "berries", "инжир": "figs",
    "курага": "dried apricots", "изюм": "raisins", "финики": "dates", "чернослив": "prunes",
    "вяленая клюква": "dried cranberries", "орехи": "nuts", "миндаль": "almonds", "грецкие орехи": "walnuts",
    "кешью": "cashews", "фундук": "hazelnuts", "фисташки": "pistachios", "арахис": "peanuts", "пекан": "pecans",
    "кедровые орехи": "pine nuts", "семечки": "seeds", "тыквенные семечки": "pumpkin seeds", "семена чиа": "chia seeds",
    "кунжут": "sesame seeds", "мак": "poppy seeds", "маринованный имбирь": "pickled ginger", "зелень": "herbs",
    "каперсы": "capers", "крем-брюле": "crème brûlée", "печенье": "cookies", "мармелад": "gummies",
    "зефир": "marshmallows", "крекеры": "crackers",
}


def _words(text: str) -> list[str]:
    """The words of a name, each in the one form in which singular and plural meet."""
    plain = unicodedata.normalize("NFKD", text).encode("ascii", "ignore").decode().lower()
    plain = re.sub(r"\([^)]*\)|'s\b", " ", plain)
    words = []
    for word in re.findall(r"[a-z]+", plain):
        if word in _IRREGULAR:
            word = _IRREGULAR[word]
        elif word.endswith("ies") and len(word) > 4:
            word = word[:-3] + "y"
        elif word.endswith(("oes", "ches", "shes", "sses", "xes")):
            word = word[:-2]
        elif word.endswith("s") and not word.endswith(("ss", "us", "is")):
            word = word[:-1]
        if word not in _SMALL_WORDS:
            words.append(word)
    return words


def _key(text: str) -> str:
    return " ".join(_words(text))


def _read_table() -> tuple[dict[str, Food], dict[str, set[str]]]:
    known, parts, part = {_key(name): NOTHING for name in _NO_FOOD.split(",")}, {}, set()
    for line in _TABLE.splitlines():
        if line.startswith("#"):
            part = parts[line.strip("# ")] = set()
        if not line.strip() or line.startswith("#"):
            continue
        name, gives, english, *question = (field.strip() for field in line.split("|"))
        part.add(name)
        letters = gives.strip("-?")
        directions = tuple(_LETTERS[letter] for letter in letters.upper())
        shown = _SHOWN.get(name) or english.split(",")[0].strip()
        if gives.endswith("?"):
            food = Food(name, question=question[0], open=directions, english=shown)
        else:
            food = Food(name, directions, letters == letters.upper(), *question, *([DIRECTIONS] if question else []),
                        english=shown)
        for word in english.split(","):
            key = _key(word)
            if known.setdefault(key, food) != food:
                raise ValueError(f"{word.strip()} is in the table twice")
    return known, parts


_KNOWN, _PARTS_OF_TABLE = _read_table()


def kin(names: set[str]) -> set[str]:
    """The foods and all they stand for: where there is no "мясо" there is no beef."""
    return names.union(*(_PARTS_OF_TABLE[FAMILIES[name][1]] for name in names if name in FAMILIES))


def find(text: str) -> Food | None:
    """The food behind one English name, `NOTHING` for a thing that is no food, None for an unknown one.

    English puts the main word last, so "roasted red pepper" is found as "red pepper"."""
    words = _words(text)
    if not words:
        return None if any(char.isalpha() for char in text) else NOTHING
    while words:
        for start in range(len(words)):
            food = _KNOWN.get(" ".join(words[start:]))
            if food:
                return food
        if words[-1] not in _PARTS:
            return None
        words = words[:-1]
    return NOTHING


def split(text: str) -> list[str]:
    """The names in one entry: a model may write "rice and beans" where one food was asked for."""
    if _key(text) in _KNOWN:
        return [text]
    return [part.strip() for part in _JOINTS.split(text.lower()) if part.strip()]


def named(text: str) -> set[str]:
    """The foods an English text names anywhere in it, by their Russian names.

    "Cherry tomatoes" are tomatoes too, and no cherries."""
    words, found, start = _words(text), set(), 0
    while start < len(words):
        end = next((end for end in range(len(words), start, -1) if " ".join(words[start:end]) in _KNOWN), start)
        names = (" ".join(words[first:end]) for first in range(start, end))
        found.update(_KNOWN[name].name for name in names if name in _KNOWN)
        start = max(end, start + 1)
    return found - {NOTHING.name}


def listing(names: list[str], language: str = "ru") -> str:
    """Names in one line, as a person says them: «Лосось, морковь и брокколи», “Salmon, carrots, and broccoli”."""
    joint = " и " if language != "en" else " and " if len(names) == 2 else ", and "
    text = joint.join([", ".join(names[:-1]), names[-1]]) if len(names) > 1 else "".join(names)
    return text[:1].upper() + text[1:]


def dish(text: str, seen: list[str]) -> str:
    """The Russian name of a whole dish, or nothing when some part of it is unknown.

    A food seen in it lends its closer name: "eggs and toast" with a "fried egg" is «Яичница и хлеб»."""
    closer = {_words(name)[-1]: name for name in reversed(seen) if _words(name)}
    names = []
    for part in split(text):
        words = _words(part)
        food = find(closer.get(part, part) if len(words) != 1 else closer.get(words[0], part))
        if food is None or food is NOTHING:
            return ""
        if food.name not in names:
            names.append(food.name)
    return listing(names) if 0 < len(names) <= 3 else ""
