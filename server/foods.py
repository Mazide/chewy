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
of its English names.
"""

from __future__ import annotations

import re
import unicodedata
from typing import NamedTuple

from .analyzer import DIRECTIONS


_LETTERS = dict(zip("PCFV", DIRECTIONS))

_TABLE = """
# Meat and poultry
курица | P | chicken, chicken breast, chicken thigh, chicken leg, chicken drumstick, poultry, chicken marsala, chicken piccata, chicken cacciatore, chicken cordon bleu, coq au vin, chicken paprikash, paprikash
куриные крылышки | P | chicken wings, buffalo wing, hot wing
курица пармиджана | P | chicken parmesan, chicken parmigiana, chicken parm
курица тикка масала | P | chicken tikka masala, tikka masala, butter chicken, chicken tikka
курица в панировке | P | fried chicken, breaded chicken, chicken tender, chicken strip, chicken finger, popcorn chicken, chicken katsu, katsu, orange chicken, general tso chicken, sweet and sour chicken
наггетсы | P | chicken nuggets, nugget
индейка | P | turkey, turkey breast
утка | P | duck, duck breast, duck confit
говядина | P | beef, roast beef, pot roast, brisket, corned beef, barbacoa, carne asada, tafelspitz, svickova
говядина по-бургундски | PV | beef bourguignon, boeuf bourguignon
мясные рулеты | P | rouladen, beef roulade
мясной тартар | P | steak tartare, beef tartare, tartare
карпаччо | P | carpaccio, beef carpaccio
телятина | P | veal, osso buco, vitello tonnato, saltimbocca
дичь | P | game meat, venison, bison, elk
бефстроганов | P | beef stroganoff, stroganoff
пастрами | P | pastrami
булгоги | P | bulgogi, galbi, korean barbecue
тушёная говядина | P | braised beef
говяжье рагу | PV | beef stew, stifado, stoofvlees
стейк | P | steak, beef steak, ribeye, rib eye, sirloin, filet mignon, tenderloin, beef tenderloin
стейк с картофелем фри | P | steak frites
свинина | P | pork, pork chop, pulled pork, pork belly, pork rib, carnitas, al pastor, pork tenderloin, pork loin, pork shoulder, char siu, sweet and sour pork
рёбрышки | P | ribs, spare rib
баранина | P | lamb, mutton, lamb chop
мясо | P | meat, sliced meat
мясной фарш | P | ground meat, minced meat, ground beef, minced beef, mince, ground pork, ground turkey
мясной соус | PV | meat sauce, bolognese sauce
мясной рулет | P | meatloaf, meat loaf
котлета | P | patty, cutlet, meat patty, beef patty, burger patty, chicken cutlet, meat cutlet, veggie patty
рыбная котлета | P | fish cake, fish cutlet, salmon cake
крабовая котлета | P | crab cake
котлета из нута | PC | chickpea patty, chickpea cutlet
котлета из чечевицы | PC | lentil patty, lentil cutlet
котлета из фасоли | PC | bean patty, bean cutlet, black bean patty
фрикадельки | P | meatballs
шашлык | P | kebab, shashlik, skewer, meat skewer, shish kebab, chicken skewer, souvlaki
чевапчичи | P | cevapi, cevapcici
фахитас | PV | fajitas, fajita mix
шницель | P | schnitzel, kotlet schabowy, schabowy
гуляш | P | goulash
ветчина | P | ham, prosciutto, jamon, spam, gammon, bresaola, speck
колбаса | P | sausage, salami, pepperoni, bologna, chorizo, kielbasa, bratwurst, breakfast sausage, sausage link, link sausage, banger, currywurst, leberkase
кровяная колбаса | P | black pudding, blood sausage
сосиски в тесте | P | toad in the hole, pigs in a blanket, sausage roll
хаггис | P | haggis
холодец | P | holodets, kholodets, aspic, meat jelly
мясная нарезка | P | deli meat, cold cut, lunch meat, luncheon meat, sandwich meat, charcuterie, antipasto
вяленое мясо | P | jerky, beef jerky, meat stick
сосиски | P | frankfurters, wiener, hot dog sausage
бекон | P | bacon
печень | P | liver, chicken liver, beef liver, foie gras
паштет | P | pâté, liver pate

# Fish
лосось | PF | salmon, smoked salmon, salmon fillet, salmon steak, lox, gravlax, gravadlax
форель | PF | trout
скумбрия | PF | mackerel
сельдь | PF | herring
сардины | PF | sardines
анчоусы | PF | anchovies, boquerones
тунец | P | tuna, canned tuna
треска | P | cod, bacalhau, bacalao, salt cod
сибас | P | sea bass, seabass
дорадо | P | sea bream, dorado
рыба | P | fish, white fish, fried fish, fish fillet, tilapia, halibut, haddock, pollock, pike perch, catfish, mahi mahi, swordfish, snapper, red snapper, grouper, flounder, perch, whitefish
поке | P | poke, poke bowl, ahi poke
рыбные палочки | P | fish sticks, fish finger
темпура | - | tempura | начинка
рыба с картофелем фри | P | fish and chips
икра | P | caviar, roe, salmon roe, taramasalata

# Seafood
креветки | P | shrimp, prawn, shrimp scampi, scampi, shrimp cocktail, gambas, prawn cocktail
креветки в панировке | P | fried shrimp, breaded shrimp, shrimp tempura
лобстер | P | lobster, lobster tail
раки | P | crawfish, crayfish
кальмар | P | squid, calamari
осьминог | P | octopus, pulpo
мидии | P | mussels
мидии с картофелем фри | P | moules frites
моллюски | P | clams, cockle, shellfish
устрицы | P | oysters
гребешки | P | scallops
краб | P | crab, crab meat
крабовые палочки | P | crab sticks, surimi, imitation crab
морепродукты | P | seafood
улитки | P | escargot, snail
сашими | P | sashimi
суши | - | sushi, nigiri | начинка
роллы | - | sushi rolls, maki, maki roll, california roll, salmon roll, tuna roll, cucumber roll | начинка

