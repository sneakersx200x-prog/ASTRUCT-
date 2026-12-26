p = 'lib/stair_drawings.dart'
s = open(p, encoding='utf-8').read()

old = """      // N1, the nosing bar: STRAIGHT along the going under the arris, and the
      // anchorage the code's own floor gives it - 40 phi or 300 mm, whichever
      // is greater - past each end. It is drawn as long as the schedule cuts
      // it: a drawing that shortens the bar to fit the picture is a drawing
      // that disagrees with the schedule beside it.
      final anchorage = ldMinimumMm(phiMm: 8, surface: BarSurface.deformed);
      segs.add(
        SheetSeg(
          SheetPoint(x - anchorage, y + riser - cover),
          SheetPoint(x + tread + anchorage, y + riser - cover),
          layer: SheetLayer.rebar,
        ),
      );"""
new = """      // N1, the nosing bar: it runs ACROSS the flight at the step's nose, so in
      // a longitudinal section it is a bar seen end on - a dot, not a line. The
      // line it used to be drawn as was the length of a bar that does not
      // exist."""
assert old in s, 'n1 segs'
s = s.replace(old, new, 1)

# add the dot to the circles list: the section view has no circle list, so draw
# it as a short strong segment of the bar's own diameter
s = s.replace("""    final runEnd = x;
    final riseEnd = y;

    // The slab: its soffit and its ends.""", """    final runEnd = x;
    final riseEnd = y;

    // The nosing bars, end on: one dot at each nose at the bar's diameter.
    var nx = 0.0, ny = 0.0;
    for (var k = 0; k < goings; k++) {
      nx += tread;
      ny += riser;
      segs.add(
        SheetSeg(
          SheetPoint(nx - 4, ny - cover),
          SheetPoint(nx + 4, ny - cover),
          strong: true,
          layer: SheetLayer.rebar,
        ),
      );
    }

    // The slab: its soffit and its ends.""", 1)

# Detail A: the same bar, seen end on
old_detail = """    if (!cantilever && detail.type != StairType.sawTooth) {
      segs.add(
        SheetSeg(
          SheetPoint(
            -ldMinimumMm(phiMm: 8, surface: BarSurface.deformed),
            th + rise * k - cover * k,
          ),
          SheetPoint(
            w + ldMinimumMm(phiMm: 8, surface: BarSurface.deformed),
            th + rise * k - cover * k,
          ),
          strong: true,
          layer: SheetLayer.rebar,
        ),
      );"""
new_detail = """    if (!cantilever && detail.type != StairType.sawTooth) {
      // End on: the nosing bar runs across the flight, so in this section it is
      // a dot at the nose.
      segs.add(
        SheetSeg(
          SheetPoint(w / 2 - 8, th + rise * k - cover * k),
          SheetPoint(w / 2 + 8, th + rise * k - cover * k),
          strong: true,
          layer: SheetLayer.rebar,
        ),
      );"""
assert old_detail in s, 'detail n1'
s = s.replace(old_detail, new_detail, 1)
s = s.replace("""        SheetText(
          SheetPoint(-40, th + rise * k - cover * k + 70),
          'N1',
          heightMm: 40,
        ),""", """        SheetText(
          SheetPoint(w / 2 - 20, th + rise * k - cover * k + 70),
          'N1',
          heightMm: 40,
        ),""", 1)

open(p, 'w', encoding='utf-8').write(s)
print('N1 drawn end on')
