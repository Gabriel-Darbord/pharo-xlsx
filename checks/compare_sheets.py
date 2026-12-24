"""Compare workbooks where XLSXEditCheck added or removed a sheet with the original ones.

    python -I compare_sheets.py ORIGINALS EDITED

EDITED is the folder that XLSXEditCheck wrote, with the file sheets.tsv. In the
copy, the other sheets must have all that openpyxl reads in the original: values,
formulas, formats, names, tables, links and comments. A result of a formula may
only be the old one or absent. A part that says nothing of the sheets has the same
bytes, a part that is gone was used by the removed sheet only, and no relation
leads to a part that is not there.
"""

import posixpath
import re
import sys
import warnings
from collections import Counter
from multiprocessing import Pool
from pathlib import Path
from urllib.parse import unquote
from xml.etree import ElementTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from compare_rows import Same, describe, load, members  # noqa: E402

MAY_CHANGE = re.compile(
    r"^/\[content_types\]\.xml$|/calcchain\.xml$|/_rels/workbook[^/]*\.rels$|/workbook[^/]*\.xml$", re.IGNORECASE
)
VALUE = re.compile(rb"<(?:\w+:)?v ?/>|<((?:\w+:)?)(v|is)\b[^>]*>.*?</\1\2>", re.DOTALL)
TYPE = re.compile(rb' t="(?:str|b|e|n|inlineStr)"')
SPACE = re.compile(rb"\s+")


def targets(parts):
    """The relations of a package: each part with those that it leads to."""
    found = {}
    for name, data in parts.items():
        folder, _, base = name.rpartition("_rels/")
        if not base.endswith(".rels") or data == b"damaged":
            continue
        source = folder + base[: -len(".rels")]
        for each in ElementTree.fromstring(data):
            if each.get("TargetMode", "Internal").lower() == "internal":
                target = unquote(each.get("Target", "").partition("#")[0])
                path = posixpath.normpath(posixpath.join("/" + folder, target))
                found.setdefault(source.lower(), set()).add(path.lstrip("/").lower())
    return found


def reachable(relations):
    found, pending = set(), [""]
    while pending:
        name = pending.pop()
        if name not in found:
            found.add(name)
            pending.extend(relations.get(name, ()))
    return found


def without_results(data):
    return SPACE.sub(b"", TYPE.sub(b"", VALUE.sub(b"", data)))


def check_archives(old, new):
    old_names = {name.lower() for name in old}
    new_names = {name.lower() for name in new}
    try:
        before, after = targets(old), targets(new)
    except ElementTree.ParseError as error:
        yield f"relations that cannot be read: {error}"
        return
    for source, names in after.items():
        for name in names - new_names - (before.get(source, set()) - old_names):
            yield f"{source} leads to {name}, which is not there"
    unused_before = old_names - reachable(before)
    for name in new_names - reachable(after) - unused_before:
        if not name.endswith(".rels") and name != "[content_types].xml":
            yield f"nothing leads to {name}"
    for name in reachable(after) & old_names - new_names:
        yield f"the part {name} is lost"
    for name, data in old.items():
        if name in new and new[name] != data and not MAY_CHANGE.search("/" + name):
            if "/worksheets/" not in name or without_results(new[name]) != without_results(data):
                yield f"the part {name} changed"


def check(task):
    original, copy, kind, sheet = task
    warnings.simplefilter("ignore")
    problems = list(check_archives(members(original), members(copy)))
    try:
        before = load(original)
    except Exception:
        return original.name, kind, "not read by openpyxl", problems
    try:
        after = load(copy)
        expected = describe(*before, Same())[0]
        found = describe(*after, Same())[0]
    except Exception as error:
        return original.name, kind, "compared", problems + [f"{type(error).__name__}: {error}"]
    names = before[0].sheetnames
    if not names:
        return original.name, kind, "not read by openpyxl", problems
    if kind == "sheetAdded":
        names = names + [sheet]
        if after[0][sheet]["B2"].value != "edited & <saved>":
            problems.append("the new sheet has not the new value")
        found = {key: value for key, value in found.items() if key[1] != sheet}
    else:
        names = [name for name in names if name != sheet]
        expected = {key: value for key, value in expected.items() if key[1] != sheet}
    if after[0].sheetnames != names:
        problems.append(f"the sheets are {after[0].sheetnames} instead of {names}")
    for key in sorted(expected.keys() | found.keys(), key=str):
        one, other = expected.get(key), found.get(key)
        if one != other and not (key[0] == "result" and other is None):
            problems.append(f"{key}: {other!r} instead of {one!r}")
    return original.name, kind, "compared", problems


def main():
    originals, edited = map(Path, sys.argv[1:3])
    counts, tasks = Counter(), []
    for line in (edited / "sheets.tsv").read_text(encoding="utf-8").splitlines():
        name, kind, status, sheet = line.split("\t")[:4]
        counts[kind, status] += 1
        if status == "OK":
            tasks.append((originals / name, edited / kind / name, kind, sheet))
    tasks.sort(key=lambda task: -task[0].stat().st_size)
    wrong = 0
    with Pool(3) as pool:
        for name, kind, status, problems in pool.imap_unordered(check, tasks):
            counts[kind, status] += 1
            if problems:
                wrong += 1
                print(f"{name} {kind}: {len(problems)} differences")
                for problem in problems[:5]:
                    print("   ", problem[:400])
    for (kind, status), count in sorted(counts.items()):
        print(kind, status, count)
    print(f"{wrong} copies with a problem")
    return 1 if wrong else 0


if __name__ == "__main__":
    sys.exit(main())
