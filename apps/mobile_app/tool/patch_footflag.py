p = 'lib/footing_engine.dart'
s = open(p, encoding='utf-8').read()

old = """    final barLengthB =
        sizeB - 2 * c.coverMm / 1000 + 2 * 12 * c.footingBarMm / 1000;
    final barLengthL =
        sizeL - 2 * c.coverMm / 1000 + 2 * 12 * c.footingBarMm / 1000;"""
new = """    // The 12 phi at each end is the tail of a hook or a straight extension, and
    // the app does not know which yet: table (4-7) on 4-52 gives the bend
    // diameter D - 4 phi at grade 240, 6 phi up to 25 mm, 8 phi above - and the
    // shape drawings carry a dimension that reads as 4 phi or 12 phi and is not
    // legible enough to cite. Until the tail is read the deduction is written
    // and switched off; turn kFootingBarEndIsHook on and the two 90 degree bends
    // come off every bar.
    final endDeductionMm = kFootingBarEndIsHook
        ? 2 *
            bendDeductionMm(
              angleDeg: 90,
              phiMm: c.footingBarMm,
              fy: 400,
            )
        : 0.0;
    final barLengthB = sizeB -
        2 * c.coverMm / 1000 +
        2 * 12 * c.footingBarMm / 1000 -
        endDeductionMm / 1000;
    final barLengthL = sizeL -
        2 * c.coverMm / 1000 +
        2 * 12 * c.footingBarMm / 1000 -
        endDeductionMm / 1000;"""
assert old in s, 'bar lengths'
s = s.replace(old, new, 1)

helper = '''/// Whether the 12 phi at each end of a footing bar is a hook's tail.
///
/// Off: the 12 phi is added and nothing is deducted, which is what the app does
/// today. On: the bar is a bent one and each of its two 90 degree bends takes
/// off R(2 - pi/2) on the centre line. The switch exists because table (4-7) on
/// 4-52 gives the bend diameter but the shape drawing's tail dimension is not
/// legible in the copy held; one line settles it and this flag is that line.
const bool kFootingBarEndIsHook = false;

'''
s = helper + s
if "import 'bar_legs.dart';" not in s:
    lines = s.split('\n')
    last = max(i for i, l in enumerate(lines) if l.startswith("import '"))
    lines.insert(last + 1, "import 'bar_legs.dart';")
    s = '\n'.join(lines)

open(p, 'w', encoding='utf-8').write(s)
print('footing deduction behind a flag')
