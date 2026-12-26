p = 'lib/stair_detailing.dart'
s = open(p, encoding='utf-8').read()

old = """    final nosingLength =
        space.treadMm + 2 * ldMinimumMm(phiMm: 8, surface: BarSurface.deformed);"""
new = """    // The user's own words: the nosing bar sits at the step's nose and runs
    // ACROSS the stair, so its length is the flight's width and nothing about
    // the going or an anchorage in it applies. It used to be cut as the going
    // plus a bend plus an anchorage, which was a longitudinal bar for a
    // transverse one.
    //
    // The ends: cut at the formwork face. This app holds no detail for a hook or
    // a bend at the side of the flight and no side cover of its own, so it does
    // not invent either; the row says so.
    final nosingLength = space.widthMm;"""
n = s.count(old)
assert n == 2, n
s = s.replace(old, new)

s = s.replace("""          role: 'nosing bar, one per step, practice — no clause',""",
              """          role:
              'nosing bar across the flight at each step\\'s nose, practice — no clause',""")

s = s.replace("""          source:
              'practice bar, no clause: it holds the arris and no computed force '
              'runs in it. One continuous bar a flight, on the user\\'s own detail: '
              'the sloping length of the flight plus the minimum anchorage of item '
              'ج on 4-51 at each end, where it lands in a landing and the concrete '
              'is there to hold it.',""",
              """          source:
              'practice bar, no clause: it holds the arris and no computed force '
              'runs in it. The user\\'s detail: one bar at each step\\'s nose, across '
              'the flight, so the cut is the flight width. The ends are cut at the '
              'formwork face - this app holds no detail for a hook or a bend at the '
              'side and no side cover, so it claims neither.',""")

open(p, 'w', encoding='utf-8').write(s)
print('N1 transverse:', n)
