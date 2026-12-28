/// cl 6-8-2-1, printed p.6-81 (PDF 272): the two geometry conditions every
/// seismic-resisting frame has to satisfy before any ductility level is
/// discussed.
///
/// Read from the page, not from a summary:
///
/// «يُشترط في الإطارات المقاومة للزلازل أن تحقق عناصرها ما يلي:
///  أ. ألا تزيد المسافة بين محور الكمرة ومنتصف قطاع العمود في المسقط الأفقي
///     على ربع بُعد العمود مقاسًا في الاتجاه العمودي على محور الكمرة.
///  ب. ألا يزيد عرض الكمرة على الأقل من: عرض العمود + عمق الكمرة · ضعف عرض
///     العمود.»
///
/// The second condition's two limits sit as bullets under «الأقل من», so the
/// beam width may not exceed **the lesser of** them - not the first alone and
/// not both together.
///
/// A frame outside these is outside 6-8-2 altogether, so the app must refuse it
/// rather than design it and print a ductility level the code does not support.
library;

/// A Latin run inside an Arabic sentence: numbers and their operators stay
/// left to right while the sentence runs right to left.
String _run(String s) => '\u2066$s\u2069';

/// The verdict for one beam line.
class FrameGeometry {
  const FrameGeometry({
    required this.ok,
    required this.limitMm,
    required this.governingTerm,
    required this.note,
    this.noteEn,
    this.noteArgs = const <String>[],
  });

  final bool ok;

  /// The lesser of the two limits on the beam width, mm.
  final double limitMm;

  /// Which of the two terms produced [limitMm], by the clause's own wording.
  final String governingTerm;

  /// What the row says, never empty.
  final String note;

  /// Both fields are the dictionary's keys, not sentences: the row's own numbers
  /// go in [noteArgs], in the order the sentence's slots want them. A note that
  /// carried its Arabic here would be an Arabic sentence in an engine file, and
  /// a note that built its numbers in here could not be translated at all.
  /// The English of the note, when it differs from [note]. [note] is the key
  /// the dictionary answers in both languages, so this is only for a sentence
  /// that has no Arabic entry.
  final String? noteEn;

  /// The numbers the note's template fills, in order.
  final List<String> noteArgs;
}

/// Condition (ب): beam width not more than the lesser of (column width + beam
/// depth) and (twice the column width).
///
/// [columnWidthMm] is the column dimension **perpendicular to the beam axis**,
/// the same dimension condition (أ) measures. The page does not say which of the
/// column's two dimensions it means, so the row prints which one it used rather
/// than choosing silently.
FrameGeometry seismicFrameWidth({
  required double beamWidthMm,
  required double beamDepthMm,
  required double columnWidthMm,
  required bool alongX,
}) {
  if (beamWidthMm <= 0 || beamDepthMm <= 0 || columnWidthMm <= 0) {
    return const FrameGeometry(
      ok: false,
      limitMm: 0,
      governingTerm: 'not computed',
      note: 'cl 6-8-2-1(b) p.6-81: needs the beam width, the beam depth and the '
          'column dimension perpendicular to the beam axis. One of them was not '
          'held, so no limit is printed rather than a limit with a guessed term '
          'in it.',
    );
  }
  final sum = columnWidthMm + beamDepthMm;
  final twice = 2 * columnWidthMm;
  final governsSum = sum < twice;
  final limit = governsSum ? sum : twice;
  final term = governsSum ? 'عرض العمود + عمق الكمرة' : 'ضعف عرض العمود';
  // The same term in English: an English sentence carrying an Arabic phrase for
  // the governing value is the same defect as an Arabic line carrying an
  // English one, only smaller.
  final termEn = governsSum
      ? 'column width + beam depth'
      : 'twice the column width';
  final ok = beamWidthMm <= limit;
  final axis = alongX ? 'X' : 'Y';
  return FrameGeometry(
    ok: ok,
    limitMm: limit,
    governingTerm: term,
    // The numbers inside the Arabic sentence go in an isolate: without it
    // "2 × 300 = 600" is printed "عرض 2 × = (600)", a sentence that does not
    // add up, and the reader cannot tell whether the app or the page is wrong.
    // Two keys, one for a row that passes and one for a row that does not: the
    // failing row carries the sentence that says the frame is outside 6-8-2.
    // The choice is a branch, and a branch is where a row can take the passing
    // key for ever - so the test prints both and asserts they differ.
    note: ok
        ? 'cl 6-8-2-1(b) p.6-81: the beam width {0} against {1}, the lesser of '
              '{2} and {3} — governing: {5} · the column dimension used is the '
              'one perpendicular to the beam axis «the beam on axis {6}»'
        : 'cl 6-8-2-1(b) p.6-81: the beam width {0} against {1}, the lesser of '
              '{2} and {3} — governing: {5} · the column dimension used is the '
              'one perpendicular to the beam axis «the beam on axis {6}» · this '
              'frame is outside 6-8-2, so its ductility level and its R are not '
              'established, and the app must not design it silently',
    noteEn: ok
        ? 'cl 6-8-2-1(b) p.6-81: the beam width {0} against {1}, the lesser of '
              '{2} and {3} — governing: {5} · the column dimension used is the '
              'one perpendicular to the beam axis «the beam on axis {6}»'
        : 'cl 6-8-2-1(b) p.6-81: the beam width {0} against {1}, the lesser of '
              '{2} and {3} — governing: {5} · the column dimension used is the '
              'one perpendicular to the beam axis «the beam on axis {6}» · this '
              'frame is outside 6-8-2, so its ductility level and its R are not '
              'established, and the app must not design it silently',
    noteArgs: <String>[
      _run('${beamWidthMm.toStringAsFixed(0)} mm'),
      _run('${limit.toStringAsFixed(0)} mm'),
      _run('(${columnWidthMm.toStringAsFixed(0)} + ${beamDepthMm.toStringAsFixed(0)} = ${sum.toStringAsFixed(0)})'),
      _run('(2 × ${columnWidthMm.toStringAsFixed(0)} = ${twice.toStringAsFixed(0)})'),
      term,
      termEn,
      axis,
    ],
  );
}

