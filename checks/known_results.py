"""The lists of the results that are known to differ.

A line of a list has a workbook, a cell, the two results and the reason. `*` stands for any workbook, cell
or result. A result is `*` when it is another one each time, or on another computer.
"""

from pathlib import Path


class Known:
    def __init__(self, path):
        lines = Path(path).read_text(encoding="utf-8").splitlines() if path else []
        self.lines = [line.split("\t") for line in lines if line and not line.startswith("#")]
        self.used = set()
        self.places = {}
        for number, line in enumerate(self.lines):
            if len(line) != 5 or not line[4]:
                raise ValueError(f"A line of the list needs five fields: {line}")
            self.places.setdefault((line[0], line[1]), []).append(number)

    def explains(self, workbook, cell, one, other):
        """Whether a line says so. The lines that name the cell come first."""
        for place in ((workbook, cell), (workbook, "*"), ("*", "*")):
            for number in self.places.get(place, ()):
                line = self.lines[number]
                if matches(line[2], one) and matches(line[3], other):
                    self.used.add(number)
                    return True
        return False

    def outdated(self, workbooks):
        """The lines about these workbooks that explain nothing."""
        for number, line in enumerate(self.lines):
            if number not in self.used and line[0] in workbooks:
                yield "\t".join(line)


def matches(pattern, text):
    if pattern in ("*", text):
        return True
    try:
        one, other = float(pattern), float(text)
    except ValueError:
        return False
    return abs(one - other) <= 1e-6 * max(abs(one), abs(other))
