p = 'lib/stair_engine.dart'
s = open(p, encoding='utf-8').read()

old = """    this.flightWidthM = 1.2,
    this.thicknessMm = 150,"""
new = """    this.flightWidthM = 1.2,
    this.sideCoverMm = 50,
    this.thicknessMm = 150,"""
assert old in s, 'ctor'
s = s.replace(old, new, 1)

old_fields = "  final double flightWidthM, thicknessMm, bearingMm, centrelineMm;"
new_fields = """  final double flightWidthM, thicknessMm, bearingMm, centrelineMm;

  /// The cover at the side of the flight - the end of a bar that runs across the
  /// width. The user's input, defaulting to his 50 mm. It is not the top and
  /// bottom cover, which is a different face and a different number, and the app
  /// had no side cover at all before this: the nosing bar's length was cut with
  /// no end cover because there was none to read.
  final double sideCoverMm;"""
assert old_fields in s, 'fields'
s = s.replace(old_fields, new_fields, 1)

s = s.replace("""    double? flightWidthM,""", """    double? flightWidthM,
    double? sideCoverMm,""", 1)
s = s.replace("""    flightWidthM: flightWidthM ?? this.flightWidthM,""",
              """    flightWidthM: flightWidthM ?? this.flightWidthM,
    sideCoverMm: sideCoverMm ?? this.sideCoverMm,""", 1)
s = s.replace("""    'flightWidthM': flightWidthM,""",
              """    'flightWidthM': flightWidthM,
    'sideCoverMm': sideCoverMm,""", 1)
s = s.replace("""    flightWidthM: (j['flightWidthM'] as num?)?.toDouble() ?? 1.2,""",
              """    flightWidthM: (j['flightWidthM'] as num?)?.toDouble() ?? 1.2,
    sideCoverMm: (j['sideCoverMm'] as num?)?.toDouble() ?? 50,""", 1)

open(p, 'w', encoding='utf-8').write(s)

p = 'lib/stair_detailing.dart'
s = open(p, encoding='utf-8').read()
s = s.replace("""    const nosingEndCoverMm = 50.0;
    final nosingLength = space.widthMm - 2 * nosingEndCoverMm;""",
              """    final nosingLength = space.widthMm - 2 * base.sideCoverMm;""", 1)
s = s.replace("""              'the flight, so the cut is the flight width less 50 mm at each end. '
              'The 50 mm is HIS detail: this app holds a top and bottom cover and '
              'no side cover, so it labels the end cover as his and not as a code '
              'value.',""",
              """              'the flight, so the cut is the flight width less the side cover at '
              'each end. The side cover is his input, 50 mm by default - not the '
              'top and bottom cover, and not a code value.',""", 1)
open(p, 'w', encoding='utf-8').write(s)
print('side cover is an input, default 50')
