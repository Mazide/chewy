"""The foods a local model may name: what each is called and what it gives the camp.

The model only says in English what it sees. What a food means is decided here, where it can be
read, checked and corrected without the model. The rules behind the letters: docs/NUTRITION.md.

One line of the table is one food: Russian name | what it gives | English names | open question.
P protein, C carbohydrates with fibre, F unsaturated fats, V vegetables and fruit, - none of them.
A small letter is something the word says and a photo cannot show: "whole grain bread" counts from
the words of the person and stays a doubt on a photo. With "?" the word leaves it open as well, so
the food gives nothing until the question is answered: "bread", "oil", "sauce". A question without a
letter is about something hidden, which may give anything: the filling of a dumpling.

A dish may be named after what is in it: "turkey sandwich" is turkey and a sandwich, and nobody is
asked about the filling. Such a pair needs no line of its own, see `_FILLED`.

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
курица | P | chicken, chicken breast, chicken thigh, chicken leg, chicken drumstick, poultry, chicken marsala, chicken piccata, chicken cacciatore, chicken cordon bleu
куриные крылышки | P | chicken wing, buffalo wing, hot wing
курица пармиджана | P | chicken parmesan, chicken parmigiana, chicken parm
курица тикка масала | P | chicken tikka masala, tikka masala, butter chicken
курица в панировке | P | fried chicken, breaded chicken, chicken tender, chicken strip, chicken finger, popcorn chicken, chicken katsu, katsu, orange chicken, general tso chicken, sweet and sour chicken
наггетсы | P | nugget, chicken nugget
индейка | P | turkey, turkey breast
утка | P | duck, duck breast
говядина | P | beef, roast beef, pot roast, brisket, corned beef, barbacoa, carne asada
телятина | P | veal
дичь | P | game meat, venison, bison, elk
бефстроганов | P | beef stroganoff, stroganoff
пастрами | P | pastrami
булгоги | P | bulgogi, galbi, korean barbecue
тушёная говядина | P | beef stew, braised beef
стейк | P | steak, beef steak, ribeye, rib eye, sirloin, filet mignon, tenderloin, beef tenderloin
свинина | P | pork, pork chop, pulled pork, pork belly, pork rib, carnitas, al pastor, pork tenderloin, pork loin, pork shoulder, char siu, sweet and sour pork
рёбрышки | P | rib, spare rib
баранина | P | lamb, mutton, lamb chop
мясо | P | meat, sliced meat
мясной фарш | P | ground meat, minced meat, ground beef, minced beef, mince, ground pork, ground turkey, meat sauce, bolognese sauce
мясной рулет | P | meatloaf, meat loaf
котлета | P | cutlet, patty, meat patty, beef patty, burger patty, chicken cutlet, meat cutlet, veggie patty
рыбная котлета | P | fish cake, fish cutlet, salmon cake
крабовая котлета | P | crab cake
котлета из нута | PC | chickpea cutlet, chickpea patty
котлета из чечевицы | PC | lentil cutlet, lentil patty
котлета из фасоли | PC | bean cutlet, bean patty, black bean patty
фрикадельки | P | meatball
шашлык | P | shashlik, kebab, skewer, meat skewer, shish kebab, chicken skewer
фахитас | PV | fajita, fajita mix
шницель | P | schnitzel
гуляш | P | goulash
ветчина | P | ham, prosciutto, jamon, spam
колбаса | P | sausage, salami, pepperoni, bologna, chorizo, kielbasa, bratwurst, breakfast sausage, sausage link, link sausage
мясная нарезка | P | deli meat, cold cut, lunch meat, luncheon meat, sandwich meat, charcuterie
вяленое мясо | P | jerky, beef jerky, meat stick
сосиски | P | frankfurter, wiener, hot dog sausage
бекон | P | bacon
печень | P | liver, chicken liver, beef liver
паштет | P | pate, liver pate

# Fish
лосось | PF | salmon, smoked salmon, salmon fillet, salmon steak, lox
форель | PF | trout
скумбрия | PF | mackerel
сельдь | PF | herring
сардины | PF | sardine
анчоусы | PF | anchovy
тунец | P | tuna, canned tuna
треска | P | cod
сибас | P | sea bass, seabass
дорадо | P | sea bream, dorado
рыба | P | fish, white fish, fried fish, fish fillet, tilapia, halibut, haddock, pollock, pike perch, catfish, mahi mahi, swordfish, snapper, red snapper, grouper, flounder, perch, whitefish
поке | P | poke, poke bowl, ahi poke
рыбные палочки | P | fish stick, fish finger
темпура | - | tempura | начинка
рыба с картофелем фри | P | fish and chips
икра | P | caviar, roe, salmon roe

# Seafood
креветки | P | shrimp, prawn, shrimp scampi, scampi, shrimp cocktail
креветки в панировке | P | fried shrimp, breaded shrimp, shrimp tempura
лобстер | P | lobster, lobster tail
раки | P | crawfish, crayfish
кальмар | P | squid, calamari
осьминог | P | octopus
мидии | P | mussel
моллюски | P | clam, cockle, shellfish
устрицы | P | oyster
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
болтунья | P | scrambled egg, scramble, egg scramble
яйцо пашот | P | poached egg
омлет | P | omelette, omelet, frittata, egg foo young
яичные маффины | P | egg bite, egg muffin, egg cup
яйца бенедикт | P | eggs benedict
яичный салат | P | egg salad
шакшука | PV | shakshuka
перепелиное яйцо | P | quail egg
яичный белок | P | egg white
желток | P | egg yolk

# Milk
творог | P | cottage cheese, curd, farmer cheese, tvorog, quark
сырники | P | syrniki, cottage cheese pancake, cheese pancake
творожная запеканка | P | cottage cheese casserole
рикотта | P | ricotta, ricotta cheese
йогурт | P | yogurt, yoghurt, greek yogurt, plain yogurt
йогурт с фруктами | PV | yogurt parfait, parfait, fruit parfait
кефир | P | kefir
молоко | - | milk
растительное молоко | - | almond milk, oat milk, soy milk, coconut milk, plant milk, rice milk, cashew milk
сметана | - | sour cream
сливки | - | cream, whipped cream, heavy cream, half and half, creamer, coffee creamer
сливочное масло | - | butter
маргарин | - | margarine, vegetable spread
топлёное масло | - | ghee
сгущёнка | - | condensed milk

# Cheese
сыр | P | cheese, hard cheese, cheddar, gouda, blue cheese, brie, camembert, goat cheese, halloumi, grated cheese, melted cheese, provolone, swiss, monterey jack, pepper jack, colby jack, colby, queso fresco, cotija, gruyere, havarti, manchego, asiago, cheese curd, string cheese
фета | P | feta, feta cheese
моцарелла | P | mozzarella, mozzarella cheese
пармезан | P | parmesan, parmesan cheese
буррата | P | burrata
панир | P | paneer
палак панир | PV | palak paneer, saag paneer
сливочный сыр | - | cream cheese
маскарпоне | - | mascarpone

# Beans
нут | PC | chickpea, garbanzo, garbanzo bean
чана масала | PC | chana masala, chole
фасоль | PC | bean, kidney bean, black bean, white bean, red bean, baked bean, pinto bean, refried bean, black eyed pea, cowpea
паста из фасоли | PC | bean dip, black bean dip
чечевица | PC | lentil, red lentil, green lentil
дал | PC | dal, dahl, daal
горох | PC | split pea, yellow pea, pea puree
зелёный горошек | CV | pea, green pea
стручковый горошек | V | snap pea, sugar snap pea, snow pea, pea pod
эдамаме | PC | edamame, soybean, soy bean
тофу | P | tofu
соевое мясо | P | soy meat, soy mince, soy protein, soya chunk, plant based meat, vegan meat, vegetarian meat, meat substitute, seitan
темпе | P | tempeh
тофу-скрэмбл | P | tofu scramble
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
гранола | C | granola, granola cereal
отруби | C | bran, wheat bran, oat bran
каша | c? | porridge, hot cereal | вид крупы
крупа | c? | grain, cooked grain, groat, mixed grain, cereal grain | вид крупы
хлопья | c? | cereal, breakfast cereal | вид хлопьев
овсяные колечки | C | oat cereal, cheerio
цельнозерновые хлопья | C | whole grain cereal, whole wheat cereal, shredded wheat, bran flake, wheat flake, raisin bran, bran cereal
сладкие хлопья | - | sweet cereal, frosted flake, fruit loop, froot loop, lucky charm, cocoa puff, rice cereal, rice krispie, puffed rice, corn cereal
кукурузные хлопья | - | corn flake, cornflake
манная каша | - | semolina, semolina porridge, cream of wheat, farina
рисовая каша | - | rice porridge, congee
полента | - | polenta, cornmeal, grit
кускус | - | couscous
рис | - | rice, white rice, steamed rice, fried rice, sushi rice
бурый рис | c | brown rice, whole grain rice
дикий рис | c | wild rice, black rice, red rice
плов | - | pilaf, plov, rice pilaf
бирьяни | - | biryani
джамбалайя | P | jambalaya
бибимбап | PV | bibimbap
боул | - | rice bowl, burrito bowl, grain bowl, buddha bowl, taco bowl | состав боула
асаи-боул | V | acai bowl, acai
ризотто | - | risotto
паэлья | - | paella

# Bread and dough
хлеб | c? | bread, toast, loaf, sourdough, sourdough bread | вид хлеба
цельнозерновой хлеб | c | whole grain bread, wholegrain bread, whole wheat bread, wholewheat bread, wholemeal bread, multigrain bread, grain bread, whole grain toast, whole wheat toast, wholegrain toast, whole wheat english muffin, whole wheat bagel, whole wheat roll, whole wheat bun, whole grain roll
зерновой хлеб | c | seeded bread, seed bread, seeded toast
ржаной хлеб | c | rye bread, rye toast, pumpernickel, borodinsky bread
тёмный хлеб | c? | dark bread, brown bread, black bread | вид хлеба
белый хлеб | - | white bread, white toast, italian bread, french bread, challah, milk bread, potato bread
багет | - | baguette
чиабатта | - | ciabatta
фокачча | - | focaccia
чесночный хлеб | - | garlic bread, garlic toast, garlic knot, texas toast
банановый хлеб | - | banana bread
сладкий хлеб | - | sweet bread, pumpkin bread, zucchini bread, cinnamon bread, raisin bread
кукурузный хлеб | - | cornbread, corn bread
хлебцы | c? | crispbread, crisp bread, rice cake | вид хлебцев
гренки | - | crouton
сухари | - | breadcrumb, bread crumb, rusk
булочка | - | bun, bread roll, roll, brioche, burger bun, hamburger bun, sesame bun, sesame seed bun, dinner roll, onion roll, onion bun, cheese roll
английский маффин | - | english muffin
бискит | - | biscuit, buttermilk biscuit
скон | - | scone
булочка с корицей | - | cinnamon roll, cinnamon bun, sticky bun
хлебные палочки | - | breadstick, bread stick, grissini
хлебная начинка | - | stuffing, bread stuffing
бейгл | - | bagel
лаваш | - | lavash, flatbread, flat bread
пита | - | pita, pita bread
наан | - | naan, naan bread
чапати | c | chapati, chapatti, roti
паратха | - | paratha
доса | - | dosa
тортилья | - | tortilla, tortilla shell, taco shell, tostada shell
ролл в тортилье | - | wrap, tortilla wrap | начинка
роллы в листьях салата | V | lettuce wrap | начинка
цельнозерновая тортилья | c | whole wheat tortilla, whole grain tortilla
макароны | - | pasta, macaroni, penne, fusilli, farfalle, rigatoni, tagliatelle, fettuccine, linguine, rotini, ziti, orzo, cavatappi, pappardelle, orecchiette, pasta shell, angel hair
спагетти | - | spaghetti
спагетти болоньезе | PV | spaghetti bolognese, pasta bolognese, bolognese
паста альфредо | - | fettuccine alfredo, alfredo, pasta alfredo
запечённая паста | P | baked ziti, baked pasta, stuffed shell, manicotti, cannelloni
цельнозерновые макароны | c | whole wheat pasta, whole grain pasta, wholegrain pasta, whole wheat spaghetti, whole grain spaghetti
лапша | - | noodle, ramen noodle, udon, egg noodle, rice noodle, glass noodle, udon noodle, vermicelli, rice vermicelli
жареная лапша | - | chow mein, lo mein, yakisoba, stir fried noodle | состав вока
пад-тай | P | pad thai
чапче | V | japchae
гречневая лапша | c | soba, buckwheat noodle, soba noodle
макароны с сыром | P | macaroni and cheese, mac and cheese, mac n cheese
лазанья | P | lasagna, lasagne
пельмени | - | dumpling, pelmeni, wonton, momo | начинка
гёдза | - | gyoza, potsticker | начинка
хинкали | - | khinkali | начинка
манты | - | manti | начинка
вареники | - | vareniki, varenyky, pierogi | начинка
равиоли | - | ravioli, tortellini | начинка
бао | - | bao, bao bun, baozi | начинка
бао со свининой | P | pork bun
ньокки | - | gnocchi
блины | - | blini, crepe, thin pancake
оладьи | - | pancake, fritter
вафли | - | waffle
пицца | P | pizza, pizza crust, margherita pizza, pepperoni pizza, pizza roll, pizza bagel, bagel bite
кальцоне | P | calzone, stromboli, hot pocket
хачапури | P | khachapuri
пирог | - | pie, savory pie | начинка
пирог с курицей | P | pot pie, chicken pot pie
пастуший пирог | P | shepherd's pie, cottage pie
пирожок | - | pirozhok, pirozhki, hand pie, turnover | начинка
киш | P | quiche
спанакопита | PV | spanakopita
чебурек | - | cheburek | начинка
самса | - | samsa, samosa | начинка
спринг-роллы | - | spring roll, egg roll, summer roll | начинка
бургер | P | burger, hamburger, cheeseburger, chicken burger, veggie burger, slider
хот-дог | P | hot dog, chili dog, corn dog
сэндвич | - | sandwich, panini, club sandwich, sub sandwich, sub, hoagie | начинка
сэндвич с яйцом | P | breakfast sandwich, egg mcmuffin
сэндвич с беконом | PV | blt, blt sandwich
сэндвич с говядиной и сыром | P | cheesesteak, philly cheesesteak, philly cheese steak, french dip
сэндвич «Рубен» | PV | reuben, reuben sandwich
слоппи джо | P | sloppy joe
горячий сэндвич с сыром | P | grilled cheese, grilled cheese sandwich, toastie
сэндвич с тунцом | P | tuna sandwich, tuna melt, tuna salad sandwich
сэндвич с арахисовой пастой | PF | peanut butter sandwich, peanut butter and jelly sandwich, peanut butter and jelly, pbj
бан-ми | PV | banh mi
бутерброд | - | open sandwich, open faced sandwich | начинка
шаурма | P | shawarma, doner, doner kebab, gyro
буррито | - | burrito, chimichanga | начинка
буррито с яйцом | P | breakfast burrito, breakfast taco
энчилада | P | enchilada
такитос | P | taquito, flauta
тамале | - | tamale | начинка
тостада | - | tostada | начинка
тако | - | taco | начинка
кесадилья | P | quesadilla
тост с авокадо | FV | avocado toast
французский тост | - | french toast

# Potatoes
картофель | - | potato, boiled potato, baked potato, roasted potato, potato wedge, new potato
картофельное пюре | - | mashed potato, potato puree
картофель фри | - | fry, french fry, potato fry
жареный картофель | - | home fry, potato hash, hash, breakfast hash, breakfast potato, fried potato
драники | - | potato pancake, latke
хашбраун | - | hash brown, hashbrown
картофельные крокеты | - | tater tot, potato croquette
картофельный салат | - | potato salad
чипсы | - | chip, potato chip, crisp, potato crisp
начос с сыром | P | nacho, loaded nacho
чипсы начос | - | tortilla chip, corn chip, dorito
кукурузные палочки | - | cheese puff, cheeto, cheese curl, corn puff, veggie straw
батат | - | sweet potato, yam, sweet potato fry
плантан | - | plantain, fried plantain, plantain chip, tostone
кассава | - | cassava, yuca, yucca
таро | - | taro

# Soups and stews
суп | - | soup, cream soup, broth soup, potato soup, chowder, bisque | состав супа
суп с яйцом | P | egg drop soup
суп с вонтонами | P | wonton soup
кисло-острый суп | - | hot and sour soup | состав супа
суп с брокколи и сыром | PV | broccoli cheddar soup, broccoli cheese soup
луковый суп | V | onion soup, french onion soup
гамбо | P | gumbo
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
карри | - | curry, korma, vindaloo | состав карри
чили кон карне | PC | chili con carne, chilli con carne, bean chili, beef chili, turkey chili, chicken chili, vegetarian chili, vegan chili, chili bean, chili, chilli, chili bowl
запеканка | - | casserole, gratin | состав запеканки
вок | - | stir fry, wok | состав вока
голубцы | V | cabbage roll, stuffed cabbage
долма | - | dolma, dolmade, stuffed grape leaf | начинка
мусака | PV | moussaka
фаршированный перец | V | stuffed pepper

# Salads
салат | V | salad, green salad, mixed salad, vegetable salad, garden salad, side salad
греческий салат | V | greek salad
салат «Цезарь» | V | caesar salad
«Цезарь» с курицей | PV | chicken caesar salad, chicken caesar
салат «Кобб» | PV | cobb salad, chef salad
тако-салат | PV | taco salad
салат с макаронами | - | pasta salad, macaroni salad | состав салата
табуле | CV | tabbouleh, tabouli
салат с тунцом | PV | tuna salad
салат с курицей | PV | chicken salad
салат из капусты | V | coleslaw, cabbage salad, slaw, coleslaw mix
капрезе | PV | caprese, caprese salad
винегрет | V | vinegret, beet salad
оливье | - | olivier, olivier salad, russian salad | состав салата
селёдка под шубой | PV | herring under fur coat, shuba
салат из водорослей | V | seaweed salad, chuka
фруктовый салат | V | fruit salad

# Vegetables
помидоры | V | tomato, sliced tomato, plum tomato, roasted tomato
помидоры черри | V | cherry tomato, grape tomato
вяленые помидоры | V | sun dried tomato, dried tomato
огурцы | V | cucumber
солёные огурцы | V | pickle, pickled cucumber, gherkin, dill pickle, pickle chip, pickle spear
морковь | V | carrot, baby carrot
капуста | V | cabbage, white cabbage, green cabbage
краснокочанная капуста | V | red cabbage, purple cabbage
пекинская капуста | V | napa cabbage, chinese cabbage
пак-чой | V | bok choy, pak choi
квашеная капуста | V | sauerkraut
кимчи | V | kimchi
брокколи | V | broccoli, broccolini
цветная капуста | V | cauliflower, cauliflower rice, cauliflower mash
брюссельская капуста | V | brussels sprout, brussel sprout
кольраби | V | kohlrabi
кейл | V | kale, kale chip
кабачок | V | zucchini, courgette, summer squash, zucchini noodle, zoodle
баклажан | V | eggplant, aubergine
баклажаны пармиджана | PV | eggplant parmesan, eggplant parmigiana
баба гануш | V | baba ganoush, baba ghanoush
тыква | V | pumpkin, squash, butternut squash
сладкий перец | V | bell pepper, sweet pepper, red pepper, yellow pepper, green pepper, orange pepper, capsicum
перец | V | pepper, roasted pepper
острый перец | V | chili pepper, chilli pepper, jalapeno, hot pepper, red chili, chile, green chili, chile pepper, serrano, habanero
маринованный перец | V | pickled pepper, pepperoncini, pickled jalapeno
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
пастернак | V | parsnip
брюква | V | rutabaga
хикама | V | jicama
горькая дыня | V | bitter melon, bitter gourd
томатильо | V | tomatillo
водяной орех | V | water chestnut
побеги бамбука | V | bamboo shoot
шпинат | V | spinach
дип со шпинатом | V | spinach dip, spinach artichoke dip
руккола | V | arugula, rocket
листья салата | V | lettuce, salad leaf, leafy green, salad green, mixed green, romaine, iceberg lettuce, spring mix, salad mix, endive, radicchio, watercress, baby green
листовая капуста | V | collard green, collard, mustard green, turnip green, beet green
мангольд | V | swiss chard, chard, rainbow chard
микрозелень | V | microgreen
сельдерей | V | celery
спаржа | V | asparagus
артишоки | V | artichoke
фенхель | V | fennel
бамия | V | okra
кукуруза | V | corn, sweet corn, sweetcorn, corn on the cob, corn kernel, baby corn, elote
грибы | V | mushroom, wild mushroom, shiitake, portobello, portabella, cremini, baby bella, chanterelle, enoki
шампиньоны | V | champignon, button mushroom
ростки | V | sprout, bean sprout, soybean sprout
морская капуста | V | seaweed, wakame
овощи | V | vegetable, mixed vegetable, vegetable mix, veggie, steamed vegetable, stir fried vegetable, succotash, vegetable medley, crudite, vegetable skewer, veggie skewer, vegetable kabob
авокадо | FV | avocado
гуакамоле | FV | guacamole
оливки | F | olive, black olive, green olive, kalamata olive
сальса | V | salsa, pico de gallo, salsa verde
томатный соус | V | tomato sauce, marinara, marinara sauce, tomato puree, tomato paste, pasta sauce, spaghetti sauce, pizza sauce, red sauce

# Fruit and berries
яблоко | V | apple, green apple, red apple
груша | V | pear
банан | V | banana
апельсин | V | orange, orange slice
мандарин | V | mandarin, tangerine, clementine, mandarin orange, satsuma, cutie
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
карамбола | V | starfruit, star fruit
гуава | V | guava
джекфрут | V | jackfruit
помело | V | pomelo
личи | V | lychee
фрукты | V | fruit, mixed fruit, fruit cup, fruit cocktail, fruit bowl, fruit platter, fruit skewer, fruit kabob
яблочное пюре | V | applesauce, apple sauce
сухофрукты | V | dried fruit
курага | V | dried apricot
изюм | V | raisin
финики | V | date
чернослив | V | prune
вяленая клюква | V | dried cranberry, craisin
лимон | - | lemon
лайм | - | lime
кокос | - | coconut, coconut flake, shredded coconut

# Nuts, seeds and oils
орехи | PF | nut, mixed nut, macadamia
смесь орехов с изюмом | PF | trail mix
миндаль | PF | almond
грецкие орехи | PF | walnut
кешью | PF | cashew
фундук | PF | hazelnut
фисташки | PF | pistachio
арахис | PF | peanut
пекан | PF | pecan
кедровые орехи | PF | pine nut
арахисовая паста | PF | peanut butter
ореховая паста | PF | nut butter, almond butter, cashew butter, sunflower butter
семечки | PF | seed, sunflower seed, mixed seed
тыквенные семечки | PF | pumpkin seed, pepita
семена чиа | F | chia, chia seed
чиа-пудинг | F | chia pudding
семена льна | F | flaxseed, flax seed, linseed, flax
кунжут | F | sesame, sesame seed
мак | - | poppy seed
тахини | F | tahini
оливковое масло | f | olive oil
подсолнечное масло | f | sunflower oil
растительное масло | f | vegetable oil, canola oil, rapeseed oil, plant oil, sesame oil, peanut oil, avocado oil, corn oil
масло | f? | oil, cooking oil | вид масла
заправка | f? | dressing, salad dressing | состав заправки
заправка с маслом | f | vinaigrette, italian dressing, balsamic vinaigrette, balsamic dressing, greek dressing
соус ранч | f | ranch, ranch dressing, ranch dip
соус «Цезарь» | f | caesar dressing
соус «Тысяча островов» | f | thousand island, thousand island dressing
заправка с голубым сыром | f | blue cheese dressing, blue cheese dip
тартар | f | tartar sauce
чимичурри | f | chimichurri
арахисовый соус | PF | peanut sauce, satay sauce
соус | f? | sauce, dip, dipping sauce, creamy sauce | состав соуса
майонез | f | mayonnaise, mayo, aioli
песто | f | pesto, pesto sauce

# Sauces and spreads without a direction
соевый соус | - | soy sauce
кетчуп | - | ketchup
горчица | - | mustard
терияки | - | teriyaki, teriyaki sauce
сливочный соус | - | cream sauce, white sauce, bechamel, alfredo sauce
сырный соус | - | cheese sauce, queso, queso dip, nacho cheese, cheese dip
йогуртовый соус | - | yogurt sauce, yoghurt sauce, tzatziki, yogurt dip, raita
сметанный соус | - | sour cream sauce, onion dip, french onion dip
острый соус | - | hot sauce, chili sauce, sriracha, sweet chili sauce, buffalo sauce, wing sauce, enchilada sauce, tabasco
коктейльный соус | - | cocktail sauce
шоколадный соус | - | chocolate sauce, chocolate syrup, fudge sauce, hot fudge
карамель | - | caramel, caramel sauce, butterscotch, dulce de leche
рыбный соус | - | fish sauce
устричный соус | - | oyster sauce, hoisin sauce, hoisin
голландский соус | - | hollandaise, hollandaise sauce
клюквенный соус | - | cranberry sauce
чатни | - | chutney
релиш | - | relish, sweet relish, pickle relish
кисло-сладкий соус | - | sweet and sour sauce, sweet sour sauce
барбекю | - | barbecue sauce, bbq sauce
подлива | - | gravy
хрен | - | horseradish
васаби | - | wasabi
маринованный имбирь | - | ginger, pickled ginger
мёд | - | honey
варенье | - | jam, marmalade, fruit jam, jelly, grape jelly, fruit preserve, preserve, fruit spread
сироп | - | syrup, maple syrup, agave, agave syrup
шоколадная паста | - | chocolate spread, nutella, hazelnut spread

# Greens and seasoning that are seen but only touch a dish
зелень | - | herb, green, fresh herb, garnish, thyme, oregano, sage, tarragon, bay leaf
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
сладкий пирог | - | sweet pie, cherry pie, blueberry pie, peach pie, strawberry pie, pumpkin pie, pecan pie, sweet potato pie, key lime pie, lemon pie, lemon meringue pie, cream pie, chocolate pie, strawberry rhubarb pie, apple crumb pie
коблер | - | cobbler, fruit crisp, apple crisp, crumble
тарт | - | tart, fruit tart
пирожное | - | pastry, sweet pastry, eclair, danish, pop tart, baklava, cannoli, churro, beignet, cream puff
круассан | - | croissant
пончик | - | donut, doughnut, donut hole, doughnut hole
маффин | - | muffin
капкейк | - | cupcake
брауни | - | brownie, blondie
печенье | - | cookie, oreo, shortbread, macaron, macaroon, biscotti, gingersnap, wafer
пряник | - | gingerbread
шоколад | - | chocolate, chocolate chip, chocolate bar
конфеты | - | candy, sweet, bonbon, truffle, candy corn, candy bar, snicker, m&m, peanut butter cup, skittle, toffee, fudge, lollipop
мармелад | - | gummy, jelly bean, gummy bear
фруктовая пастила | - | fruit leather, fruit snack, fruit roll up, fruit strip
рисовый батончик | - | rice krispie treat, rice crispy treat
зефир | - | marshmallow, zefir
халва | - | halva
мороженое | - | ice cream, gelato, sorbet, ice cream sandwich, ice cream bar, ice cream cone, sundae, sherbet, soft serve, frozen yogurt
фруктовый лёд | - | popsicle, ice pop
глазурь | - | frosting, icing
пудинг | - | pudding, custard, panna cotta
крем-брюле | - | creme brulee
рисовый пудинг | - | rice pudding
тирамису | - | tiramisu
желе | - | jello, gelatin
протеиновый батончик | P | protein bar
злаковый батончик | C | granola bar, oat bar, muesli bar, clif bar
батончик | c? | snack bar, cereal bar, energy bar, breakfast bar | состав батончика
батончик с орехами | PF | nut bar, kind bar
крекеры | - | cracker, saltine, ritz, cheez it, goldfish, matzo
цельнозерновые крекеры | c | whole wheat cracker, whole grain cracker, wheat cracker, triscuit, wheat thin
снек-микс | - | snack mix, chex mix, party mix
крендель | - | pretzel
попкорн | c | popcorn, kettle corn, caramel corn, caramel popcorn

# Drinks
кофе | - | coffee, espresso, americano, black coffee, cold brew
капучино | - | cappuccino
латте | - | latte, flat white, milk coffee, coffee with milk, iced coffee, iced latte, frappuccino, mocha, macchiato
чай | - | tea, green tea, black tea, herbal tea, chai, iced tea
матча | - | matcha, matcha latte
какао | - | cocoa, hot chocolate
сок | - | juice, orange juice, apple juice, fruit juice
томатный сок | - | tomato juice, vegetable juice
смузи | v? | smoothie, green smoothie, smoothie bowl | состав смузи
компот | - | compote, kompot
морс | - | mors, berry drink
лимонад | - | lemonade
газировка | - | soda, cola, soft drink, root beer, coke, diet coke, pepsi, sprite, ginger ale
спортивный напиток | - | sports drink, gatorade
энергетик | - | energy drink
кокосовая вода | - | coconut water
комбуча | - | kombucha
сидр | - | cider, apple cider
крепкий алкоголь | - | liquor, whiskey, vodka, rum, tequila, bourbon
квас | - | kvass
молочный коктейль | - | milkshake, shake
протеиновый коктейль | P | protein shake, protein drink
пиво | - | beer
вино | - | wine, red wine, white wine
коктейль | - | cocktail, drink, margarita, mojito, martini, mimosa, sangria
"""

