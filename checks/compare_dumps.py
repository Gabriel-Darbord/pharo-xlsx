"""Compare what this library and openpyxl read in the same workbooks.

    python -I checks/compare_dumps.py [--computed] PHARO OPENPYXL [POI [KNOWN]]

PHARO, OPENPYXL and POI are folders of dumps. Where the first two differ, the
third is the judge. A workbook that openpyxl cannot open is compared with POI.
KNOWN is the file known-differences.tsv: a line has a workbook, the kind of the
difference, the program that reads the same as POI
(pharo, openpyxl or neither) and the reason. A difference that is not in it
makes the check fail, and so does a line of it that is no longer true.

--computed is for workbooks that were changed and computed, whose values are not those that KNOWN was
made for. What openpyxl alone reads in another way is then accepted, such as the number -3 with a format
of dates, or an empty text. A line of KNOWN that is no longer true is accepted too.
"""

import struct
import sys
from collections import Counter
from pathlib import Path


class Reading:
    """What a dump says of one workbook."""

    def __init__(self, path):
        self.facts = {"opens": {"": "yes"}, "error": {}}
        self.sheets = []
        self.cells = 0
        if not path.exists():
            self.facts["opens"][""] = "no dump"
            return
        names, sheet = {}, None
        for line in path.read_text(encoding="utf-8").split("\n"):
            fields = line.split("\t")
            if fields[0] == "S":
                sheet = fields[1]
                self.sheets.append(sheet)
                self.facts.setdefault("state", {})[sheet] = fields[2]
            elif fields[0] == "C":
                self.cells += 1
                place = f"{sheet}!{fields[1]}"
                self.facts.setdefault("value", {})[place] = self.value(fields[2], fields[3])
                self.facts.setdefault("format", {})[place] = fields[4]
                if fields[5]:
                    self.facts.setdefault("formula", {})[place] = fields[5]
            elif fields[0] == "M":
                self.facts.setdefault("merged", {})[sheet] = fields[1]
            elif fields[0] == "N":
                names.setdefault(f"{fields[1]}!{fields[2]}", []).append(fields[3])
            elif fields[0] == "E" and sheet is None:
                self.facts["opens"][""] = "no: " + ": ".join(fields[1:])
            elif fields[0] == "E":
                self.facts["error"][sheet] = ": ".join(fields[1:])
        self.facts["names"] = {name: " and ".join(sorted(texts)) for name, texts in names.items()}
        self.facts["sheets"] = {"": " | ".join(self.sheets)}

    @staticmethod
    def value(kind, text):
        return kind, text

    def opens(self):
        return self.facts["opens"][""] == "yes"


def same(kind, one, other, judging=False):
    if kind == "opens":
        return (one == "yes") == (other == "yes")
    if judging and kind == "value" and one and other:
        # POI reads every number as a float.
        return number(one) == number(other)
    return one == other


def number(value):
    kind, text = value
    if kind == "integer":
        return "float", float(int(text))
    if kind == "float":
        return "float", struct.unpack(">d", bytes.fromhex(text))[0]
    return value


def differences(one, other, judging=False):
    """The kinds of the differences, each with its places."""
    if not (one.opens() and other.opens()):
        kinds = ["opens"]
    else:
        kinds = ["sheets", "state", "names", "merged", "error", "value", "format", "formula"]
    skipped = set(one.facts["error"]) | set(other.facts["error"])
    shared = set(one.sheets) & set(other.sheets)
    for kind in kinds:
        facts, others = one.facts.get(kind, {}), other.facts.get(kind, {})
        places = [
            place
            for place in {**facts, **others}
            if not same(kind, facts.get(place), others.get(place), judging)
        ]
        if kind in ("state", "merged", "value", "format", "formula"):
            # Said once, by the kinds sheets and error.
            places = [
                place
                for place in places
                if (place if kind in ("state", "merged") else place.rpartition("!")[0]) in shared - skipped
            ]
        if places:
            yield kind, places


def judge(kind, places, one, other, poi):
    """The program that POI agrees with at every place."""
    if poi is None:
        return "not judged"
    verdicts = set()
    for place in places:
        said = poi.facts.get(kind, {}).get(place)
        if same(kind, one.facts.get(kind, {}).get(place), said, True):
            verdicts.add("pharo")
        elif same(kind, other.facts.get(kind, {}).get(place), said, True):
            verdicts.add("openpyxl")
        else:
            verdicts.add("neither")
    return " and ".join(sorted(verdicts))


def main():
    computed = "--computed" in sys.argv
    arguments = [each for each in sys.argv[1:] if each != "--computed"]
    folders = [Path(each) for each in arguments[:3]]
    known = {}
    if len(arguments) > 3:
        for line in Path(arguments[3]).read_text(encoding="utf-8").splitlines():
            if line and not line.startswith("#"):
                workbook, kind, verdict, reason = line.split("\t")
                known[workbook, kind] = verdict
    totals, new, cells, alike, with_poi, alone_wrong, seen = Counter(), 0, 0, 0, 0, 0, set()
    paths = sorted(folders[1].iterdir())
    for path in paths:
        one, other = Reading(folders[0] / path.name), Reading(path)
        poi = Reading(folders[2] / path.name) if len(folders) > 2 else None
        cells += one.cells
        found = list(differences(one, other))
        alike += not found
        if poi and one.opens() and poi.opens() and not other.opens():
            with_poi += 1
            found += [("POI " + kind, places) for kind, places in differences(one, poi, True)]
        workbook = path.name[: -len(".txt")]
        for kind, places in found:
            alone = kind.startswith("POI ")
            verdict = "neither" if alone else judge(kind, places, one, other, poi)
            totals[f"{kind}, POI agrees with {verdict}"] += 1
            if known.get((workbook, kind)) == verdict:
                seen.add((workbook, kind))
                continue
            if computed and verdict == "pharo":
                alone_wrong += 1
                continue
            new += 1
            print(f"{workbook}\t{kind}\t{verdict}\t{len(places)} places")
            for place in places[:3]:
                texts = [str(each.facts.get(kind.removeprefix("POI "), {}).get(place))[:150] for each in (one, other, poi) if each]
                print("   ", place, " / ".join(texts))
    names = {path.name[: -len(".txt")] for path in paths}
    stale = [key for key in known if key not in seen and key[0] in names and not computed]
    for workbook, kind in stale:
        print(f"{workbook}: {kind} is in the file of the known differences and is not true any more")
    print(f"{len(paths)} workbooks, {cells} cells: {alike} read the same, {len(seen)} known differences, {new} new")
    print(f"    {with_poi} of them are compared with POI alone, because openpyxl cannot open them")
    if computed:
        print(f"    {alone_wrong} differences more, where POI reads the same as this library")
    for text, count in sorted(totals.items()):
        print(f"    {text}: {count}")
    sys.exit(1 if new or stale else 0)


if __name__ == "__main__":
    main()
