#!/usr/bin/env python3
"""How well the words of a person correct a photo.

Each line of `notes.json` is what the model saw on a photo and a note as people write them. "there" are the
foods the answer has to hold after the note, "gone" those it must not hold, "any" lists of which one is
enough, "same" says that the note changes nothing. The names are English names of the table of foods.
A note is read as the app sends it: in the language it is written in.

Each line of `answers.json` is a nameless food on the photo and the answer of a person to the question of the app:
"bread" and "rye". "gives" are the letters of `server/foods.py` for what the answer adds to what the question left
open. Answers kept "aside" are only counted: nobody looks at them while the rules are written.

    python3.11 benchmarks/food-analysis/notes.py             only what is read wrongly
    python3.11 benchmarks/food-analysis/notes.py --show      everything
"""
from __future__ import annotations

import argparse
import collections
import json
import re
from pathlib import Path
from unittest.mock import patch

from snapme import DATA, Kept
from server import foods, local_model


def language(note: str) -> str:
    return "ru" if re.search("[а-яё]", note, re.IGNORECASE) else "en"


def labels(name: str, spoken: str) -> set[str]:
    """The foods behind an English name, as the answer calls them."""
    return {food.called(spoken) for food in map(foods.find, foods.split(name)) if food}


def answer(case: dict, model: str) -> dict:
    """What the server answers when the model sees on the photo what the case says."""
    form = {"kind": "food", "photo1": case["seen"], "maybe": [], "dish": ""}
    request = {"photos": [{"id": "photo-1"}], "userInput": {"notes": case["note"]}, "language": language(case["note"])}
    with patch.object(local_model, "_look", return_value=form):
        return local_model.evidence(request, model, 60)


def faults(case: dict, result: dict) -> list[str]:
    """What the answer lost, kept or added against the note."""
    found = {part["label"] for part in result["components"]}

    def shown(name):
        return labels(name, language(case["note"]))
    wrong = [f"no {name}" for name in case.get("there", ()) if not shown(name) & found]
    wrong += [f"no {' or '.join(names)}" for names in case.get("any", ()) if not any(shown(name) & found for name in names)]
    wrong += [f"still {name}" for name in case.get("gone", ()) if shown(name) & found]
    if case.get("same"):
        before = set().union(*map(shown, case["seen"]))
        wrong += [f"new {name}" for name in sorted(found - before)] + [f"lost {name}" for name in sorted(before - found)]
    return wrong


def deaf(case: dict, result: dict) -> list[str]:
    """An answer is heard when nothing is asked again and what the question left open is settled the right way."""
    nameless = [food for food in map(foods.find, case["seen"]) if food.question]
    wrong = [f"asks again: {question}" for question in result["unknowns"]
             if question in {food.asked(language(case["note"])) for food in nameless}]
    gives = {foods._LETTERS[letter] for letter in case["gives"]}
    for direction in dict.fromkeys(direction for food in nameless for direction in food.open):
        status = result["assessment"]["directions"][direction]
        if (status == "present") != (direction in gives):
            wrong.append(f"{direction} is {status}")
    return wrong


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--model", default=local_model.DEFAULT_MODEL)
    parser.add_argument("--show", action="store_true", help="everything and not only what is read wrongly, the answers kept aside too")
    arguments = parser.parse_args()
    local_model._ask = kept = Kept(DATA / "answers")
    for title, file in (("notes", "notes.json"), ("answers", "answers.json")):
        cases = json.loads((Path(__file__).parent / file).read_text(encoding="utf-8"))
        right = collections.Counter()
        for case in cases:
            kept.forms = []
            result = answer(case, arguments.model)
            wrong = (deaf if "gives" in case else faults)(case, result)
            group = language(case["note"]), "aside" in case
            right[group] += not wrong
            if (wrong and "aside" not in case) or arguments.show:
                words = kept.forms[0]
                print(f"{'; '.join(wrong) or 'right'}\n  {', '.join(case['seen'])} + «{case['note']}»\n  told {words.get('told')}, "
                      f"denied {words.get('denied')} -> {', '.join(part['label'] for part in result['components'])}")
        for group in sorted({(language(case["note"]), "aside" in case) for case in cases}, key=lambda group: group[::-1]):
            total = sum((language(case["note"]), "aside" in case) == group for case in cases)
            print(f"{right[group]} of {total} {'English' if group[0] == 'en' else 'Russian'} {title}{' kept aside' if group[1] else ''} read right")


if __name__ == "__main__":
    main()
