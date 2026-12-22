#!/usr/bin/env python3
"""How often the analysis is right about photos of real meals.

SNAPMe is what 95 Americans ate for up to three days: a photo of every plate made with their own
phone and, for each food on it, the record they kept that day, with the amounts of the USDA food
patterns. What a plate gives the camp follows from these amounts, so nobody has to judge by eye.

    python3.11 benchmarks/food-analysis/snapme.py fetch           once: 2 GB to download, 60 MB to keep
    python3.11 benchmarks/food-analysis/snapme.py run             the photos to learn from
    python3.11 benchmarks/food-analysis/snapme.py run --held-out  the photos for the final word

Answers of a model are kept, so after a change in `server/foods.py` only new questions are asked.
Photos and records stay outside the repository: they are not ours (USDA, CC BY-SA 4.0,
https://doi.org/10.15482/USDA.ADC/1528346) and are meant for checking a model, not for training one.
"""
from __future__ import annotations

import argparse
import base64
import collections
import csv
import hashlib
import json
import os
import re
import subprocess
import sys
import tarfile
import tempfile
import time
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))
from server import foods, local_model
from server.analyzer import DIRECTIONS, AnalysisError, analyze

ARCHIVE = "https://ndownloader.figshare.com/files/44532971"
ARCHIVE_MD5 = "95383fd42b78eb45adbad03c7673e8f7"
DATA = Path.home() / "Library/Caches/chewy-snapme"
RECORDS = "master_SNAPME_linkfile.csv"
PHOTO_NAME = re.compile(r"[0-9a-f]{20,40}\.jpeg")
SHORT = dict(zip(DIRECTIONS, ("protein", "fibre", "fats", "plants")))


# The records

def number(item: dict, key: str) -> float:
    try:
        return float(item[key])
    except ValueError:
        return 0.0


def says(item: dict, pattern: str) -> bool:
    return re.search(pattern, item["Food_Description"], re.IGNORECASE) is not None


def is_food(item: dict) -> bool:
    """Something to eat and not a drink, a fat, a sweetener or a seasoning (the FNDDS food groups)."""
    return not item["FoodCode"].startswith(("11", "12", "8", "91", "92", "93", "94", "95", "N")) and number(item, "KCAL") > 15


def read_records(data: Path) -> dict[str, list[dict]]:
    """The records of every photo of food out of its package."""
    photos = collections.defaultdict(list)
    with open(data / RECORDS, encoding="utf-8", errors="replace", newline="") as source:
        for item in csv.DictReader(source):
            if item["packaged_food"] == "0" and PHOTO_NAME.fullmatch(item["filename"]):
                photos[item["filename"]].append(item)
    return photos


def chosen(photos: dict[str, list[dict]], held_out: bool) -> list[str]:
    """One photo of each person, always the same. The held-out ones are other photos of the same people."""
    people = collections.defaultdict(list)
    for name, items in photos.items():
        if any(is_food(item) for item in items):
            people[items[0]["subject_id"]].append(name)
    place = 1 if held_out else 0
    ranked = (sorted(names, key=lambda name: hashlib.sha256(name.encode()).digest()) for _, names in sorted(people.items()))
    return [names[place] for names in ranked if len(names) > place]


