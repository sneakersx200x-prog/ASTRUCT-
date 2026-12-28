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
    required this.noteEn,
    this.noteArgs = const <String>[],
  });

  final bool ok;

  /// The lesser of the two limits on the beam width, mm.
  final double limitMm;

  /// Which of the two terms produced [limitMm], by the clause's own wording.
  final String governingTerm;

  /// What the row says, never empty.
  final String note;

  /// The same sentence in English, written beside it rather than translated
  /// when the row is drawn: the Arabic is the clause's own wording and the
  /// English is a twin, so a screen set to English never prints an Arabic
  /// judgement inside an English line.
  ///
  /// Both are the dictionary's keys, not sentences: the row's own numbers go in
  /// [noteArgs], in the order the sentence's slots want them. A note that
  /// carried its Arabic here would be an Arabic sentence in an engine file, and
  /// a note that built its numbers in here could not be translated at all.
  final String noteEn;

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
      note:
          'cl 6-8-2-1(ب) p.6-81: محتاج عرض الكمرة وعمقها وبُعد العمود العمودي '
          'على محور الكمرة. واحد منهم مش متاح، فمفيش حد مطبوع بدل حد فيه رقم '
          'متخمّن.',
      noteEn:
          'cl 6-8-2-1(b) p.6-81: needs the beam width, the beam depth and the '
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
    note:
        'cl 6-8-2-1(ب) p.6-81: عرض الكمرة '
        '${_run('${beamWidthMm.toStringAsFixed(0)} مم')} مقابل '
        '${_run('${limit.toStringAsFixed(0)} مم')} = الأقل من '
        '${_run('(${columnWidthMm.toStringAsFixed(0)} + ${beamDepthMm.toStringAsFixed(0)} = ${sum.toStringAsFixed(0)})')} '
        'و${_run('(2 × ${columnWidthMm.toStringAsFixed(0)} = ${twice.toStringAsFixed(0)})')}'
        ' — الحاكم: $term · بُعد العمود المستخدم هو العمودي على محور الكمرة '
        // Guillemets, not parentheses: an ASCII bracket in a right-to-left
        // sentence is mirrored by the paragraph direction, and the line printed
        // «على محور) العمود … على محور الكمرة)» - two closing brackets and no
        // opening one, which reads as a typo in the app.
        '«الكمرة على محور $axis»'
        '${ok ? "" : " · الإطار ده بره 6-8-2، فمستوى المطاولة وقيمة R مش مثبتين له، والتطبيق مش المفروض يصممه في صمت"}',
    noteEn:
        'cl 6-8-2-1(b) p.6-81: the beam width '
        '${_run('${beamWidthMm.toStringAsFixed(0)} mm')} against '
        '${_run('${limit.toStringAsFixed(0)} mm')}, the lesser of '
        '${_run('(${columnWidthMm.toStringAsFixed(0)} + ${beamDepthMm.toStringAsFixed(0)} = ${sum.toStringAsFixed(0)})')} '
        'and ${_run('(2 × ${columnWidthMm.toStringAsFixed(0)} = ${twice.toStringAsFixed(0)})')}'
        ' — governing: $termEn · the column dimension used is the one '
        'perpendicular to the beam axis «the beam on axis $axis»'
        '${ok ? "" : " · this frame is outside 6-8-2, so its ductility level and its R are not established, and the app must not design it silently"}',
  );
}

/// Condition (أ), as a sentence and not a pass.
///
/// The model places beams on grid lines and columns at their intersections, so
/// the distance between the beam axis and the column centre is zero for every
/// frame it can hold. That satisfies the condition **by construction and not by
/// check**, and a row that printed "accepted" for it would be a pass nobody
/// tested - which is the failure this file exists to avoid.
const String seismicFrameOffsetNotRepresented =
    'cl 6-8-2-1(أ) p.6-81: الشرط إن المسافة بين محور الكمرة ومنتصف قطاع '
    'العمود ما تزيدش على ربع بُعد العمود في الاتجاه العمودي على المحور. '
    '**الموديل مابيمثّلش إزاحة عمود عن محور الكمرة** — الكمرات على خطوط '
    'الشبكة والأعمدة على تقاطعاتها، فالمسافة صفر بالبناء ومش بالفحص. '
    'الشرط مش متحقق، هو مش قابل للفحص لحد ما يبقى فيه مدخل للإزاحة.';

const String seismicFrameOffsetNotRepresentedEn =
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
      note:
          'cl 6-8-2-1(أ) p.6-81: محتاج بُعد العمود العمودي على محور الكمرة. '
          'مش متاح، فمفيش حد مطبوع.',
      noteEn:
          'cl 6-8-2-1(a) p.6-81: needs the column dimension perpendicular to '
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
      noteEn: seismicFrameOffsetNotRepresentedEn,
    );
  }
  final d = offsetMm.abs();
  final ok = d <= limit + 1e-9;
  return FrameGeometry(
    ok: ok,
    limitMm: limit,
    governingTerm: 'quarter of the column dimension',
    note:
        'cl 6-8-2-1(أ) p.6-81: المسافة ${_run('${d.toStringAsFixed(1)} مم')} مقابل '
        '${_run('${limit.toStringAsFixed(1)} مم')} = ربع بُعد العمود '
        '${_run('(${columnWidthMm.toStringAsFixed(0)} مم)')} في الاتجاه العمودي '
        'على محور الكمرة — شكل ${_run('٣٦-٦')} ص.${_run('٦-٨٢')}.',
    noteEn:
        'cl 6-8-2-1(a) p.6-81: the distance ${_run('${d.toStringAsFixed(1)} mm')} '
        'against ${_run('${limit.toStringAsFixed(1)} mm')} = a quarter of the '
        'column dimension ${_run('(${columnWidthMm.toStringAsFixed(0)} mm)')} '
        'measured perpendicular to the beam axis — figure ${_run('6-36')} '
        'p.6-82.',
  );
}