# What a model lists by mistake: things of the table and what no diary needs.
_NO_FOOD = """
water, sparkling water, ice, ice cube, salt, sugar, spice, seasoning, black pepper, pepper flake, powdered sugar,
cinnamon, vinegar, plate, bowl, cup, glass, mug, fork, knife, spoon, chopstick, napkin, tray, board, cutting board,
table, tablecloth, packaging, wrapper, bottle, jar, coffee bean, food, meal, dish, breakfast, lunch, dinner, snack,
sprinkle, topping, crumb, salt and pepper, chili flake, chili powder, paprika, garlic powder, sweetener, stevia, seltzer,
club soda, tonic water, paper towel, paper plate, foil, lid, container, toothpick, checkerboard, marker, platter, basket, skillet, pan, pot,
garlic salt, celery salt, onion powder, la croix
"""

# Words around a food that are not the food: "slice of lemon", "lettuce leaf".
_PARTS = {
    "slice", "piece", "leaf", "wedge", "segment", "half", "chunk", "cube", "strip", "floret", "stalk", "stick", "fillet",
    "ring", "portion", "serving", "side", "pile", "handful", "bowl", "cup", "glass", "plate", "garnish", "topping", "bit",
    "platter", "basket", "skillet",
}
# Dishes named after what is in them: "turkey sandwich", "black bean soup". A "carrot cake" is no carrot.
_FILLED = {
    "salad", "soup", "chowder", "bisque", "ramen", "pho", "stew", "curry", "chili", "casserole", "gratin", "fry", "hash", "bowl",
    "sandwich", "panini", "sub", "hoagie", "melt", "wrap", "roll", "burger", "patty", "toast", "pizza", "flatbread", "calzone",
    "burrito", "taco", "quesadilla", "enchilada", "taquito", "tostada", "tamale", "nacho", "bao", "dumpling", "wonton", "gyoza",
    "potsticker", "pierogi", "samosa", "tempura", "pasta", "spaghetti", "penne", "linguine", "fettuccine", "alfredo", "lasagna",
    "ravioli", "tortellini", "noodle", "mein", "rice", "risotto", "pilaf", "biryani", "omelette", "omelet", "frittata", "quiche",
    "scramble", "oatmeal", "porridge", "smoothie",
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
    "состав батончика": "what’s in the bar", "состав боула": "what’s in the bowl", "состав вока": "what’s in the stir-fry",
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
    "картофель фри": "fries", "драники": "potato pancakes", "чипсы": "chips", "вок": "stir-fry",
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


def _inside(words: list[str]) -> list[str]:
    """What a dish is named after, as far as it gives anything: "broccoli" and "cheddar" of "broccoli cheddar soup"."""
    names, end = [], len(words)
    while end:
        start = next((start for start in range(end) if " ".join(words[start:end]) in _KNOWN), end - 1)
        name = " ".join(words[start:end])
        if _KNOWN.get(name, NOTHING).directions:
            names.insert(0, name)
        end = start
    return names


def _look_up(text: str) -> tuple[Food | None, list[str]]:
    """The food behind one English name and the foods the name itself says are in it."""
    words, thing = _words(text), None
    if not words:
        return None if any(char.isalpha() for char in text) else NOTHING, []
    while words:
        for start in range(len(words)):
            food = _KNOWN.get(" ".join(words[start:]))
            if food is NOTHING and start and words[-1] in _PARTS:
                # A "chicken bowl" is chicken, a "small bowl" is nothing.
                thing = NOTHING
            elif food:
                return food, _inside(words[:start]) if words[-1] in _FILLED else []
        if words[-1] not in _PARTS:
            return thing, []
        words = words[:-1]
    return NOTHING, []


def find(text: str) -> Food | None:
    """The food behind one English name, `NOTHING` for a thing that is no food, None for an unknown one.

    English puts the main word last, so "roasted red pepper" is found as "red pepper"."""
    food, inside = _look_up(text)
    given = {direction for name in inside for direction in _KNOWN[name].directions}
    if food and food.question and given and (food.open == DIRECTIONS or given.issuperset(food.open)):
        # The name answers the question itself: a "turkey sandwich" is filled with turkey.
        return food._replace(question="", open=())
    return food


def _joined(text: str) -> list[str]:
    """The dishes in one entry: a model may write "rice and beans" where one food was asked for."""
    if _key(text) in _KNOWN:
        return [text]
    return [part.strip() for part in _JOINTS.split(text.lower()) if part.strip()]


def split(text: str) -> list[str]:
    """The foods in one entry, with those a dish is named after: "turkey" and "turkey sandwich"."""
    return [name for part in _joined(text) for name in (*_look_up(part)[1], part)]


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
    for part in _joined(text):
        words = _words(part)
        food = find(closer.get(part, part) if len(words) != 1 else closer.get(words[0], part))
        if food is None or food is NOTHING:
            return ""
        if food.name not in names:
            names.append(food.name)
    return listing(names) if 0 < len(names) <= 3 else ""
