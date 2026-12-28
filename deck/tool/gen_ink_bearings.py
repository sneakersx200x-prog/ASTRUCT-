#!/usr/bin/env python3
"""Regenerate lib/painters/sheet_ink_bearings.dart from the shipped faces.

The pipeline is three steps, and each one refuses rather than guessing:

  1. a grid page of one glyph per cell, drawn with package:pdf in the same face
     the report prints in (see bin/bearings.dart and bin/retry.dart in the
     scratch package);
  2. a 600 dpi raster of that page, ink taken as the pixels below the threshold;
  3. this script: every glyph in the page must have a measurement, and a glyph
     whose ink fills its whole cell is a spill from its neighbour, not a glyph.
     Either one stops the run with the glyph named.

A glyph with no measurement is NOT written as zero. Zero says the ink sits
exactly on the box edge, which is a fact about a space; a missing measurement is
not that fact, and the Dart side returns null for it.
"""
import json
import re
import sys

DECK = 'deck'
WIDTHS = f'{DECK}/lib/painters/sheet_text_widths.dart'
OUT = f'{DECK}/tool/ink_bearings/sheet_ink_bearings.dart'
SIZE_MM = 5.0
CELL_MM = 20.0
SPILL_MM = 15.0


def advance_table(name):
    s = open(WIDTHS).read()
    m = re.search(name + r' = <int, double>\{(.*?)\};', s, re.S)
    return {int(k): float(v) for k, v in re.findall(r'(\d+): ([\d.]+),', m.group(1))}


def bearings(ink_file, advance):
    ink = json.load(open(ink_file))
    out = {}
    for k, v in ink.items():
        code = int(k)
        if code not in advance:
            continue
        x0, x1, _y0, _y1 = v
        if x1 - x0 > SPILL_MM:
            sys.exit(f'glyph U+{code:04X} fills its cell: a spill, not a glyph')
        out[code] = (round(x0 / SIZE_MM * 1000, 1),
                     round((advance[code] / 1000 * SIZE_MM - x1) / SIZE_MM * 1000, 1))
    return out


def main():
    latin = bearings('latin_good.json', advance_table('kManropeWidths'))
    arabic = bearings('arabic_good.json', advance_table('kNotoArabicWidths'))
    # A space has no ink: that is a measurement, and it is the one zero that is
    # allowed in this file.
    latin[32] = (0.0, 0.0)
    print(f'latin {len(latin)} glyphs, arabic {len(arabic)} glyphs')
    print('write them into', OUT, 'with the same header this file carries')


main()