# Eggs
яйцо | P | egg
варёное яйцо | P | boiled egg, hard boiled egg, soft boiled egg
яичница | P | fried egg, sunny side up egg
болтунья | P | scrambled eggs, scramble, egg scramble
яйцо пашот | P | poached egg
омлет | P | omelet, omelette, egg foo young
фриттата | PV | frittata
испанская тортилья | P | Spanish omelette, spanish omelet, tortilla espanola, spanish tortilla
яичные маффины | P | egg bites, egg muffin, egg cup
яйца бенедикт | P | eggs Benedict
уэвос ранчерос | PV | huevos rancheros
яичный салат | P | egg salad
шакшука | PV | shakshuka
перепелиное яйцо | P | quail egg
яичный белок | P | egg white
желток | P | egg yolk

# Milk
творог | P | cottage cheese, curd, farmer cheese, tvorog, quark
сырники | P | cottage cheese pancakes, syrniki, cheese pancake
творожная запеканка | P | cottage cheese casserole
рикотта | P | ricotta, ricotta cheese
йогурт | P | yogurt, yoghurt, greek yogurt, plain yogurt, skyr
йогурт с фруктами | PV | yogurt parfait, parfait, fruit parfait
кефир | P | kefir
молоко | - | milk
растительное молоко | - | plant milk, almond milk, oat milk, soy milk, coconut milk, rice milk, cashew milk
сметана | - | sour cream
сливки | - | cream, whipped cream, heavy cream, half and half, creamer, coffee creamer
сливочное масло | - | butter
маргарин | - | margarine, vegetable spread
топлёное масло | - | ghee
сгущёнка | - | condensed milk

# Cheese
сыр | P | cheese, hard cheese, cheddar, gouda, blue cheese, brie, camembert, goat cheese, halloumi, grated cheese, melted cheese, provolone, swiss, monterey jack, pepper jack, colby jack, colby, queso fresco, cotija, gruyere, havarti, manchego, asiago, cheese curd, string cheese, roquefort, comte, raclette, gorgonzola, pecorino, emmental, edam
фондю | P | fondue, cheese fondue
фета | P | feta, feta cheese
моцарелла | P | mozzarella, mozzarella cheese, mozz
пармезан | P | parmesan, parmesan cheese, parm
буррата | P | burrata
панир | P | paneer
палак панир | PV | palak paneer, saag paneer
сливочный сыр | - | cream cheese
маскарпоне | - | mascarpone

# Beans
нут | PC | chickpeas, garbanzo, garbanzo bean
чана масала | PC | chana masala, chole
фасоль | PC | beans, kidney bean, black bean, white bean, red bean, baked bean, pinto bean, refried bean, black eyed pea, cowpea, lobio
кассуле | PC | cassoulet
паста из фасоли | PC | bean dip, black bean dip
чечевица | PC | lentils, red lentil, green lentil
дал | PC | dal, dahl, daal
горох | PC | split peas, yellow pea, pea puree
зелёный горошек | CV | green peas, pea
стручковый горошек | V | snap peas, sugar snap pea, snow pea, pea pod
эдамаме | PC | edamame, soybean, soy bean
тофу | P | tofu
соевое мясо | P | plant-based meat, soy meat, soy mince, soy protein, soya chunk, vegan meat, vegetarian meat, meat substitute, seitan
темпе | P | tempeh
тофу-скрэмбл | P | tofu scramble
хумус | PC | hummus
фалафель | PC | falafel
стручковая фасоль | V | green beans, string bean, french bean

# Grains
овсянка | C | oatmeal, oat, oat porridge, rolled oat, overnight oat, oat flake
гречка | C | buckwheat, buckwheat porridge, buckwheat groat, kasha
булгур | C | bulgur, bulgur wheat
киноа | C | quinoa
перловка | C | barley, pearl barley
полба | C | farro, spelt
пшено | C | millet, millet porridge
мюсли | C | muesli, birchermuesli, bircher muesli
гранола | C | granola, granola cereal
отруби | C | bran, wheat bran, oat bran
каша | c? | porridge, hot cereal | вид крупы
цельнозерновая каша | c | whole grain porridge, whole wheat porridge, multigrain porridge
крупа | c? | grains, cooked grain, groat, mixed grain, cereal grain | вид крупы
хлопья | c? | cereal, breakfast cereal | вид хлопьев
овсяные колечки | C | oat cereal, cheerio
цельнозерновые хлопья | C | whole grain cereal, whole wheat cereal, shredded wheat, bran flake, wheat flake, raisin bran, bran cereal, multigrain cereal
сладкие хлопья | - | sweet cereal, frosted flake, fruit loop, froot loop, lucky charm, cocoa puff, rice cereal, rice krispie, puffed rice, corn cereal
кукурузные хлопья | - | corn flakes, cornflake
манная каша | - | semolina porridge, semolina, cream of wheat, farina
рисовая каша | - | rice porridge, congee
полента | - | polenta, cornmeal, mamaliga
кукурузная каша | - | grits, cornmeal porridge, corn porridge
кускус | - | couscous
рис | - | rice, white rice, steamed rice, fried rice, sushi rice
бурый рис | c | brown rice, whole grain rice
дикий рис | c | wild rice, black rice, red rice
плов | - | pilaf, plov, rice pilaf
кеджери | P | kedgeree
бирьяни | V | biryani
джамбалайя | P | jambalaya
бибимбап | PV | bibimbap
боул | - | rice bowl, burrito bowl, grain bowl, buddha bowl, taco bowl | состав боула
асаи-боул | V | açaí bowl, acai
ризотто | - | risotto
аранчини | - | arancini | начинка
паэлья | P | paella
рис с курицей | P | arroz con pollo

