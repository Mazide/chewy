#!/usr/bin/env python3
"""How well the words of a person correct a photo.

Each line of `notes.json` is what the model saw on a photo and a note as people write them. "there" are the
foods the answer has to hold after the note, "gone" those it must not hold, "any" lists of which one is
enough, "same" says that the note changes nothing. The names are English names of the table of foods.
A note is read as the app sends it: in the language it is written in.

    python3.11 benchmarks/food-analysis/notes.py             only the notes read wrongly
    python3.11 benchmarks/food-analysis/notes.py --show      every note
"""
from __future__ import annotations

import argparse
import json
import re
from pathlib import Path

from snapme import DATA, Kept
from server import foods, local_model


def language(note: str) -> str:
    return "ru" if re.search("[а-яё]", note, re.IGNORECASE) else "en"


def labels(name: str, spoken: str) -> set[str]:
    """The foods behind an English name, as the answer calls them."""
    return {food.called(spoken) for food in map(foods.find, foods.split(name)) if food}


def answer(case: dict, model: str, words: dict) -> set[str]:
    spoken = language(case["note"])
    form = {"kind": "food", "photo1": case["seen"], "maybe": [], "dish": ""}
    request = {"photos": [{"id": "photo-1"}], "userInput": {"notes": case["note"]}, "language": spoken}
    names = [name for value in (*form.values(), words.get("told")) for name in local_model._names(value)]
    strangers = list(dict.fromkeys(name for name in names if foods.find(name) is None))
    learned = local_model._learn(strangers, model, 60, spoken) if strangers else {}
    return {part["label"] for part in local_model._evidence(form, words, request, learned)["components"]}


def faults(case: dict, found: set[str]) -> list[str]:
    def shown(name):
        return labels(name, language(case["note"]))
    wrong = [f"no {name}" for name in case.get("there", ()) if not shown(name) & found]
    wrong += [f"no {' or '.join(names)}" for names in case.get("any", ()) if not any(shown(name) & found for name in names)]
    wrong += [f"still {name}" for name in case.get("gone", ()) if shown(name) & found]
    if case.get("same"):
        before = set().union(*map(shown, case["seen"]))
        wrong += [f"new {name}" for name in sorted(found - before)] + [f"lost {name}" for name in sorted(before - found)]
    return wrong


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--model", default=local_model.DEFAULT_MODEL)
    parser.add_argument("--show", action="store_true", help="every note and not only those read wrongly")
    arguments = parser.parse_args()
    local_model._ask = Kept(DATA / "answers")
    cases = json.loads((Path(__file__).parent / "notes.json").read_text(encoding="utf-8"))
    right = {"en": 0, "ru": 0}
    for case in cases:
        spoken = language(case["note"])
        words = local_model._listen({"notes": case["note"]}, arguments.model, 60, spoken)
        found = answer(case, arguments.model, words)
        wrong = faults(case, found)
        right[spoken] += not wrong
        if wrong or arguments.show:
            print(f"{'; '.join(wrong) or 'right'}\n  {', '.join(case['seen'])} + «{case['note']}»\n"
                  f"  told {words.get('told')}, denied {words.get('denied')} -> {', '.join(sorted(found))}")
    for spoken, name in (("en", "English"), ("ru", "Russian")):
        print(f"{right[spoken]} of {sum(language(case['note']) == spoken for case in cases)} {name} notes read right")


if __name__ == "__main__":
    main()