/// Condition (أ), as a sentence and not a pass.
///
/// The model places beams on grid lines and columns at their intersections, so
/// the distance between the beam axis and the column centre is zero for every
/// frame it can hold. That satisfies the condition **by construction and not by
/// check**, and a row that printed "accepted" for it would be a pass nobody
/// tested - which is the failure this file exists to avoid.
/// The sentence the row carries when no offset is entered: the condition is not
/// checkable, and a zero would pass it. The text is the dictionary's English
/// key; the Arabic is beside every other word the page prints.
const String seismicFrameOffsetNotRepresented =
    'cl 6-8-2-1(a) p.6-81: the distance between the beam axis and the centre of '
    'the column section may not exceed a quarter of the column dimension '
    'perpendicular to the beam axis. **The model cannot hold a column offset '
    'from the beam axis** — beams sit on grid lines and columns on their '
    'intersections, so the distance is zero by construction and not by check. '
    'The condition is not met, and it is not checkable until the offset has an '
    'input.';

/// Condition (أ) as a comparison, once the offset is held.
///
/// The model can now carry the offset ([FrameGeometry] took it in the frame's
/// own input), so the condition is checkable where the number is entered - and
/// where it is not, the row keeps [seismicFrameOffsetNotRepresented]'s sentence
/// and no verdict. A zero would pass the check, and this is the one number
/// where a missing input and a real value look the same.
FrameGeometry seismicFrameOffset({
  required double? offsetMm,
  required double columnWidthMm,
}) {
  if (columnWidthMm <= 0) {
    return const FrameGeometry(
      ok: false,
      limitMm: 0,
      governingTerm: 'not computed',
      note: 'cl 6-8-2-1(a) p.6-81: needs the column dimension perpendicular to '
          'the beam axis. It was not held, so no limit is printed.',
    );
  }
  final limit = 0.25 * columnWidthMm;
  if (offsetMm == null) {
    return FrameGeometry(
      ok: false,
      limitMm: limit,
      governingTerm: 'not entered',
      note: seismicFrameOffsetNotRepresented,
    );
  }
  final d = offsetMm.abs();
  final ok = d <= limit + 1e-9;
  return FrameGeometry(
    ok: ok,
    limitMm: limit,
    governingTerm: 'quarter of the column dimension',
    note: 'cl 6-8-2-1(a) p.6-81: the distance {0} against {1} = a quarter of '
        'the column dimension {2} measured perpendicular to the beam axis — '
        'figure {3} p.6-82.',
    noteEn: 'cl 6-8-2-1(a) p.6-81: the distance {0} against {1} = a quarter of '
        'the column dimension {2} measured perpendicular to the beam axis — '
        'figure {3} p.6-82.',
    noteArgs: <String>[
      _run('${d.toStringAsFixed(1)} mm'),
      _run('${limit.toStringAsFixed(1)} mm'),
      _run('(${columnWidthMm.toStringAsFixed(0)} mm)'),
      _run('6-36'),
    ],
  );
}