# Bread and dough
хлеб | c? | bread, toast, loaf, sourdough, sourdough bread | вид хлеба
цельнозерновой хлеб | c | whole grain bread, wholegrain bread, whole wheat bread, wholewheat bread, wholemeal bread, multigrain bread, grain bread, whole grain toast, whole wheat toast, wholegrain toast, whole wheat english muffin, whole wheat bagel, whole wheat roll, whole wheat bun, whole grain roll, whole wheat, whole grain, multigrain
зерновой хлеб | c | seeded bread, seed bread, seeded toast
ржаной хлеб | c | rye bread, rye toast, pumpernickel, borodinsky bread, borodino bread, black bread, rye
тёмный хлеб | c? | brown bread, dark bread | вид хлеба
белый хлеб | - | white bread, white toast, italian bread, french bread, challah, milk bread, potato bread
багет | - | baguette
чиабатта | - | ciabatta
фокачча | - | focaccia
чесночный хлеб | - | garlic bread, garlic toast, garlic knot, texas toast
банановый хлеб | - | banana bread
сладкий хлеб | - | sweet bread, pumpkin bread, zucchini bread, cinnamon bread, raisin bread, panettone, stollen
кукурузный хлеб | - | cornbread, corn bread
хлебцы | c? | crispbread, crisp bread, knackebrod | вид хлебцев
ржаные хлебцы | c | rye crispbread, rye crisp bread, rye cracker, wasa, ryvita
цельнозерновые хлебцы | c | whole grain crispbread, whole wheat crispbread, multigrain crispbread, seeded crispbread
рисовые хлебцы | - | rice cakes, rice cracker, puffed rice cake
овсяные лепёшки | C | oatcake
гренки | - | croutons
сухари | - | breadcrumbs, bread crumb, rusk
булочка | - | bun, bread roll, roll, brioche, burger bun, hamburger bun, sesame bun, sesame seed bun, dinner roll, onion roll, onion bun, cheese roll
английский маффин | - | English muffin
крампет | - | crumpet
бискит | - | biscuit, buttermilk biscuit
скон | - | scone
булочка с корицей | - | cinnamon roll, cinnamon bun, sticky bun
хлебные палочки | - | breadsticks, bread stick, grissini
хлебная начинка | - | stuffing, bread stuffing
бейгл | - | bagel
лаваш | - | flatbread, lavash, flat bread
пита | - | pita, pita bread
наан | - | naan, naan bread
чапати | c | chapati, chapatti, roti
паратха | - | paratha
доса | - | dosa
тортилья | - | tortilla, tortilla shell, taco shell, tostada shell
ролл в тортилье | - | wrap, tortilla wrap | начинка
роллы в листьях салата | V | lettuce wrap | начинка
цельнозерновая тортилья | c | whole wheat tortilla, whole grain tortilla
макароны | - | pasta, macaroni, penne, fusilli, farfalle, rigatoni, tagliatelle, fettuccine, linguine, rotini, ziti, orzo, cavatappi, pappardelle, orecchiette, pasta shell, angel hair, aglio e olio
спагетти | - | spaghetti
спагетти болоньезе | PV | spaghetti Bolognese, pasta bolognese, bolognese
спагетти с фрикадельками | PV | spaghetti and meatballs, spaghetti with meatballs
паста с томатным соусом | V | pasta marinara, spaghetti marinara, pasta pomodoro, penne alla vodka, amatriciana, puttanesca, pasta amatriciana, pasta puttanesca
паста с овощами | V | pasta primavera, vegetable pasta
паста альфредо | - | fettuccine Alfredo, alfredo, pasta alfredo
карбонара | P | carbonara, spaghetti carbonara, pasta carbonara
паста с сыром | P | cacio e pepe
запечённая паста | P | baked pasta, baked ziti, stuffed shell, manicotti, cannelloni
цельнозерновые макароны | c | whole wheat pasta, whole grain pasta, wholegrain pasta, whole wheat spaghetti, whole grain spaghetti
лапша | - | noodles, ramen noodle, udon, egg noodle, rice noodle, glass noodle, udon noodle, vermicelli, rice vermicelli, spaetzle
лагман | PV | lagman
жареная лапша | - | stir-fried noodles, chow mein, lo mein, yakisoba, pad see ew, drunken noodle | состав вока
пад-тай | PFV | pad Thai
чапче | V | japchae
гречневая лапша | c | soba noodles, soba, buckwheat noodle
макароны с сыром | P | macaroni and cheese, mac and cheese, mac n cheese
лазанья | PV | lasagna, lasagne, pastitsio
пельмени | - | dumplings, pelmeni, wonton, momo | начинка
гёдза | - | gyoza, potsticker | начинка
хинкали | - | khinkali | начинка
манты | - | manti | начинка
вареники | - | pierogi, vareniki, varenyky | начинка
равиоли | P | ravioli, tortellini | начинка
бао | - | bao, bao bun, baozi | начинка
бао со свининой | P | pork bun
ньокки | - | gnocchi
блины | - | crepes, blini, thin pancake, galette
оладьи | - | pancakes, fritter, flapjack
вафли | - | waffles
пицца | P | pizza, pizza crust, margherita pizza, pepperoni pizza, pizza roll, pizza bagel, bagel bite
брускетта | V | bruschetta, pan con tomate
кальцоне | P | calzone, stromboli, hot pocket
хачапури | P | khachapuri, banitsa, cheese pie, langos
пирог | - | pie, savory pie | начинка
мясной пирог | P | pot pie, chicken pot pie, meat pie, steak pie, chicken pie, pork pie, cornish pasty, pasty
рыбный пирог | P | fish pie
пастуший пирог | P | shepherd's pie, cottage pie
пирожок | - | hand pie, pirozhok, pirozhki, turnover, empanada | начинка
киш | P | quiche, quiche lorraine
фламмкухен | P | flammkuchen, tarte flambee
спанакопита | PV | spanakopita
чебурек | - | cheburek | начинка
бурек | - | burek, borek | начинка
самса | - | samosa, samsa | начинка
спринг-роллы | - | spring rolls, egg roll, summer roll | начинка
бургер | P | burger, hamburger, cheeseburger, chicken burger, veggie burger, slider
хот-дог | P | hot dog, chili dog, corn dog
сэндвич | - | sandwich, panini, club sandwich, sub sandwich, sub, hoagie, butty, sarnie | начинка
сэндвич с яйцом | P | breakfast sandwich, egg mcmuffin
сэндвич с беконом | PV | BLT, blt sandwich
сэндвич с говядиной и сыром | P | cheesesteak, philly cheesesteak, philly cheese steak, french dip
сэндвич «Рубен» | PV | Reuben sandwich, reuben
слоппи джо | P | sloppy joe
горячий сэндвич с сыром | P | grilled cheese sandwich, grilled cheese, toastie, welsh rarebit, croque monsieur, croque madame
сэндвич с тунцом | P | tuna sandwich, tuna melt, tuna salad sandwich
сэндвич с арахисовой пастой | PF | peanut butter sandwich, peanut butter and jelly sandwich, peanut butter and jelly, pbj
бан-ми | PV | banh mi
бутерброд | - | open-faced sandwich, open sandwich, smorrebrod | начинка
шаурма | P | shawarma, doner, doner kebab, gyro
буррито | P | burrito, chimichanga | начинка
буррито с яйцом | P | breakfast burrito, breakfast taco
энчилада | PV | enchiladas
такитос | P | taquitos, flauta
тамале | - | tamales | начинка
тостада | - | tostada | начинка
тако | P | tacos | начинка
кесадилья | P | quesadilla
тост с авокадо | FV | avocado toast
французский тост | - | French toast