def truth(items: list[dict]) -> dict[str, str]:
    """What the plate gives by the rules of the app: "yes", "no", or "either" where no answer is wrong.

    "either" is an amount too small to argue about and what no photo can show, such as oil in the pan.
    The amounts are ounce equivalents of protein foods and grains and cups of vegetables and fruit."""
    protein = fibre = fats = plants = 0.0
    hidden = set()
    for item in items:
        legumes = number(item, "PF_LEGUMES")
        protein += number(item, "PF_TOTAL") + legumes + 1.5 * (number(item, "D_CHEESE") + number(item, "D_YOGURT"))
        fibre += legumes
        whole = number(item, "G_WHOLE")
        if whole and says(item, r"tortilla|taco|corn chip|nacho|tamale|grits|cornbread|corn bread|pupusa|arepa|enchilada|polenta"):
            # USDA counts masa as whole grain; the table of the app gives nothing for a tortilla.
            hidden.add("fiberRichCarbs")
        else:
            fibre += whole
        if says(item, r"\bpeas\b") and not says(item, r"snow|snap|pod|cowpea|black.eyed"):
            fibre += 4 * number(item, "V_STARCHY_OTHER")
        if says(item, r"edamame|soybeans"):
            fibre += number(item, "PF_SOY")
        fats += number(item, "PF_NUTSDS")
        if number(item, "PF_SEAFD_HI"):
            if says(item, r"tuna"):
                hidden.add("unsaturatedFats")
            else:
                fats += number(item, "PF_SEAFD_HI")
        if says(item, r"avocado|guacamole"):
            fats += 4 * number(item, "V_OTHER")
        if says(item, r"\bolives?\b") and not says(item, r"olive oil"):
            fats += number(item, "FoodAmt") / 28
        elif number(item, "OILS") >= 2:
            hidden.add("unsaturatedFats")
        green = number(item, "V_TOTAL") - number(item, "V_STARCHY_POTATO") + number(item, "F_TOTAL") - number(item, "F_JUICE")
        if says(item, r"sweet ?potato|\byam|\bolives?\b|juice"):
            if green > 0.05:
                hidden.add("vegetablesFruit")
        else:
            plants += green

    def level(direction, amount, enough, trace):
        if amount >= enough:
            return "yes"
        return "either" if amount > trace or direction in hidden else "no"
    return {"protein": level("protein", protein, 0.75, 0.15), "fiberRichCarbs": level("fiberRichCarbs", fibre, 0.75, 0.15),
            "unsaturatedFats": level("unsaturatedFats", fats, 0.5, 0.1), "vegetablesFruit": level("vegetablesFruit", plants, 0.25, 0.06)}


def main_foods(items: list[dict]) -> list[str]:
    """The foods that make up the plate, by the words of the record."""
    eaten = [item for item in items if is_food(item)]
    energy, weight = (sum(number(item, key) for item in eaten) or 1 for key in ("KCAL", "FoodAmt"))
    return [item["Food_Description"] for item in eaten
            if number(item, "KCAL") >= 0.1 * energy or number(item, "FoodAmt") >= 0.15 * weight]


# The same food by the words of the record and of the model.
_ALIKE = [set(words.split()) for words in (
    "lettuce romaine arugula green salad spinach kale", "tofu soybean curd", "hamburger burger patty beef", "beef steak meat",
    "frankfurter hot dog sausage", "yogurt yoghurt", "oatmeal oat porridge", "chickpea garbanzo hummus", "tangerine mandarin orange clementine",
    "bun roll bread toast bagel", "noodle pasta spaghetti macaroni ramen", "zucchini squash", "scallion onion", "turkey chicken poultry",
    "pancake waffle", "cookie biscuit", "granola cereal", "squash pumpkin", "guacamole avocado", "salsa tomato", "potato fry french hash",
    "pork ham bacon", "shrimp seafood", "fish salmon tuna cod tilapia", "bean legume", "burrito tortilla wrap taco", "tomato marinara ketchup",
    "cheese parmesan mozzarella cheddar feta", "nut almond walnut cashew pecan peanut", "berry strawberry blueberry raspberry blackberry",
    "egg omelet omelette", "melon cantaloupe honeydew watermelon", "dumpling potsticker gyoza", "pickle cucumber")]
_PLAIN = set("raw cooked fresh frozen fat added made with without oil from white whole red green yellow brown black plain regular type part method "
             "baked broiled roasted fried boiled mixed large small not and or no in as to low free reduced sweet hot cold dried slice "
             "skin eaten sauce cream style water milk sugar salt salted unsalted commercially prepared home restaurant fast food".split())


def alike(record: str, name: str) -> bool:
    """Whether the name of the model may stand for the food of the record."""
    recorded, named = (set(foods._words(text)) for text in (record, name))
    if (recorded - _PLAIN) & (named - _PLAIN):
        return True
    head = set(foods._words(record.split(",")[0]))
    return any(head & group and named & group for group in _ALIKE)


# The photos

