p = 'lib/stair_drawings.dart'
s = open(p, encoding='utf-8').read()

# the side view: the nosing bar seen end on, a dot at each nose
start = s.index("      // N1, the nosing bar: STRAIGHT along the going under the arris")
end = s.index("      x += tread;\n      y += riser;\n    }", start)
new = """      // N1, the nosing bar: it runs ACROSS the flight at the step's nose, so in
      // a longitudinal section it is a bar seen end on - a dot, not a line. The
      // line it used to be drawn as was the length of a bar that does not
      // exist, and a section that draws it as a line says it runs the way the
      // going does.
      segs.add(
        SheetSeg(
          SheetPoint(x + tread - 6, y + riser - cover),
          SheetPoint(x + tread + 6, y + riser - cover),
          strong: true,
          layer: SheetLayer.rebar,
        ),
      );
"""
s = s[:start] + new + s[end:]

# Detail A: the same bar, seen end on, at the middle of the step
old_detail_start = s.index("    // N1 in Detail A: straight along the going")
old_detail_end = s.index("    // The two numbers the section could not print legibly", old_detail_start)
new_detail = """    // N1 in Detail A: the same bar seen end on, a dot at the nose. It runs
    // across the flight, so no section along the flight can show its length -
    // only the plan can.
    if (!cantilever && detail.type != StairType.sawTooth) {
      segs.add(
        SheetSeg(
          SheetPoint(w / 2 - 8, th + rise * k - cover * k),
          SheetPoint(w / 2 + 8, th + rise * k - cover * k),
          strong: true,
          layer: SheetLayer.rebar,
        ),
      );
      texts.add(
        SheetText(
          SheetPoint(w / 2 - 20, th + rise * k - cover * k + 70),
          'N1',
          heightMm: 40,
        ),
      );
    }

"""
s = s[:old_detail_start] + new_detail + s[old_detail_end:]

open(p, 'w', encoding='utf-8').write(s)
print('N1 drawn end on in section and Detail A')