# Potatoes
картофель | - | potatoes, boiled potato, baked potato, roasted potato, potato wedge, new potato, patatas bravas
картофельное пюре | - | mashed potatoes, potato puree, mash
пюре с овощами | V | stamppot, colcannon, bubble and squeak
картофельная запеканка | - | potato gratin, gratin dauphinois, scalloped potato, tartiflette
картофель фри | - | french fries, fry, potato fry, frites
жареный картофель | - | home fries, potato hash, hash, breakfast hash, breakfast potato, fried potato
драники | - | potato pancakes, latke, rosti, placki
хашбраун | - | hash browns, hashbrown
картофельные крокеты | - | tater tots, potato croquette
крокеты | - | croquettes, croqueta, bitterballen | начинка
картофельный салат | - | potato salad
чипсы | - | chips, potato chip, crisp, potato crisp
начос с сыром | P | nachos, loaded nacho
чилакилес | P | chilaquiles
чипсы начос | - | tortilla chips, corn chip, dorito
кукурузные палочки | - | cheese puffs, cheeto, cheese curl, corn puff, veggie straw
батат | - | sweet potato, yam, sweet potato fry
плантан | - | plantain, fried plantain, plantain chip, tostone
кассава | - | cassava, yuca, yucca
таро | - | taro

# Soups and stews
суп | - | soup, cream soup, broth soup, potato soup, chowder, bisque, hot pot | состав супа
суп с яйцом | P | egg drop soup
суп с вонтонами | P | wonton soup
кисло-острый суп | - | hot and sour soup | состав супа
суп с брокколи и сыром | PV | broccoli cheddar soup, broccoli cheese soup
луковый суп | V | onion soup, french onion soup
гамбо | P | gumbo
бульон | - | broth, stock, bone broth
борщ | V | borscht, borsch, beet soup, barszcz
щи | V | cabbage soup, shchi
журек | P | zurek, sour rye soup
солянка | - | solyanka | состав супа
окрошка | V | okroshka
уха | P | fish soup, ukha, bouillabaisse
куриный суп | P | chicken soup, chicken noodle soup, wedding soup, italian wedding soup, chicken and dumplings, matzo ball soup, waterzooi
овощной суп | V | vegetable soup, minestrone, caldo verde
томатный суп | V | tomato soup, gazpacho, salmorejo
грибной суп | V | mushroom soup
тыквенный суп | V | pumpkin soup
гороховый суп | PC | pea soup, split pea soup
чечевичный суп | PC | lentil soup
рамен | - | ramen | состав супа
фо | - | pho, pho soup | состав супа
мисо-суп | - | miso soup
том-ям | - | tom yum, tom yum soup | состав супа
рагу | V | stew, ragout | состав рагу
овощное рагу | V | vegetable stew, ratatouille
карри | V | curry, korma, vindaloo | состав карри
чили кон карне | PC | chili, chili con carne, chilli con carne, bean chili, beef chili, turkey chili, chicken chili, vegetarian chili, vegan chili, chili bean, chilli, chili bowl
запеканка | - | casserole, gratin | состав запеканки
вок | - | stir-fry, wok | состав вока
голубцы | V | cabbage rolls, stuffed cabbage, sarma
бигос | PV | bigos
долма | V | dolma, dolmade, stuffed grape leaf | начинка
мусака | PV | moussaka
фаршированный перец | V | stuffed peppers