def fetch(data: Path, archive: Path | None) -> None:
    (data / "photos").mkdir(parents=True, exist_ok=True)
    own = archive is None
    archive = archive or data / "snapme.tar.gz"
    if own and not archive.exists():
        print("downloading 2 GB")
        with tempfile.NamedTemporaryFile(dir=data, delete=False) as target:
            with urllib.request.urlopen(ARCHIVE) as source:
                while block := source.read(1 << 20):
                    target.write(block)
        os.replace(target.name, archive)
    digest = hashlib.md5()
    with open(archive, "rb") as source:
        while block := source.read(1 << 20):
            digest.update(block)
    if digest.hexdigest() != ARCHIVE_MD5:
        raise SystemExit(f"{archive} is not the archive this script knows")
    # The records name the photos and stand before them in the archive.
    wanted: set[str] = set()
    with tarfile.open(archive, "r|gz") as members:
        for member in members:
            name = Path(member.name).name
            if not member.isfile() or not (name == RECORDS or name in wanted):
                continue
            target = data / name if name == RECORDS else data / "photos" / name
            target.write_bytes(members.extractfile(member).read())
            if name == RECORDS:
                photos = read_records(data)
                wanted = {*chosen(photos, False), *chosen(photos, True)}
    if own:
        archive.unlink()
    print(f"{len(list((data / 'photos').iterdir()))} photos in {data}")


def as_the_app_sends(path: Path) -> dict:
    """The photo at 1600 px, as `PhotoStore` keeps it."""
    with tempfile.TemporaryDirectory() as folder:
        small = Path(folder) / "photo.jpg"
        subprocess.run(["sips", "-Z", "1600", "-s", "format", "jpeg", "-s", "formatOptions", "80", str(path), "--out", str(small)],
                       check=True, capture_output=True)
        content = small.read_bytes()
    return {"id": "photo-1", "mimeType": "image/jpeg", "dataBase64": base64.b64encode(content).decode()}


# The answers

class Kept:
    """Answers of the local model on the disk: the same question is asked once."""

    def __init__(self, folder: Path):
        self.folder, self.ask, self.forms, self.seconds = folder, local_model._ask, [], 0.0
        folder.mkdir(parents=True, exist_ok=True)

    def __call__(self, model, system, user, form, timeout):
        images = [hashlib.sha256(image.encode()).hexdigest() for image in user.get("images", ())]
        question = json.dumps([model, system, user["content"], images, form], ensure_ascii=False, sort_keys=True)
        path = self.folder / (hashlib.sha256(question.encode()).hexdigest() + ".json")
        if path.exists():
            kept = json.loads(path.read_text())
        else:
            start = time.monotonic()
            answer = self.ask(model, system, user, form, timeout)
            kept = {"answer": answer, "seconds": round(time.monotonic() - start, 1)}
            path.write_text(json.dumps(kept, ensure_ascii=False))
        self.forms.append(kept["answer"])
        self.seconds += kept["seconds"]
        return kept["answer"]


def judge(items: list[dict], answer: dict, names: list[str]) -> dict:
    """One answer beside the record: for each direction "right", "asked", "missed", "extra" or "either"."""
    statuses, right = answer["assessment"]["directions"], truth(items)
    verdicts = {}
    for direction in DIRECTIONS:
        status, true = statuses[direction], right[direction]
        if true == "either":
            verdicts[direction] = "either"
        elif status == "unknown":
            verdicts[direction] = "asked"
        else:
            verdicts[direction] = "right" if (status == "present") == (true == "yes") else "missed" if true == "yes" else "extra"
    mains = main_foods(items)
    return {"truth": right, "verdicts": verdicts, "mains": mains,
            "named": [food for food in mains if any(alike(food, name) for name in names)],
            "strange": [name for name in names if foods.find(name) is not foods.NOTHING
                        and not any(alike(item["Food_Description"], name) for item in items)]}


def report(results: list[dict]) -> str:
    lines = [f"{len(results)} photos"]
    lines.append(f"{'':12}{'gives it':>9}{'found':>7}{'asked':>7}{'missed':>8}   {'does not':>9}{'right':>7}{'asked':>7}{'extra':>7}")
    for direction in DIRECTIONS:
        have = collections.Counter(one["verdicts"][direction] for one in results if one["truth"][direction] == "yes")
        lack = collections.Counter(one["verdicts"][direction] for one in results if one["truth"][direction] == "no")
        lines.append(f"{SHORT[direction]:12}{have.total():9}{have['right']:7}{have['asked']:7}{have['missed']:8}   "
                     f"{lack.total():9}{lack['right']:7}{lack['asked']:7}{lack['extra']:7}")
    clean = sum(not {"missed", "extra"} & set(one["verdicts"].values()) for one in results)
    mains, named = (sum(len(one[key]) for one in results) for key in ("mains", "named"))
    seconds = sorted(one["seconds"] for one in results)
    lines.append(f"no direction missed or extra: {clean} of {len(results)}")
    lines.append(f"main foods named: {named} of {mains}")
    lines.append(f"not food or unreadable: {sum(one['answer']['outcome'] != 'food' for one in results)}")
    lines.append(f"seconds for a photo: median {seconds[len(seconds) // 2]}, longest {seconds[-1]}")
    return "\n".join(lines)


