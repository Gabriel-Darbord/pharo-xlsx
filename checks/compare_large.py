"""Read the large sheet that XLSXMeasure wrote, and compare each value.

    python -I compare_large.py WORKBOOK ROWS

XLSXMeasure class>>writeRows:to: gives the rules of the values.
"""

import datetime
import sys

import openpyxl

START = datetime.datetime(2000, 1, 1)


def expected(row):
    day = START + datetime.timedelta(days=row % 10000)
    return (row, f"row {row}", row / 8, day, row % 2 == 0, -row, "a & b", row * 1000000, None, "last")


def main():
    rows = int(sys.argv[2])
    sheet = openpyxl.load_workbook(sys.argv[1], read_only=True).worksheets[0]
    number = bad = 0
    for number, values in enumerate(sheet.iter_rows(values_only=True), 1):
        if values != expected(number):
            bad += 1
            if bad < 10:
                print(number, values)
    print(f"{number} rows of {rows}, {bad} with a difference")
    sys.exit(bad > 0 or number != rows)


main()