# Salads
салат | V | salad, green salad, mixed salad, vegetable salad, garden salad, side salad
греческий салат | V | Greek salad, horiatiki
салат «Нисуаз» | PV | Niçoise salad, salade nicoise
шопский салат | PV | Shopska salad
салат «Цезарь» | V | Caesar salad
«Цезарь» с курицей | PV | chicken Caesar salad, chicken caesar
салат «Кобб» | PV | Cobb salad, chef salad
тако-салат | PV | taco salad
салат с макаронами | V | pasta salad, macaroni salad | состав салата
табуле | CV | tabbouleh, tabouli
салат с тунцом | PV | tuna salad
салат с курицей | PV | chicken salad
салат из капусты | V | coleslaw, cabbage salad, slaw, coleslaw mix
капрезе | PV | Caprese salad, caprese
винегрет | V | beet salad, vinegret
оливье | - | Olivier salad, olivier, russian salad | состав салата
селёдка под шубой | PV | herring under fur coat, shuba
салат из водорослей | V | seaweed salad, chuka
фруктовый салат | V | fruit salad

# Vegetables
помидоры | V | tomatoes, sliced tomato, plum tomato, roasted tomato
помидоры черри | V | cherry tomatoes, grape tomato
вяленые помидоры | V | sun-dried tomatoes, dried tomato
огурцы | V | cucumber
солёные огурцы | V | pickles, pickled cucumber, gherkin, dill pickle, pickle chip, pickle spear
морковь | V | carrots, baby carrot
капуста | V | cabbage, white cabbage, green cabbage
краснокочанная капуста | V | red cabbage, purple cabbage
пекинская капуста | V | napa cabbage, chinese cabbage
пак-чой | V | bok choy, pak choi
квашеная капуста | V | sauerkraut
кимчи | V | kimchi
брокколи | V | broccoli, broccolini
цветная капуста | V | cauliflower, cauliflower rice, cauliflower mash
брюссельская капуста | V | Brussels sprouts
кольраби | V | kohlrabi
кейл | V | kale, kale chip
кабачок | V | zucchini, courgette, summer squash, zucchini noodle, zoodle
баклажан | V | eggplant, aubergine
баклажаны пармиджана | PV | eggplant parmesan, eggplant parmigiana, parmigiana
баба гануш | V | baba ganoush, baba ghanoush
айвар | V | ajvar
тыква | V | squash, pumpkin, butternut squash
сладкий перец | V | bell pepper, sweet pepper, red pepper, yellow pepper, green pepper, orange pepper, capsicum
перец | V | peppers, roasted pepper
острый перец | V | chili pepper, chilli pepper, jalapeno, hot pepper, red chili, chile, green chili, chile pepper, serrano, habanero
маринованный перец | V | pickled peppers, pepperoncini, pickled jalapeno
лук | V | onion, white onion, yellow onion, fried onion
красный лук | V | red onion
маринованный лук | V | pickled onion
зелёный лук | V | scallions, green onion, spring onion, chive
лук-порей | V | leek
луковые кольца | - | onion rings
свёкла | V | beets, beetroot
редис | V | radishes
дайкон | V | daikon, daikon radish
репа | V | turnip
пастернак | V | parsnip
брюква | V | rutabaga, swede
хикама | V | jicama
горькая дыня | V | bitter melon, bitter gourd
томатильо | V | tomatillo
водяной орех | V | water chestnuts
побеги бамбука | V | bamboo shoots
шпинат | V | spinach
дип со шпинатом | V | spinach dip, spinach artichoke dip
руккола | V | arugula, rocket
листья салата | V | lettuce, salad leaf, leafy green, salad green, mixed green, romaine, iceberg lettuce, spring mix, salad mix, endive, radicchio, watercress, baby green
листовая капуста | V | collard greens, collard, mustard green, turnip green, beet green
мангольд | V | Swiss chard, chard, rainbow chard
микрозелень | V | microgreens
сельдерей | V | celery
спаржа | V | asparagus
артишоки | V | artichoke
фенхель | V | fennel
бамия | V | okra
кукуруза | V | corn, sweet corn, sweetcorn, corn on the cob, corn kernel, baby corn, elote
грибы | V | mushrooms, wild mushroom, shiitake, portobello, portabella, cremini, baby bella, chanterelle, enoki
шампиньоны | V | button mushrooms, champignon
ростки | V | sprouts, bean sprout, soybean sprout
морская капуста | V | seaweed, wakame
овощи | V | vegetables, mixed vegetable, vegetable mix, veggie, steamed vegetable, stir fried vegetable, succotash, vegetable medley, crudite, vegetable skewer, veggie skewer, vegetable kabob, veg
авокадо | FV | avocado, avo
гуакамоле | FV | guacamole, guac
оливки | F | olives, black olive, green olive, kalamata olive
сальса | V | salsa, pico de gallo, salsa verde
томатный соус | V | tomato sauce, marinara, marinara sauce, tomato puree, tomato paste, pasta sauce, spaghetti sauce, pizza sauce, red sauce, vodka sauce, arrabbiata sauce

# Fruit and berries
яблоко | V | apple, green apple, red apple
груша | V | pear
банан | V | banana
апельсин | V | orange, orange slice
мандарин | V | mandarin, tangerine, clementine, mandarin orange, satsuma, cutie
грейпфрут | V | grapefruit
виноград | V | grapes
клубника | V | strawberries
голубика | V | blueberries
малина | V | raspberries
ежевика | V | blackberries
вишня | V | cherries, sour cherry
черешня | V | sweet cherries
смородина | V | currants, blackcurrant, redcurrant, black currant, red currant
крыжовник | V | gooseberries
клюква | V | cranberries
брусника | V | lingonberries
ягоды | V | berries, mixed berry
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
инжир | V | figs
маракуйя | V | passion fruit
карамбола | V | starfruit, star fruit
гуава | V | guava
джекфрут | V | jackfruit
помело | V | pomelo
личи | V | lychee
фрукты | V | fruit, mixed fruit, fruit cup, fruit cocktail, fruit bowl, fruit platter, fruit skewer, fruit kabob
яблочное пюре | V | applesauce, apple sauce
сухофрукты | V | dried fruit
курага | V | dried apricots
изюм | V | raisins
финики | V | dates
чернослив | V | prunes
вяленая клюква | V | dried cranberries, craisin
лимон | - | lemon
лайм | - | lime
кокос | - | coconut, coconut flake, shredded coconut