def details(one: dict) -> str:
    marks = " ".join(f"{SHORT[direction]}:{verdict}" for direction, verdict in one["verdicts"].items() if verdict not in ("right", "either"))
    parts = [f"{one['photo'][:8]}  {marks or 'right'}", f"  record: {'; '.join(one['mains'])}",
             f"  model:  {', '.join(one['names']) or one['answer']['outcome']}  |  {one['answer']['dishName']}"]
    if one["answer"]["unknowns"]:
        parts.append(f"  asks:   {', '.join(one['answer']['unknowns'])}")
    return "\n".join(parts)


def run(data: Path, held_out: bool, provider: str, model: str, limit: int | None, show: bool) -> list[dict]:
    photos = read_records(data)
    names = chosen(photos, held_out)[:limit]
    folder = data / "answers"
    kept = Kept(folder)
    if provider == "ollama":
        local_model._ask = kept
    results = []
    for index, name in enumerate(names, 1):
        path = data / "photos" / name
        kept.forms, kept.seconds = [], 0.0
        request = {"photos": [as_the_app_sends(path)], "userInput": {}}
        whole = folder / f"{provider}-{model.replace('/', '_')}-{path.stem}.json"
        if provider != "ollama" and whole.exists():
            answer = json.loads(whole.read_text())
        else:
            start = time.monotonic()
            for attempt in range(3):
                try:
                    answer = analyze(request, provider=provider, api_key=os.environ.get("GEMINI_API_KEY"), model=model, timeout=180)
                    break
                except AnalysisError as error:
                    if not error.retryable or attempt == 2:
                        raise
            if provider != "ollama":
                kept.seconds = round(time.monotonic() - start, 1)
                whole.write_text(json.dumps(answer, ensure_ascii=False))
        look = kept.forms[0] if kept.forms else {"photo1": [part["label"] for part in answer["components"]]}
        seen = [part for part in local_model._names(look.get("photo1"))]
        results.append({"photo": name, "answer": answer, "names": seen, "form": look, "seconds": round(kept.seconds, 1),
                        **judge(photos[name], answer, seen)})
        if sys.stderr.isatty() or index % 10 == 0:
            print(f"{index} of {len(names)}", file=sys.stderr, flush=True)
    print(report(results))
    if show:
        for one in results:
            print("\n" + details(one))
    return results


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--data", type=Path, default=DATA, help="where photos and answers are kept")
    commands = parser.add_subparsers(dest="command", required=True)
    get = commands.add_parser("fetch", help="download the archive and keep the chosen photos")
    get.add_argument("--archive", type=Path, help="an archive that is already here; it stays")
    ask = commands.add_parser("run", help="analyze the photos and compare with the records")
    ask.add_argument("--held-out", action="store_true", help="the photos kept for the final word")
    ask.add_argument("--provider", choices=("ollama", "gemini"), default="ollama", help="gemini costs money and takes GEMINI_API_KEY")
    ask.add_argument("--model")
    ask.add_argument("--limit", type=int)
    ask.add_argument("--show", action="store_true", help="every photo and not only the numbers")
    ask.add_argument("--save", type=Path, help="write all results as JSON")
    arguments = parser.parse_args()
    if arguments.command == "fetch":
        fetch(arguments.data, arguments.archive)
        return
    model = arguments.model or (local_model.DEFAULT_MODEL if arguments.provider == "ollama" else "gemini-3.8-flash")
    results = run(arguments.data, arguments.held_out, arguments.provider, model, arguments.limit, arguments.show)
    if arguments.save:
        arguments.save.write_text(json.dumps(results, ensure_ascii=False, indent=1))


if __name__ == "__main__":
    main()