# Nuts, seeds and oils
орехи | PF | nuts, mixed nut, macadamia
смесь орехов с изюмом | PF | trail mix
миндаль | PF | almonds
грецкие орехи | PF | walnuts
кешью | PF | cashews
фундук | PF | hazelnuts
фисташки | PF | pistachios
арахис | PF | peanuts
пекан | PF | pecans
кедровые орехи | PF | pine nuts
арахисовая паста | PF | peanut butter, pb
ореховая паста | PF | nut butter, almond butter, cashew butter, sunflower butter
семечки | PF | seeds, sunflower seed, mixed seed
тыквенные семечки | PF | pumpkin seeds, pepita
семена чиа | F | chia seeds, chia
чиа-пудинг | F | chia pudding
семена льна | F | flaxseed, flax seed, linseed, flax
кунжут | F | sesame seeds, sesame
мак | - | poppy seeds
тахини | F | tahini
оливковое масло | f | olive oil, evoo
подсолнечное масло | f | sunflower oil
растительное масло | f | vegetable oil, canola oil, rapeseed oil, plant oil, sesame oil, peanut oil, avocado oil, corn oil, soybean oil, grapeseed oil, flaxseed oil, walnut oil, truffle oil, chili oil
кокосовое масло | - | coconut oil, palm oil
масло | f? | oil, cooking oil | вид масла
заправка | f? | dressing, salad dressing | состав заправки
заправка с маслом | f | vinaigrette, italian dressing, balsamic vinaigrette, balsamic dressing, greek dressing
соус ранч | f | ranch dressing, ranch, ranch dip
соус «Цезарь» | f | Caesar dressing
соус «Тысяча островов» | f | Thousand Island dressing, thousand island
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
терияки | - | teriyaki sauce, teriyaki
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
голландский соус | - | hollandaise sauce, hollandaise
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
варенье | - | jam, marmalade, fruit jam, jelly, grape jelly, fruit preserve, preserve, fruit spread, lingonberry jam, lingonberry sauce
сироп | - | syrup, maple syrup, agave, agave syrup
шоколадная паста | - | chocolate spread, nutella, hazelnut spread

# Greens and seasoning that are seen but only touch a dish
зелень | - | herbs, green, fresh herb, garnish, thyme, oregano, sage, tarragon, bay leaf
петрушка | - | parsley
укроп | - | dill
кинза | - | cilantro, coriander
базилик | - | basil, basil leaf
мята | - | mint
розмарин | - | rosemary
чеснок | - | garlic
нори | - | nori
каперсы | - | capers

# Sweets and snacks
торт | - | cake, chocolate cake, birthday cake, layer cake, victoria sponge, sponge cake, sachertorte
штрудель | - | strudel, apple strudel
десерт | - | dessert, trifle, pavlova, kaiserschmarrn
чизкейк | - | cheesecake
яблочный пирог | - | apple pie, fruit pie, berry pie
сладкий пирог | - | sweet pie, cherry pie, blueberry pie, peach pie, strawberry pie, pumpkin pie, pecan pie, sweet potato pie, key lime pie, lemon pie, lemon meringue pie, cream pie, chocolate pie, strawberry rhubarb pie, apple crumb pie
коблер | - | cobbler, fruit crisp, apple crisp, crumble
тарт | - | tart, fruit tart, tarte tatin
пирожное | - | pastry, sweet pastry, eclair, danish, pop tart, baklava, cannoli, churro, beignet, cream puff, pastel de nata, egg tart, custard tart
круассан | - | croissant, pain au chocolat, chocolate croissant
пончик | - | donut, doughnut, donut hole, doughnut hole
маффин | - | muffin
капкейк | - | cupcake
брауни | - | brownie, blondie
печенье | - | cookies, oreo, shortbread, macaron, macaroon, biscotti, gingersnap, wafer, digestive biscuit, tea biscuit, chocolate biscuit, stroopwafel, speculoos
пряник | - | gingerbread
шоколад | - | chocolate, chocolate chip, chocolate bar
конфеты | - | candy, sweet, bonbon, truffle, candy corn, candy bar, snicker, m&m, peanut butter cup, skittle, toffee, fudge, lollipop
мармелад | - | gummies, jelly bean, gummy bear
фруктовая пастила | - | fruit leather, fruit snack, fruit roll up, fruit strip
рисовый батончик | - | rice crispy treat, rice krispie treat
зефир | - | marshmallow, zefir
халва | - | halva
мороженое | - | ice cream, gelato, sorbet, ice cream sandwich, ice cream bar, ice cream cone, sundae, sherbet, soft serve, frozen yogurt, banana split
фруктовый лёд | - | popsicle, ice pop
глазурь | - | frosting, icing
пудинг | - | pudding, custard, panna cotta
йоркширский пудинг | - | Yorkshire pudding
крем-брюле | - | crème brûlée
рисовый пудинг | - | rice pudding
тирамису | - | tiramisu
желе | - | jello, gelatin
протеиновый батончик | P | protein bar
злаковый батончик | C | granola bar, oat bar, muesli bar, clif bar
батончик | c? | snack bar, cereal bar, energy bar, breakfast bar | состав батончика
батончик с орехами | PF | nut bar, kind bar
крекеры | - | crackers, saltine, ritz, cheez it, goldfish, matzo
цельнозерновые крекеры | c | whole grain crackers, whole wheat cracker, wheat cracker, triscuit, wheat thin
снек-микс | - | snack mix, chex mix, party mix
крендель | - | pretzels
попкорн | C | popcorn, kettle corn, caramel corn, caramel popcorn

# Drinks
кофе | - | coffee, espresso, americano, black coffee, cold brew
капучино | - | cappuccino
латте | - | latte, flat white, milk coffee, coffee with milk, iced coffee, iced latte, frappuccino, mocha, macchiato
чай | - | tea, green tea, black tea, herbal tea, chai, iced tea
матча | - | matcha, matcha latte
какао | - | cocoa, hot chocolate
сок | - | juice, orange juice, apple juice, fruit juice, oj
томатный сок | - | tomato juice, vegetable juice
смузи | v? | smoothie, green smoothie, smoothie bowl | состав смузи
компот | - | compote, kompot
морс | - | berry drink, mors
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
протеиновый коктейль | P | protein shake, protein drink, protein smoothie
пиво | - | beer
вино | - | wine, red wine, white wine
коктейль | - | cocktail, drink, margarita, mojito, martini, mimosa, sangria
"""

# What a model lists by mistake: things of the table and what no diary needs.
_SEASONING = """
salt, sugar, spice, seasoning, black pepper, pepper flake, powdered sugar, cinnamon, vinegar, balsamic vinegar, lemon juice,
lime juice, salt and pepper, chili flake, chili powder, paprika, garlic powder, onion powder, garlic salt, celery salt
"""
_NO_FOOD = _SEASONING + """,
water, sparkling water, ice, ice cube, plate, bowl, cup, glass, mug, fork, knife, spoon, chopstick, napkin, tray, board, cutting board,
table, tablecloth, packaging, wrapper, bottle, jar, coffee bean, food, meal, dish, breakfast, lunch, dinner, snack,
sprinkle, topping, crumb, sweetener, stevia, seltzer,
club soda, tonic water, paper towel, paper plate, foil, lid, container, toothpick, checkerboard, marker, platter, basket, skillet, pan, pot,
la croix, tapas, appetizer, side dish, main course, leftover
"""

# Words around a food that are not the food: "slice of lemon", "lettuce leaf".
_PARTS = {
    "slice", "piece", "leaf", "wedge", "segment", "half", "chunk", "cube", "strip", "floret", "stalk", "stick", "fillet",
    "ring", "portion", "serving", "side", "pile", "handful", "bowl", "cup", "glass", "plate", "garnish", "topping", "bit",
    "platter", "basket", "skillet", "tray", "board",
}
# Dishes named after what is in them: "turkey sandwich", "black bean soup". A "carrot cake" is no carrot.
_FILLED = {
    "salad", "soup", "chowder", "bisque", "ramen", "pho", "stew", "curry", "chili", "casserole", "gratin", "fry", "hash", "bowl",
    "sandwich", "panini", "sub", "hoagie", "butty", "melt", "wrap", "roll", "burger", "patty", "cutlet", "meatball", "toast", "pizza", "flatbread", "calzone",
    "burrito", "taco", "quesadilla", "enchilada", "taquito", "tostada", "tamale", "nacho", "bao", "dumpling", "wonton", "gyoza",
    "potsticker", "pierogi", "samosa", "tempura", "pasta", "spaghetti", "penne", "linguine", "fettuccine", "alfredo", "lasagna",
    "ravioli", "tortellini", "noodle", "mein", "rice", "risotto", "pilaf", "biryani", "omelette", "omelet", "frittata", "quiche",
    "scramble", "oatmeal", "porridge", "smoothie",
}
# The answers to the question about a nameless food. What a person names here is that very food and takes its place:
# "rye bread" of "bread", "ketchup" of "sauce". A bare "whole grain" is bread in this table, whatever it was said of.
_GRAIN_BREADS = "цельнозерновой хлеб, зерновой хлеб, ржаной хлеб"
_SAUCES = """заправка с маслом, соус ранч, соус «Цезарь», соус «Тысяча островов», заправка с голубым сыром, тартар, чимичурри,
    арахисовый соус, майонез, песто, тахини, хумус, гуакамоле, сальса, томатный соус"""
_KINDS = {
    "вид хлеба": _GRAIN_BREADS + """, белый хлеб, багет, чиабатта, фокачча, чесночный хлеб, банановый хлеб, сладкий хлеб,
        кукурузный хлеб, ржаные хлебцы, цельнозерновые хлебцы, рисовые хлебцы, булочка, английский маффин, крампет, бискит, бейгл,
        лаваш, пита, наан, чапати, тортилья, цельнозерновая тортилья""",
    "вид крупы": _GRAIN_BREADS + """, овсянка, гречка, булгур, киноа, перловка, полба, пшено, отруби, цельнозерновая каша,
        манная каша, рисовая каша, полента, кукурузная каша, кускус, рис, бурый рис, дикий рис, плов, ризотто""",
    "вид хлопьев": _GRAIN_BREADS + """, овсянка, мюсли, гранола, отруби, овсяные колечки, цельнозерновые хлопья,
        сладкие хлопья, кукурузные хлопья""",
    "вид хлебцев": _GRAIN_BREADS + """, ржаные хлебцы, цельнозерновые хлебцы, рисовые хлебцы, овсяные лепёшки, крекеры,
        цельнозерновые крекеры""",
    "вид масла": """оливковое масло, подсолнечное масло, растительное масло, кокосовое масло, сливочное масло, маргарин,
        топлёное масло""",
    "состав соуса": _SAUCES, "состав заправки": _SAUCES,
    "состав батончика": "протеиновый батончик, злаковый батончик, батончик с орехами, рисовый батончик, шоколад, конфеты",
    "состав смузи": "протеиновый коктейль, молочный коктейль, сок",
}
# These say what is in a sauce or a dressing, which stays what it is. A filling or a smoothie is told by any food.
_IN_SAUCES = """йогурт, сметана, сливки, кефир, молоко, растительное молоко, сливочное масло, топлёное масло, маргарин,
    оливковое масло, подсолнечное масло, растительное масло, кокосовое масло, арахисовая паста, ореховая паста, кунжут, чеснок,
    зелень, петрушка, укроп, кинза, базилик, мята, лимон, лайм, каперсы"""
# Words that leave a food nameless: after "homemade bread" there is still something to ask, after "sourdough" there is not.
_PLAIN = {
    "bread", "toast", "loaf", "porridge", "cereal", "grain", "groat", "crispbread", "crisp", "knackebrod", "oil", "dressing", "sauce",
    "dip", "bar", "smoothie", "bowl", "snack", "energy", "breakfast", "salad", "green", "cooked", "cooking", "dipping", "mixed",
    "homemade", "home", "made", "fresh", "warm", "hot", "cold", "toasted", "sliced", "little", "small", "big", "plain",
}
_SMALL_WORDS = {"a", "an", "the", "some", "of", "and", "or"}
_JOINTS = re.compile(r",|;|\bw/|/|\+|\b(?:with|on|in|over|plus|served|topped|by)\b")
_PAIR = re.compile(r"&|\band\b")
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


def same(word: str, other: str) -> bool:
    """Whether two English words are one word: "beets" and "beet", and never "beets" and "beef"."""
    return _key(word) == _key(other) != ""


def closer(name: str, other: str) -> bool:
    """Whether the first name says more of the same food: "sweet potatoes" and "potato"."""
    return _key(name).endswith(" " + _key(other))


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
        shown = english.split(",")[0].strip()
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


def _listed(text: str) -> set[str]:
    names = {" ".join(name.split()) for name in text.split(",")}
    if unknown := names - {food.name for food in _KNOWN.values()}:
        raise ValueError(f"not in the table: {unknown}")
    return names


_RUSSIAN = {food.name.lower().replace("ё", "е"): food.english for food in _KNOWN.values() if food is not NOTHING}
_KINDS = {question: _listed(names) for question, names in _KINDS.items()}
for _question in ("состав соуса", "состав заправки"):
    _KINDS[_question] |= _PARTS_OF_TABLE["Sauces and spreads without a direction"]
_IN_SAUCES, _GRAIN_BREADS = _listed(_IN_SAUCES), _listed(_GRAIN_BREADS)
_SEASONING = {_key(name) for name in _SEASONING.split(",")}


def takes_place(said: Food, nameless: Food) -> bool:
    """Whether what a person named is the food a photo left open: "quinoa" for "grains", "ketchup" for "sauce"."""
    return said.name in _KINDS.get(nameless.question, ())


def explains(name: str, said: Food, dish: Food) -> bool:
    """Whether a food a person named says what is in a dish: "yogurt" in a sauce, any food in a dumpling.

    A name the table does not know is taken for a sauce it does not know."""
    if dish.question in ("состав соуса", "состав заправки"):
        return said.name in _IN_SAUCES or _key(name) in _SEASONING or find(name) is None
    return said is not NOTHING and not dish.question.startswith("вид ")


def as_said(name: str, food: Food) -> Food:
    """The food by the word of a person. Who says "brown bread" has told what they know of the bread: no more questions."""
    if not food.question or food.open == DIRECTIONS or _PLAIN.issuperset(words := _words(name)):
        return food
    # "Buckwheat grain" is buckwheat, "rye cereal" is still cereal and gives what rye gives.
    before = (_KNOWN.get(" ".join(words[:end])) for end in range(len(words) - 1, 0, -1))
    kind = next((kind for kind in before if kind and takes_place(kind, food)), None)
    if kind and kind.name not in _GRAIN_BREADS:
        return kind
    return food._replace(question="", open=(), directions=kind.directions if kind else ())


def plain(text: str) -> list[str]:
    """The foods of a note that is nothing but their names, in either language: "rye bread", «сметана, укроп». Else nothing."""
    text = " ".join(text.lower().replace("ё", "е").strip(" .!").split())
    if text in _RUSSIAN or _key(text) in _KNOWN:
        return [_RUSSIAN.get(text, text)]
    parts = next((parts for joint in (r"[,;+]", r"\band\b|&|\bи\b") if len(parts := re.split(joint, text)) > 1), [])
    names = [plain(part) for part in parts if part.strip()]
    return [name for part in names for name in part] if all(names) else []


def answer(text: str, nameless: Food) -> str:
    """The food a bare word means as the answer to the question: "olive" is an oil and "soy" a sauce when that was asked."""
    name = f"{text} {nameless.english.split()[-1]}"
    kind = _KNOWN.get(_key(name)) if _key(text) else None
    return name if kind and takes_place(kind, nameless) else ""


def answers(name: str, nameless: Food) -> bool:
    """Whether a food a person named leaves nothing to ask about the nameless one."""
    said = as_said(name, find(name) or Food(name))
    if said.name == nameless.name:
        return not said.question
    return takes_place(said, nameless) or explains(name, said, nameless)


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
    names = []
    for part in _JOINTS.split(text.lower()):
        # "Mac and cheese with broccoli" keeps the first dish whole.
        names += [part] if _key(part) in _KNOWN else _PAIR.split(part)
    return [name.strip() for name in names if name.strip()]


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
